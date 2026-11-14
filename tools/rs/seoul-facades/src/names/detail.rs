//! GUST's `Detail` element `b` ranges ([`super::ElementKind::Detail`]), one owner each, so no two packages' elements
//! share an id: the study's decor at its blocks' `b` (`game::elements`), the junction's groups (`game::junction`), the
//! hall's (`game::hall`) and the sky car's bays (`game::skycar`, on GUST and SKY GATE). An owner numbers its elements
//! from its range's first `b`; one past its last is an error ([`detail_b`] gives `None`), never a wrap into the next
//! owner's.

/// An owner of a range of GUST's Detail elements' `b`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DetailOwner {
    /// The study's decor rows, at their blocks' `b`.
    Study,
    /// The junction's glazing, one `b` a group.
    Junction,
    /// The hall, one `b` a group.
    Hall,
    /// The sky car's bays, one `b` a bay (`game::skycar`).
    SkyCar,
}

/// Each owner's first and last `b`, inclusive, ascending and apart: the study's four blocks (0 to 3), the junction's
/// five groups (10 to 14, past the trims' items' 6 to 10 of their own kind, as `game::trim::names::Item::index`), and
/// the hall's eight (15 to 22) and the sky car's two bays (23 and 24).
pub const DETAIL_B: [(DetailOwner, [u32; 2]); 4] = [
    (DetailOwner::Study, [0, 3]),
    (DetailOwner::Junction, [10, 14]),
    (DetailOwner::Hall, [15, 22]),
    (DetailOwner::SkyCar, [23, 24]),
];

/// The first and last `b` of `owner`'s range.
#[must_use]
pub const fn detail_range(owner: DetailOwner) -> [u32; 2] {
    let mut k = 0;
    while k < DETAIL_B.len() {
        if DETAIL_B[k].0 as u8 == owner as u8 {
            return DETAIL_B[k].1;
        }
        k += 1;
    }
    // Every owner is listed (the module's test).
    [1, 0]
}

/// The `b` of `owner`'s element `at` places past its range's first; `None` past its last.
#[must_use]
pub const fn detail_b(owner: DetailOwner, at: u32) -> Option<u32> {
    let [first, last] = detail_range(owner);
    match first.checked_add(at) {
        Some(b) if b <= last => Some(b),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Catches two owners sharing a `b`, or an owner left out: the ranges are listed once each, non-empty, ascending
    /// and apart, and each owner's first and last `b` are its own.
    #[test]
    fn the_ranges_are_listed_ascending_and_apart() {
        for owner in [
            DetailOwner::Study,
            DetailOwner::Junction,
            DetailOwner::Hall,
            DetailOwner::SkyCar,
        ] {
            assert_eq!(DETAIL_B.iter().filter(|(o, _)| *o == owner).count(), 1, "{owner:?}");
            let [first, last] = detail_range(owner);
            assert!(first <= last, "{owner:?}");
            assert_eq!(detail_b(owner, 0), Some(first));
            assert_eq!(detail_b(owner, last - first), Some(last));
            assert_eq!(detail_b(owner, last - first + 1), None);
        }
        for pair in DETAIL_B.windows(2) {
            assert!(pair[0].1[1] < pair[1].1[0], "{:?} and {:?}", pair[0].0, pair[1].0);
        }
    }
}
