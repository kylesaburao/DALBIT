//! The caller's selections: region groups, which take their changes out of the main list into a section of their own,
//! and named acceptance cases, boxes whose changes the report lists with a verdict (a case takes nothing out).
//!
//! Membership:
//! - a change is in a region group when its element is one of the group's elements, or when the centre of its part in
//!   A or in B lies in one of the group's boxes (so a part moved out of a region, or into one, is in it); a change in
//!   several groups goes to the first, in the caller's order;
//! - a change is in a case when the bounding box of its part in A or in B meets the case's box (so a large part
//!   reaching into the box counts).

use std::collections::BTreeSet;

use geom::Aabb3;

use crate::change::Change;
use crate::error::{PlanDiffError, Result};

/// A named group of regions, reviewed as one block (e.g. "former ACCEPT regions").
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RegionGroup {
    /// Its name in the report.
    pub name: String,
    /// The elements wholly in it.
    pub elements: BTreeSet<String>,
    /// Its boxes.
    pub boxes: Vec<Aabb3>,
}

/// A named acceptance case: a box and what it is for.
#[derive(Clone, Debug, PartialEq)]
pub struct Case {
    /// Its name in the report.
    pub name: String,
    /// What the box holds and why it is checked.
    pub description: String,
    /// The box.
    pub aabb: Aabb3,
}

/// The first region group `change` is in.
pub(crate) fn region_of(change: &Change, groups: &[RegionGroup]) -> Option<usize> {
    groups.iter().position(|g| {
        g.elements.contains(&change.element)
            || g.boxes.iter().any(|bx| {
                [&change.a, &change.b]
                    .into_iter()
                    .flatten()
                    .any(|p| bx.contains_point(p.centre))
            })
    })
}

/// Every case `change` is in, in the caller's order.
pub(crate) fn cases_of(change: &Change, cases: &[Case]) -> Vec<usize> {
    (0..cases.len())
        .filter(|&i| {
            [&change.a, &change.b]
                .into_iter()
                .flatten()
                .any(|p| p.aabb.intersects(&cases[i].aabb))
        })
        .collect()
}

/// An error unless every region group's name and every case's name is unique.
pub(crate) fn check_names(groups: &[RegionGroup], cases: &[Case]) -> Result<()> {
    let unique = |what: &'static str, names: &mut dyn Iterator<Item = &String>| -> Result<()> {
        let mut seen = BTreeSet::new();
        for n in names {
            if !seen.insert(n) {
                return Err(PlanDiffError::DuplicateName { what, name: n.clone() });
            }
        }
        Ok(())
    };
    unique("region group", &mut groups.iter().map(|g| &g.name))?;
    unique("case", &mut cases.iter().map(|c| &c.name))
}
