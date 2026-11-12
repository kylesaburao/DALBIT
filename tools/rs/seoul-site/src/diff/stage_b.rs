//! What the towers' new footprints move (Site Stage B), named so the report leaves nothing unexplained:
//!
//! - [`TOWER_FOOTPRINTS`], a case per tower: the bounds of its footprint with those of the footprint the committed page
//!   was laid on (the held `District.PlateCuts` entry, each tower's bounding rect after the drum's square), grown by
//!   `SETBACK`. Every fill laid against a footprint keeps within that of it (the walks, kerbs, links and the apron).
//! - [`PROMENADE_LINE`], a region group: the north promenade's and NEEDLE's promenade paths and pads by element, and
//!   by place what lies along them (their lamps, the lawn they break), over their parts on both sides grown by the
//!   frame kerb and a joint. Their line follows the footprints' `SETBACK` envelope, so it moves along its whole run.
//! - [`GROVE_RESHUFFLE`], a region group: every grove tree, by element. The groves are drawn draw for draw against the
//!   keep-outs (ruling R2), so new footprints redraw them: a listed visible change.
//!
//! A change beyond all three stays unexplained.

use std::collections::BTreeSet;

use geom::{Aabb3, Vec3};
use plandiff::RegionGroup;
use seoul_core::decode::DecodedSection;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Part;
use seoul_core::rows::geometry::bounds;

use super::{DiffError, element_of, piece_element};
use crate::consts::district::SETBACK;
use crate::error::SiteError;
use crate::facts::{Footprint, PlanRect};
use crate::fills::footpath::north::{PROMENADE, PROMENADE_EAST};
use crate::oracle::key_of;
use crate::pieces::kinds::TREE;

/// The case's name: this, `.`, the tower's key (one case per tower).
pub const TOWER_FOOTPRINTS: &str = "tower_footprints_stage_b";
/// Its description.
pub const TOWER_FOOTPRINTS_WHY: &str = "Site Stage B: the towers' footprints are b6's (seoul-facades' facts), not the \
Python's the committed page was laid on, so every row laid against them within SETBACK moves";
/// The promenade's region group.
pub const PROMENADE_LINE: &str = "promenade_line_stage_b";
/// Its note.
pub const PROMENADE_LINE_WHY: &str = "promenade_line_stage_b: the north promenade's line follows the footprints' \
SETBACK envelope, so its paths, pads, lamps and the lawn along them move along its whole run";
/// The groves' region group.
pub const GROVE_RESHUFFLE: &str = "grove_reshuffle";
/// Its note.
pub const GROVE_RESHUFFLE_WHY: &str = "grove_reshuffle: the groves are drawn draw for draw against the keep-outs \
(ruling R2), so the new footprints redraw every grove tree";
/// The promenade paths' Meta placements.
pub const PROMENADE_PLACEMENTS: [&str; 2] = [PROMENADE, PROMENADE_EAST];

/// `PlateCuts` holds the drum's square first, then each tower's rect in `TowerKey::ALL` order.
const FIRST_TOWER_CUT: usize = 1;

/// The union of two plan rects.
fn union(a: PlanRect, b: PlanRect) -> PlanRect {
    [a[0].min(b[0]), a[1].min(b[1]), a[2].max(b[2]), a[3].max(b[3])]
}

/// Each tower's box (module doc), ungrown, with its tower, in `footprints`' order (`TowerKey::ALL`'s).
#[must_use]
pub fn footprint_boxes(footprints: &[Footprint], plate_cuts: &[PlanRect]) -> Vec<(TowerKey, PlanRect)> {
    footprints
        .iter()
        .enumerate()
        .filter_map(|(i, f)| {
            let first = *f.points.first()?;
            let new = f.points.iter().fold([first.x, first.y, first.x, first.y], |r, p| {
                union(r, [p.x, p.y, p.x, p.y])
            });
            let old = plate_cuts.get(FIRST_TOWER_CUT + i);
            Some((f.tower, old.map_or(new, |&old| union(new, old))))
        })
        .collect()
}

/// Tower `t`'s case name.
#[must_use]
pub fn case_name(t: TowerKey) -> String {
    format!("{TOWER_FOOTPRINTS}.{}", t.key())
}

/// The region groups [`PROMENADE_LINE`] and [`GROVE_RESHUFFLE`] over both sides, the promenade's box grown by `grow`
/// in plan and over the section's height `z`.
pub fn groups(
    page: &DecodedSection,
    built: &DecodedSection,
    grow: f64,
    z: (f64, f64),
) -> Result<Vec<RegionGroup>, DiffError> {
    let mut elements = BTreeSet::new();
    let mut parts: Vec<Part> = Vec::new();
    for s in [page, built] {
        for p in &s.rows.parts {
            if let Some(k) = key_of(&s.rows, p).filter(|k| PROMENADE_PLACEMENTS.contains(&k.placement.as_str())) {
                elements.insert(element_of(&k));
                parts.push(p.clone());
            }
        }
    }
    let mut boxes = Vec::new();
    if !parts.is_empty() {
        let b = bounds(&parts).map_err(SiteError::from)?;
        let (lo, hi) = (b.min(), b.max());
        boxes.push(Aabb3::new(
            Vec3::new(lo.x - grow, lo.y - grow, z.0),
            Vec3::new(hi.x + grow, hi.y + grow, z.1),
        )?);
    }
    Ok(vec![
        RegionGroup {
            name: PROMENADE_LINE.to_owned(),
            elements,
            boxes,
        },
        RegionGroup {
            name: GROVE_RESHUFFLE.to_owned(),
            elements: BTreeSet::from([piece_element(TREE)]),
            boxes: Vec::new(),
        },
    ])
}

/// The note of the region group `name`, when it is one of these.
#[must_use]
pub fn note(name: &str) -> Option<&'static str> {
    match name {
        PROMENADE_LINE => Some(PROMENADE_LINE_WHY),
        GROVE_RESHUFFLE => Some(GROVE_RESHUFFLE_WHY),
        _ => None,
    }
}

/// A box grown by `SETBACK`.
#[must_use]
pub fn grown(r: PlanRect) -> PlanRect {
    [r[0] - SETBACK, r[1] - SETBACK, r[2] + SETBACK, r[3] + SETBACK]
}

#[cfg(test)]
mod tests {
    use super::*;
    use geom::Vec2;

    #[test]
    fn a_towers_box_holds_its_new_and_its_old_footprint() {
        let fp = Footprint {
            tower: TowerKey::Needle,
            points: vec![Vec2::new(0.0, 0.0), Vec2::new(10.0, 0.0), Vec2::new(10.0, 5.0)],
            parts: Vec::new(),
            hull_parts: Vec::new(),
            bound: Vec::new(),
            drum_line: Vec::new(),
        };
        let cuts = [[100.0, 100.0, 200.0, 200.0], [-5.0, 1.0, 4.0, 20.0]];
        assert_eq!(
            footprint_boxes(&[fp], &cuts),
            vec![(TowerKey::Needle, [-5.0, 0.0, 10.0, 20.0])]
        );
        assert_eq!(case_name(TowerKey::Needle), "tower_footprints_stage_b.Needle");
        assert_eq!(grown([0.0; 4]), [-SETBACK, -SETBACK, SETBACK, SETBACK]);
    }
}
