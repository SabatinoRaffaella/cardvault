use pokoin_suggestion_rank_bench::{DictionaryRow, NameRanker, PreparedQuery, RankedName};
use serde::{Deserialize, Serialize};
use std::env;
use std::error::Error;
use std::fs::File;
use std::hint::black_box;
use std::io::{BufReader, BufWriter, ErrorKind, Write};
use std::time::Instant;

#[derive(Deserialize)]
struct Inputs {
    rows: Vec<DictionaryRow>,
    queries: Vec<PreparedQuery>,
}

#[derive(Serialize)]
struct Report {
    rankings: Vec<Vec<RankedName>>,
    samples: usize,
    p50_ms: f64,
    p95_ms: f64,
    p99_ms: f64,
    checksum: usize,
}

fn main() -> Result<(), Box<dyn Error>> {
    let args: Vec<_> = env::args_os().skip(1).collect();
    let [input_path, output_path] = args.as_slice() else {
        return Err(std::io::Error::new(ErrorKind::InvalidInput, "expected input and output paths").into());
    };
    let input: Inputs = serde_json::from_reader(BufReader::new(File::open(input_path)?))?;
    let mut ranker = NameRanker::new(input.rows);
    let rankings = input.queries.iter().map(|query| ranker.rank(query)).collect();
    let mut samples = Vec::with_capacity(input.queries.len() * 5);
    let mut checksum = 0;
    for _ in 0..5 {
        for query in &input.queries {
            let start = Instant::now();
            let result = black_box(ranker.rank(black_box(query)));
            samples.push(start.elapsed().as_secs_f64() * 1000.0);
            checksum += result.first().map_or(0, |row| row.0);
        }
    }
    samples.sort_unstable_by(f64::total_cmp);
    let percentile = |p: f64| samples[((p * samples.len() as f64) as usize).min(samples.len() - 1)];
    let report = Report {
        rankings,
        samples: samples.len(),
        p50_ms: percentile(0.50),
        p95_ms: percentile(0.95),
        p99_ms: percentile(0.99),
        checksum,
    };
    let mut output = BufWriter::new(File::create(output_path)?);
    serde_json::to_writer(&mut output, &report)?;
    output.flush()?;
    Ok(())
}
