//! The Site's own ground under the run east (the director's answer (a), package S10): where the ground's run east
//! (`SiteFrame::east`) outgrows DistrictPlan's own run east, the Site lays the plate there itself
//! (`primaries::frame::east::own_ground`), as the district lays its plates (`District.luau`'s `ground`): from the plate's
//! underside to its top (`road_z - ground_t` to `road_z`), the lawn on it. The plate leaves open what stands through it
//! at grade, each grown by `JOINT` as every placer keeps off it ([`keep_off`]): the towers' grade parts (the exact cut),
//! the portal columns and Below's openings with the heads' boxes. Each rect is cut in y bands broken at each of those's
//! y extent grown by `JOINT`, each band less each one's x extent within the band grown by `JOINT` either way (exact for
//! an axis-aligned part, beyond a slanted one), in runs no longer than `max_part` ([`ground`]).

use geom::Vec2;
use poly::Box2;
use poly::band::band_overlap_xrange;
use poly::eps::BAND_EPS;
use poly::spans::free_spans;

use crate::consts::geom::MIN_PIECE;
use crate::facts::PlanRect;
use crate::fills::lawn::strips::runs;
use crate::fills::plaza::slab::{Rules, Slab};
use crate::names::rows::family;
use crate::names::rows::finish as look;
use crate::primaries::frame::east::own_ground;
use crate::primaries::view::{SiteView, rect_poly};

/// The ground's Meta placement.
pub const GROUND_PLACEMENT: &str = "ground_east";
/// The plate's finish: P:Charcoal, the district plate's colour (`District.luau`'s `F.Road`, Asphalt in Charcoal's
/// colour, is no finish key the Site can write; Concrete here, its faces almost all under the lawn).
pub const F_GROUND: &str = look::F_YARD_BED;

/// What the plate leaves open, ungrown: the towers' grade parts (`foundation_parts`, each footprint's `parts`: the
/// exact cut, so the plate runs on under the apron, which stands above its top), the portal columns, and Below's
/// openings (the ramp, the shafts) and the heads' boxes.
#[must_use]
pub fn keep_off(s: &SiteView) -> Vec<Vec<Vec2>> {
    s.foundation_parts
        .iter()
        .flatten()
        .chain(&s.columns)
        .cloned()
        .chain(s.block_boxes.iter().map(rect_poly))
        .collect()
}

/// The y bands of `r`: its edges and each outline's y extent grown by `joint` within it, edges within `BAND_EPS` of
/// the last kept one a single break.
fn bands(r: &PlanRect, near: &[&Vec<Vec2>], joint: f64) -> Vec<(f64, f64)> {
    let mut ys = vec![r[1], r[3]];
    for p in near {
        if let Some(b) = Box2::from_points(p) {
            ys.extend(
                [b.y0 - joint, b.y1 + joint]
                    .into_iter()
                    .filter(|y| r[1] < *y && *y < r[3]),
            );
        }
    }
    ys.sort_by(f64::total_cmp);
    let mut kept: Vec<f64> = Vec::new();
    for y in ys {
        if kept.last().is_none_or(|m| y - m > BAND_EPS) {
            kept.push(y);
        }
    }
    kept.windows(2).map(|w| (w[0], w[1])).collect()
}

/// The plate's slabs (the module doc).
#[must_use]
pub fn ground(s: &SiteView, rules: &Rules) -> Vec<Slab> {
    let Some(east) = s.frame().east else {
        return Vec::new();
    };
    let d = &s.facts.district;
    let joint = rules.paving.joint;
    let keep = keep_off(s);
    let mut out = Vec::new();
    for r in own_ground(&east, d.plates_east.as_ref()) {
        let reach = Box2::new(r[0] - joint, r[1] - joint, r[2] + joint, r[3] + joint);
        let near: Vec<&Vec<Vec2>> = keep
            .iter()
            .filter(|p| Box2::from_points(p).is_some_and(|b| b.overlaps(&reach, 0.0)))
            .collect();
        for (ya, yb) in bands(&r, &near, joint) {
            let cuts: Vec<(f64, f64)> = near
                .iter()
                .filter_map(|p| band_overlap_xrange(p, ya - joint, yb + joint))
                .map(|(a, b)| (a - joint, b + joint))
                .collect();
            for (a, b) in free_spans(r[0], r[2], &cuts, MIN_PIECE) {
                out.extend(runs(a, b, (ya, yb), rules.max_part).into_iter().map(|rect| Slab {
                    rect,
                    z0: d.road_z - d.ground_t,
                    z1: d.road_z,
                    finish: F_GROUND,
                    family: family::LAWN,
                    flags: look::LOCKED,
                    surface: None,
                    base: true,
                }));
            }
        }
    }
    out
}
