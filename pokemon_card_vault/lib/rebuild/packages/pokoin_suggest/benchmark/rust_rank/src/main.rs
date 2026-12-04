mod distance;

use distance::{distance_cap, DistanceWorkspace};
use serde::{Deserialize, Serialize};
use std::env;
use std::error::Error;
use std::fs::File;
use std::hint::black_box;
use std::io::{BufReader, BufWriter, ErrorKind, Write};
use std::time::Instant;

const HAS_MODIFIER: u16 = 1 << 13;
const XY_MEGA: u16 = 1 << 14;
const EX: u16 = 1 << 11;
const GX: u16 = 1 << 10;

#[derive(Deserialize)]
struct Inputs {
    rows: Vec<DictionaryRow>,
    queries: Vec<PreparedQuery>,
}

// Compact UTF-16 spelling, modifier flags, popularity, and collation rank.
#[derive(Deserialize)]
struct DictionaryRow(Vec<u16>, u16, f64, u16);

#[derive(Deserialize)]
struct PreparedQuery {
    compact: Vec<u16>,
    alias: Vec<u16>,
    mods_mask: u16,
    match_points: f64,
    limit: usize,
}

struct Candidate {
    index: usize,
    distance: u32,
    score: f64,
}

#[derive(Serialize)]
struct RankedName(usize, u32, bool);

struct NameRanker<'a> {
    rows: &'a [DictionaryRow],
    distance: DistanceWorkspace,
}

impl NameRanker<'_> {
    fn rank(&mut self, query: &PreparedQuery) -> Vec<RankedName> {
        if query.compact.is_empty() {
            return Vec::new();
        }
        let cap = distance_cap(query.compact.len());
        let mut candidates = self.scan(query, Some(cap));
        if candidates.is_empty() {
            candidates = self.scan(query, None);
        }
        candidates.sort_unstable_by(|a, b| {
            let row_a = &self.rows[a.index];
            let row_b = &self.rows[b.index];
            b.score
                .total_cmp(&a.score)
                .then_with(|| row_a.0.len().cmp(&row_b.0.len()))
                .then_with(|| row_a.3.cmp(&row_b.3))
                .then_with(|| a.index.cmp(&b.index))
        });
        candidates
            .into_iter()
            .take(query.limit)
            .map(|hit| RankedName(hit.index, hit.distance, hit.distance <= cap))
            .collect()
    }

    fn scan(&mut self, query: &PreparedQuery, cutoff: Option<u32>) -> Vec<Candidate> {
        let length = query.compact.len();
        let short = cutoff == Some(1) && length <= 3;
        let joined_ex = length > 3 && query.compact.ends_with(&[b'e' as u16, b'x' as u16]);
        let joined_gx = length > 3 && query.compact.ends_with(&[b'g' as u16, b'x' as u16]);
        let mut candidates = Vec::new();
        for (index, DictionaryRow(name, flags, popularity, _)) in self.rows.iter().enumerate() {
            if name.is_empty() {
                continue;
            }
            let uses_alias = !query.alias.is_empty() && flags & XY_MEGA != 0;
            if let Some(cap) = cutoff {
                let deletions = (cap / 2) as usize;
                if length.saturating_sub(name.len()) > deletions
                    && (!uses_alias || query.alias.len().saturating_sub(name.len()) > deletions)
                {
                    continue;
                }
            }

            let primary = if short {
                self.distance.short_distance(&query.compact, name)
            } else {
                self.distance.distance(&query.compact, name, cutoff)
            };
            let mut selected = primary.map(|value| (value, length));
            if uses_alias {
                if let Some(value) = self.distance.distance(&query.alias, name, cutoff) {
                    if selected.is_none_or(|(primary_value, _)| value < primary_value) {
                        selected = Some((value, query.alias.len()));
                    }
                }
            }
            let Some((distance, query_length)) = selected else {
                continue;
            };
            let bonus = if query.mods_mask != 0 && flags & query.mods_mask == query.mods_mask {
                query.match_points
            } else {
                0.0
            };
            let joined_mechanic = (flags & EX != 0 && joined_ex) || (flags & GX != 0 && joined_gx);
            let penalty = if query.mods_mask == 0 && flags & HAS_MODIFIER != 0 && !joined_mechanic {
                0.05
            } else {
                1.0
            };
            let extra = name.len().saturating_sub(query_length) as f64;
            let suffix_weight = if query_length <= 5 { 0.75 } else { 0.04 };
            let score = (popularity + bonus) * (-4.236 * (f64::from(distance) / 2.0)).exp()
                / (1.0 + suffix_weight * extra)
                * penalty;
            candidates.push(Candidate { index, distance, score });
        }
        candidates
    }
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
    let mut ranker = NameRanker { rows: &input.rows, distance: DistanceWorkspace::new() };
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
