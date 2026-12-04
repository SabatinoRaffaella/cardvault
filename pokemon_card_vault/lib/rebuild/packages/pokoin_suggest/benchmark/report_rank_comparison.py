import json
import os
import sys
from pathlib import Path


def main():
    inputs, dart, rust = [
        json.loads(Path(path).read_text(encoding="utf-8")) for path in sys.argv[1:]
    ]
    queries = inputs["queries"]
    for language, results in (("Dart", dart), ("Rust", rust)):
        if len(results["rankings"]) != len(queries):
            raise SystemExit(f"{language} produced an unexpected number of rankings")
        if results["samples"] != 5 * len(queries):
            raise SystemExit(f"{language} produced an unexpected number of samples")

    mismatches = []
    for query, dart_hits, rust_hits in zip(queries, dart["rankings"], rust["rankings"]):
        if dart_hits != rust_hits:
            mismatches.append(query["text"])
            if len(mismatches) <= 5:
                first = next(
                    (i for i, (a, b) in enumerate(zip(dart_hits, rust_hits)) if a != b),
                    min(len(dart_hits), len(rust_hits)),
                )
                print(
                    f"{query['text']!r}: differs at position {first + 1}; "
                    f"Dart {dart_hits[first:first + 1]}, Rust {rust_hits[first:first + 1]}"
                )
    if mismatches or dart["checksum"] != rust["checksum"]:
        raise SystemExit(f"Ranking parity failed on {len(mismatches)} of {len(queries)} queries")

    positions = sum(map(len, dart["rankings"]))
    parity = (
        f"Parity: {len(queries)}/{len(queries)} queries, {positions} ranked positions, "
        f"{len(inputs['rows'])} dictionary names, {dart['samples']} timed runs per language."
    )
    report = [
        "## Suggestion ranking benchmark",
        "",
        parity,
        "",
        "| Percentile | Dart AOT | Rust release | Dart / Rust |",
        "| --- | ---: | ---: | ---: |",
    ]
    metrics = []
    for label in ("p50", "p95", "p99"):
        d = dart[f"{label}_ms"]
        r = rust[f"{label}_ms"]
        metrics.append(f"{label} Dart {d:.3f} ms, Rust {r:.3f} ms")
        report.append(f"| {label} | {d:.3f} ms | {r:.3f} ms | {d / r:.2f}× |")
    report.extend([
        "",
        "Same runner, prepared inputs, one warm-up pass and five timed passes.",
        "Ranking only, including scoring and ordering. The timer excludes dictionary",
        "decoding, query preparation, file transport, the result cache, and Flutter.",
    ])
    summary = "\n".join(report) + "\n"
    print(summary)
    if "GITHUB_STEP_SUMMARY" in os.environ:
        with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a", encoding="utf-8") as file:
            file.write(summary)
        print(f"::notice::{parity} " + "; ".join(metrics))


if __name__ == "__main__":
    main()
