//! `seoul_below_corridor.Names` (`seoul_below_corridor.py:254` to 324): the layout's element names, what kind each
//! is and what a plate at an opening to it says, read from the section page's tables (`Corridors`, `Rooms`, the
//! risers' vestibules, the dock's hall, `Stairs` and `Lifts`). Its joins (the chords an arc mitres end to end) follow
//! `chords()`'s `_mitre`.

use std::collections::{BTreeMap, VecDeque};

use luaupage::{Map, Value};

use crate::error::{Result, rule};
use crate::passage::page::{maps, num, text};
use crate::passage::record::{Corridor, Wall};
use crate::passage::values::{
    COMPOUND_DIGITS, COMPOUND_EN, COMPOUND_HEAD, COMPOUND_KO, JOIN_TOL, KEYWORDS, WAYFINDING, key,
};

/// What a name is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    /// `KIND_CORRIDOR`.
    Corridor,
    /// `KIND_ROOM`.
    Room,
    /// `KIND_STAIR`.
    Stair,
    /// `KIND_LIFT`.
    Lift,
    /// `KIND_PIT`.
    Pit,
    /// `KIND_UNKNOWN`.
    Unknown,
}

impl Kind {
    /// `JUNCTION_KINDS`: a junction's opening carries a blade.
    #[must_use]
    pub fn junction(self) -> bool {
        matches!(self, Self::Corridor | Self::Stair | Self::Pit | Self::Lift)
    }
}

/// A plate's words (ko, en).
pub type Words = (String, String);

/// The layout's names (module doc).
#[derive(Clone, Debug, Default)]
pub struct Names {
    kinds: BTreeMap<String, Kind>,
    compounds: BTreeMap<String, String>,
    corridors: BTreeMap<String, Corridor>,
    /// Each corridor's chord mitred at its end A and end B.
    joined: BTreeMap<String, [Option<String>; 2]>,
}

/// `_words(name)`: lower-case words, a camel-case boundary splitting them.
fn words(name: &str) -> Vec<String> {
    let mut spaced = String::with_capacity(name.len() + 4);
    let mut prev: Option<char> = None;
    for c in name.chars() {
        if c.is_ascii_uppercase() && prev.is_some_and(|p| p.is_ascii_lowercase() || p.is_ascii_digit()) {
            spaced.push(' ');
        }
        spaced.push(c);
        prev = Some(c);
    }
    spaced
        .to_lowercase()
        .split(|c: char| !(c.is_ascii_lowercase() || c.is_ascii_digit()))
        .filter(|w| !w.is_empty())
        .map(str::to_owned)
        .collect()
}

/// A compound's plate words.
fn compound(c: &str) -> Words {
    (format!("{c}{COMPOUND_KO}"), format!("{COMPOUND_EN}{c}"))
}

/// A riser's compound as the Python's `%s` writes it (an integer).
fn compound_text(v: f64) -> Result<String> {
    if v.fract() != 0.0 {
        return Err(rule(format!("a riser's compound {v} isn't an integer")));
    }
    Ok(format!("{v:.0}"))
}

/// The end point of `c` at `end` (0 a, 1 b).
fn end_point(c: &Corridor, end: usize) -> (f64, f64) {
    if end == 0 { c.a } else { c.b }
}

/// Whether `c` has an opening at `end` (0 A, 1 B).
fn end_opening(c: &Corridor, end: usize) -> bool {
    c.side_openings(if end == 0 { Wall::A } else { Wall::B })
        .next()
        .is_some()
}

impl Names {
    /// The names of the section `section` (module doc).
    pub fn read(section: &Map) -> Result<Self> {
        let mut out = Self::default();
        let mut order = Vec::new();
        for m in maps(section, key::CORRIDORS) {
            let c = Corridor::from_map(m)?;
            out.kinds.insert(c.name.clone(), Kind::Corridor);
            order.push(c.name.clone());
            out.corridors.insert(c.name.clone(), c);
        }
        for m in maps(section, key::ROOMS) {
            out.kinds.insert(text(m, key::NAME, key::ROOMS)?, Kind::Room);
        }
        for r in maps(section, key::RISERS) {
            let Some(Value::Map(v)) = r.get(key::VESTIBULE) else {
                return Err(rule("a riser has no vestibule"));
            };
            let name = text(v, key::NAME, key::RISERS)?;
            out.kinds.insert(name.clone(), Kind::Room);
            out.compounds
                .insert(name, compound_text(num(r, key::COMPOUND, key::RISERS)?)?);
        }
        if let Some(Value::Map(dock)) = section.get(key::DOCK)
            && let Some(Value::Map(hall)) = dock.get(key::HALL)
        {
            out.kinds.insert(text(hall, key::NAME, key::DOCK)?, Kind::Room);
        }
        for m in maps(section, key::STAIRS) {
            out.kinds.insert(text(m, key::NAME, key::STAIRS)?, Kind::Stair);
        }
        for m in maps(section, key::LIFTS) {
            out.kinds.insert(text(m, key::ID, key::LIFTS)?, Kind::Lift);
            for stop in maps(m, key::STOPS) {
                if let Some(Value::Str(lobby)) = stop.get(key::LOBBY)
                    && !lobby.is_empty()
                {
                    out.kinds.insert(lobby.clone(), Kind::Room);
                }
            }
        }
        out.join(&order)?;
        Ok(out)
    }

    /// `chords()`'s `_mitre` over every pair on one level: a chord's end B meets another's end A with no opening at
    /// either; ends meeting end A to end A or end B to end B is an error, as there.
    fn join(&mut self, order: &[String]) -> Result<()> {
        for x in order {
            for y in order {
                let (Some(ch), Some(other)) = (self.corridors.get(x), self.corridors.get(y)) else {
                    continue;
                };
                if x == y || ch.level != other.level {
                    continue;
                }
                for (e1, e2) in [(1, 0), (1, 1), (0, 0)] {
                    let (p, q) = (end_point(ch, e1), end_point(other, e2));
                    if geom::pymath::hypot(p.0 - q.0, p.1 - q.1) > JOIN_TOL
                        || end_opening(ch, e1)
                        || end_opening(other, e2)
                    {
                        continue;
                    }
                    if e1 == e2 {
                        return Err(rule(format!("chords {x} and {y} meet end to end the same way")));
                    }
                    self.joined.entry(x.clone()).or_default()[1] = Some(y.clone());
                    self.joined.entry(y.clone()).or_default()[0] = Some(x.clone());
                }
            }
        }
        Ok(())
    }

    /// The chords mitred to `name`'s end A and end B.
    #[must_use]
    pub fn joined(&self, name: &str) -> [Option<&str>; 2] {
        self.joined
            .get(name)
            .map_or([None, None], |[a, b]| [a.as_deref(), b.as_deref()])
    }

    /// `kind(to)`.
    #[must_use]
    pub fn kind(&self, to: &str) -> Kind {
        if let Some(k) = self.kinds.get(to) {
            return *k;
        }
        let w = words(to);
        let has = |x: &str| w.iter().any(|v| v == x);
        if has("stair") || has("stairs") {
            Kind::Stair
        } else if has("lift") {
            Kind::Lift
        } else if has("pit") {
            Kind::Pit
        } else {
            Kind::Unknown
        }
    }

    /// `_direct(to)`: a name's own plate words, or none.
    fn direct(&self, to: &str) -> Option<Words> {
        if let Some(c) = self.compounds.get(to) {
            return Some(compound(c));
        }
        let w = words(to);
        for word in &w {
            if let Some(d) = word.strip_prefix(COMPOUND_HEAD)
                && d.chars().count() == 1
                && d.chars().all(|c| COMPOUND_DIGITS.contains(&c))
            {
                return Some(compound(&word.to_uppercase()));
            }
        }
        for (keys, k) in KEYWORDS {
            if keys.iter().all(|x| w.iter().any(|v| v == x)) {
                return WAYFINDING
                    .iter()
                    .find(|(name, _)| *name == k)
                    .map(|(_, (ko, en))| ((*ko).to_owned(), (*en).to_owned()));
            }
        }
        None
    }

    /// `sign_for(to, came_from)`: the plate's words at an opening to `to`, following corridors (ends first, then the
    /// chords mitred to it, then its side openings) to the first named place.
    #[must_use]
    pub fn sign_for(&self, to: &str, came_from: &str) -> Option<Words> {
        let mut seen = vec![came_from.to_owned()];
        let mut queue = VecDeque::from([to.to_owned()]);
        while let Some(name) = queue.pop_front() {
            if seen.contains(&name) {
                continue;
            }
            seen.push(name.clone());
            if let Some(t) = self.direct(&name) {
                return Some(t);
            }
            if let Some(rec) = self.corridors.get(&name) {
                let ends = |o: &&crate::passage::record::Opening| matches!(o.side, Wall::A | Wall::B);
                queue.extend(rec.openings.iter().filter(ends).map(|o| o.to.clone()));
                queue.extend(self.joined(&name).into_iter().flatten().map(str::to_owned));
                queue.extend(rec.openings.iter().filter(|o| !ends(o)).map(|o| o.to.clone()));
            }
        }
        None
    }
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used, clippy::expect_used)]

    use super::words;

    #[test]
    fn words_split_at_camel_case_and_punctuation() {
        assert_eq!(words("ConcourseStair 2"), ["concourse", "stair", "2"]);
        assert_eq!(words("Branch T05 leg 2"), ["branch", "t05", "leg", "2"]);
        assert_eq!(words("Service lift lobby C"), ["service", "lift", "lobby", "c"]);
    }
}
