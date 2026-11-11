//! The part ledger (arch-fable's proposal 10): parts per element, per section and for the whole of Seoul, from the
//! elements as they ship (after their compaction), printed on every run; the place's cap is the caller's to give.

use crate::element::ElementRows;

/// Parts a chunk model holds at most (`seoul_plan.CHUNK`, the brief's "about 1,000"): an element above it is named.
pub const CHUNK: usize = 1000;

/// One section's counts.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SectionCount {
    /// The section key.
    pub section: String,
    /// Parts per element, in id order.
    pub elements: Vec<(String, usize)>,
}

impl SectionCount {
    /// The section's parts.
    #[must_use]
    pub fn parts(&self) -> usize {
        self.elements.iter().map(|(_, n)| n).sum()
    }

    /// Its largest element (the first in id order on a tie).
    #[must_use]
    pub fn largest(&self) -> Option<&(String, usize)> {
        self.elements
            .iter()
            .fold(None, |best: Option<&(String, usize)>, e| match best {
                Some(b) if b.1 >= e.1 => Some(b),
                _ => Some(e),
            })
    }
}

/// The ledger.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct PartLedger {
    /// The sections, in the order added.
    pub sections: Vec<SectionCount>,
}

impl PartLedger {
    /// An empty ledger.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds a section's elements.
    pub fn add(&mut self, section: &str, elements: &[ElementRows]) {
        let mut counts: Vec<(String, usize)> = elements.iter().map(|e| (e.id.to_string(), e.parts.len())).collect();
        counts.sort();
        self.sections.push(SectionCount {
            section: section.to_owned(),
            elements: counts,
        });
    }

    /// Every section's parts.
    #[must_use]
    pub fn total(&self) -> usize {
        self.sections.iter().map(SectionCount::parts).sum()
    }

    /// The summary block: one `INFO parts` line per section (its parts, elements, largest element and how many pass
    /// [`CHUNK`]), then the total, against `cap` when given (`PASS` or `FAIL` then; the cap is the place's, so the
    /// caller adds the other roots' parts to `others`).
    #[must_use]
    pub fn lines(&self, cap: Option<(usize, usize)>) -> Vec<String> {
        let mut out = Vec::with_capacity(self.sections.len() + 1);
        for s in &self.sections {
            let over = s.elements.iter().filter(|(_, n)| *n > CHUNK).count();
            let largest = s
                .largest()
                .map_or_else(|| "none".to_owned(), |(id, n)| format!("{id} {n}"));
            out.push(format!(
                "INFO parts {}: {} in {} elements; largest {largest}; {over} above CHUNK {CHUNK}",
                s.section,
                s.parts(),
                s.elements.len()
            ));
        }
        let total = self.total();
        out.push(match cap {
            None => format!("INFO parts total: {total}"),
            Some((others, cap)) => {
                let place = total + others;
                let word = if place <= cap { "PASS" } else { "FAIL" };
                format!("{word} parts total: {total} here, {place} in the place with {others} elsewhere; cap {cap}")
            }
        });
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::element::ElementId;

    #[test]
    fn counts_and_lines() {
        let e = |k: &str| ElementRows::new(ElementId::of("site", "x", k).unwrap());
        let mut l = PartLedger::new();
        l.add("Site", &[e("a"), e("b")]);
        assert_eq!(l.total(), 0);
        let lines = l.lines(Some((10, 5)));
        assert!(lines[0].starts_with("INFO parts Site: 0 in 2 elements; largest seoul.site.x.a 0"));
        assert!(lines[1].starts_with("FAIL parts total: 0 here, 10 in the place"));
    }
}
