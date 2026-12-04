const NEIGHBORS: [(u8, &[u8]); 36] = [
    (b'q', b"wa"), (b'w', b"qeas"), (b'e', b"wrsd"), (b'r', b"etdf"),
    (b't', b"ryfg"), (b'y', b"tugh"), (b'u', b"yihj"), (b'i', b"uojk"),
    (b'o', b"ipkl"), (b'p', b"ol"), (b'a', b"qwsz"), (b's', b"awedxz"),
    (b'd', b"serfcx"), (b'f', b"drtgvc"), (b'g', b"ftyhbv"), (b'h', b"gyujnb"),
    (b'j', b"huiknm"), (b'k', b"jiolm"), (b'l', b"kop"), (b'z', b"asx"),
    (b'x', b"zsdc"), (b'c', b"xdfv"), (b'v', b"cfgb"), (b'b', b"vghn"),
    (b'n', b"bhjm"), (b'm', b"njk"), (b'1', b"2q"), (b'2', b"13qw"),
    (b'3', b"24we"), (b'4', b"35er"), (b'5', b"46rt"), (b'6', b"57ty"),
    (b'7', b"68yu"), (b'8', b"79ui"), (b'9', b"80io"), (b'0', b"9op"),
];

// All edit costs are multiples of 0.5. Store them in half units.
const INDEL: u32 = 2;
const KEYBOARD: u32 = 1;
const FAR: u32 = 2;
const TRANSPOSE: u32 = 1;

pub fn distance_cap(length: usize) -> u32 {
    match length {
        0 => 0,
        1..=3 => KEYBOARD,
        4..=5 => FAR,
        _ => 2 * FAR + KEYBOARD,
    }
}

pub struct DistanceWorkspace {
    adjacent: [bool; 128 * 128],
    rows: [Vec<u32>; 3],
}

impl DistanceWorkspace {
    pub fn new() -> Self {
        let mut adjacent = [false; 128 * 128];
        for (key, neighbors) in NEIGHBORS {
            for &neighbor in neighbors {
                adjacent[usize::from(key) * 128 + usize::from(neighbor)] = true;
                adjacent[usize::from(neighbor) * 128 + usize::from(key)] = true;
            }
        }
        Self {
            adjacent,
            rows: std::array::from_fn(|_| vec![0; 64]),
        }
    }

    fn substitution(&self, query: u16, name: u16) -> u32 {
        substitution(&self.adjacent, query, name)
    }

    // At a half-unit cap, only neighboring-key substitutions and swaps fit.
    pub fn short_distance(&self, query: &[u16], name: &[u16]) -> Option<u32> {
        let prefix = name.get(..query.len())?;
        let mut changed = query
            .iter()
            .zip(prefix)
            .enumerate()
            .filter_map(|(i, (a, b))| (a != b).then_some(i));
        let Some(first) = changed.next() else {
            return Some(0);
        };
        let Some(second) = changed.next() else {
            return (self.substitution(query[first], prefix[first]) == KEYBOARD)
                .then_some(KEYBOARD);
        };
        (changed.next().is_none()
            && second == first + 1
            && query[first] == prefix[second]
            && query[second] == prefix[first])
            .then_some(TRANSPOSE)
    }

    pub fn distance(&mut self, query: &[u16], name: &[u16], cutoff: Option<u32>) -> Option<u32> {
        if query.is_empty() || name.is_empty() {
            let cost = query.len() as u32 * INDEL;
            return (cost <= cutoff.unwrap_or(u32::MAX)).then_some(cost);
        }

        let width = cutoff.map_or(name.len(), |cap| {
            name.len().min(query.len() + (cap / INDEL) as usize)
        });
        for row in &mut self.rows {
            if row.len() <= width {
                row.resize(width + 1, 0);
            }
        }
        let [mut prev2, mut prev, mut current] = self.rows.each_mut();
        for (j, value) in prev[..=width].iter_mut().enumerate() {
            *value = j as u32 * INDEL;
        }

        let limit = cutoff.unwrap_or(u32::MAX);
        let mut previous_minimum = 0;
        for (i, &query_unit) in query.iter().enumerate() {
            current[0] = (i + 1) as u32 * INDEL;
            let mut row_minimum = current[0];
            for (j, &name_unit) in name[..width].iter().enumerate() {
                let mut best = (prev[j + 1] + INDEL)
                    .min(current[j] + INDEL)
                    .min(prev[j] + substitution(&self.adjacent, query_unit, name_unit));
                if i > 0 && j > 0 && query_unit == name[j - 1] && query[i - 1] == name_unit {
                    best = best.min(prev2[j - 1] + TRANSPOSE);
                }
                current[j + 1] = best;
                row_minimum = row_minimum.min(best);
            }
            if row_minimum > limit && previous_minimum > limit {
                return None;
            }
            previous_minimum = row_minimum;
            (prev2, prev, current) = (prev, current, prev2);
        }
        let cost = prev[..=width].iter().copied().min().unwrap();
        (cost <= limit).then_some(cost)
    }
}

fn substitution(adjacent: &[bool], query: u16, name: u16) -> u32 {
    if query == name {
        0
    } else if query < 128 && name < 128 && adjacent[usize::from(query) * 128 + usize::from(name)] {
        KEYBOARD
    } else {
        FAR
    }
}
