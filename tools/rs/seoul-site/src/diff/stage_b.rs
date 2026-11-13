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
//! - [`ENTRANCE_COURTS`], a region group: every entrance court's paving (its outer, inner and edge placements) and the
//!   planters, by element. The courts are new with the facts' street doors (package S9), and only they set planters.
//! - [`FRAME_EAST`], a case per edge ([`east_edges`]): the ground's run east (`frame.east`) follows the footprints, so
//!   its south or north edge moves off DistrictPlan's run east (`District::plates_east`, the run the committed page
//!   was laid on). Those edges break the lawn's east-west strips across the grounds, so a strip at a moved edge moves
//!   with it, wherever its centre lies.
//!
//! A change beyond all of these stays unexplained.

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
use crate::fills::entrance_court::{EDGE, INNER, name as court_name};
use crate::fills::footpath::north::{PROMENADE, PROMENADE_EAST};
use crate::oracle::key_of;
use crate::pieces::kinds::{PLANTER, TREE};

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
/// The entrance courts' region group.
pub const ENTRANCE_COURTS: &str = "entrance_courts_stage_b";
/// Its note.
pub const ENTRANCE_COURTS_WHY: &str = "entrance_courts_stage_b: each tower's entrance court is new with the facts' \
street doors (S9), so its paving and its planters (only the courts set them) are added wherever they reach";
/// The case's name: this, `.`, and the run east's moved edge ([`SOUTH`] or [`NORTH`]).
pub const FRAME_EAST: &str = "frame_east_stage_b";
/// Its description.
pub const FRAME_EAST_WHY: &str = "Site Stage B: the ground's run east (frame.east) follows the facts' footprints, not \
DistrictPlan's run east the committed page was laid on, and its y edges break the lawn's east-west strips across the \
grounds: a strip at a moved edge moves with it wherever its centre lies";
/// The run east's south edge (its y0).
pub const SOUTH: &str = "south";
/// The run east's north edge (its y1).
pub const NORTH: &str = "north";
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

/// The run east's y edges that moved off DistrictPlan's: each as its case name ([`FRAME_EAST`] and the edge) and its
/// y. `east` is the Site's run east (`SiteFrame::east`), `plates_east` the district's (`District::plates_east`); an
/// edge within plandiff's `MOVE_TOL` of the district's has not moved, and with no run east there is none.
#[must_use]
pub fn east_edges(east: Option<PlanRect>, plates_east: Option<PlanRect>) -> Vec<(String, f64)> {
    let Some(e) = east else {
        return Vec::new();
    };
    [(SOUTH, 1), (NORTH, 3)]
        .into_iter()
        .filter(|&(_, i)| plates_east.is_none_or(|d| (e[i] - d[i]).abs() > plandiff::MOVE_TOL))
        .map(|(edge, i)| (format!("{FRAME_EAST}.{edge}"), e[i]))
        .collect()
}

/// Every entrance court's placements: each tower's court, its inner part and its edge paving.
fn court_placements() -> BTreeSet<String> {
    TowerKey::ALL
        .into_iter()
        .flat_map(|t| {
            let base = court_name(t);
            [format!("{base}{INNER}"), format!("{base}{EDGE}"), base]
        })
        .collect()
}

/// Tower `t`'s case name.
#[must_use]
pub fn case_name(t: TowerKey) -> String {
    format!("{TOWER_FOOTPRINTS}.{}", t.key())
}

/// The region groups [`PROMENADE_LINE`], [`GROVE_RESHUFFLE`] and [`ENTRANCE_COURTS`] over both sides, the promenade's
/// box grown by `grow` in plan and over the section's height `z`.
pub fn groups(
    page: &DecodedSection,
    built: &DecodedSection,
    grow: f64,
    z: (f64, f64),
) -> Result<Vec<RegionGroup>, DiffError> {
    let courts = court_placements();
    let mut elements = BTreeSet::new();
    let mut court_elements = BTreeSet::from([piece_element(PLANTER)]);
    let mut parts: Vec<Part> = Vec::new();
    for s in [page, built] {
        for p in &s.rows.parts {
            let Some(k) = key_of(&s.rows, p) else {
                continue;
            };
            if PROMENADE_PLACEMENTS.contains(&k.placement.as_str()) {
                elements.insert(element_of(&k));
                parts.push(p.clone());
            } else if courts.contains(&k.placement) {
                court_elements.insert(element_of(&k));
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
        RegionGroup {
            name: ENTRANCE_COURTS.to_owned(),
            elements: court_elements,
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
        ENTRANCE_COURTS => Some(ENTRANCE_COURTS_WHY),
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

    #[test]
    fn the_run_easts_moved_edges_are_cases() {
        let district = [0.0, -10.0, 5.0, 10.0];
        let step = 2.0 * plandiff::MOVE_TOL;
        let south = format!("{FRAME_EAST}.{SOUTH}");
        let north = format!("{FRAME_EAST}.{NORTH}");
        assert!(east_edges(None, Some(district)).is_empty());
        assert!(east_edges(Some(district), Some(district)).is_empty());
        let near = [0.0, -10.0 - plandiff::MOVE_TOL / 2.0, 9.0, 10.0];
        assert!(east_edges(Some(near), Some(district)).is_empty());
        let moved = [0.0, -10.0 - step, 9.0, 10.0];
        assert_eq!(
            east_edges(Some(moved), Some(district)),
            vec![(south.clone(), -10.0 - step)]
        );
        assert_eq!(east_edges(Some(district), None), vec![(south, -10.0), (north, 10.0)]);
    }

    #[test]
    fn every_towers_court_placement_is_in_the_group() {
        let p = court_placements();
        for t in TowerKey::ALL {
            let base = court_name(t);
            for n in [format!("{base}{INNER}"), format!("{base}{EDGE}"), base] {
                assert!(p.contains(&n), "{n}");
            }
        }
    }
}
