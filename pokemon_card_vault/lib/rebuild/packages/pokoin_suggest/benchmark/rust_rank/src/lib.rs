mod distance;
mod ffi;

use distance::{distance_cap, DistanceWorkspace};
use serde::{Deserialize, Serialize};

const HAS_MODIFIER: u16 = 1 << 13;
const XY_MEGA: u16 = 1 << 14;
const EX: u16 = 1 << 11;
const GX: u16 = 1 << 10;

// Compact UTF-16 spelling, modifier flags, popularity, and collation rank.
#[derive(Deserialize)]
pub struct DictionaryRow(Vec<u16>, u16, f64, u16);

#[derive(Deserialize)]
pub struct PreparedQuery {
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
pub struct RankedName(pub usize, pub u32, pub bool, #[serde(skip)] pub f64);

pub struct NameRanker {
    rows: Vec<DictionaryRow>,
    distance: DistanceWorkspace,
}

impl NameRanker {
    pub fn new(rows: Vec<DictionaryRow>) -> Self {
        Self { rows, distance: DistanceWorkspace::new() }
    }

    pub fn rank(&mut self, query: &PreparedQuery) -> Vec<RankedName> {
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
            .map(|hit| RankedName(hit.index, hit.distance, hit.distance <= cap, hit.score))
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
