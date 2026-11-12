//! The section's coverage checks (W; `check_coverage` and `check_underside`, `seoul_landscape_checks.py:133`, `:173`),
//! over every placer's tops and bases: `site.no_holes` (every sampled point of the plaza and grounds is paved,
//! planted, an opening or another owner's), `site.cut_closed_below` (each of the held PlateCuts closed from below) and
//! `site.underside_height` (no part under the plate's underside).

use geom::Vec2;
use poly::Box2;
use poly::locate::{dist_pt_poly, in_poly};
use poly::spans::frange;

use crate::checks::outcome::{SiteOutcome, listed};
use crate::checks::subject::Subject;
use crate::consts::base::{D_HOLE_TOL, D_LAWN_RING, D_PLAZA_R, D_WALK_STEP};
use crate::consts::checks::{COVER_STEP, CUT_TOL_JOINTS};
use crate::consts::geom::{BOX_SLACK, MIN_PIECE};
use crate::error::SiteError;
use crate::primaries::view::SiteView;

/// An outline with its box, for the boxed point tests (`within_poly`, `in_poly_boxed`).
struct Boxed {
    poly: Vec<Vec2>,
    bx: Box2,
}

impl Boxed {
    fn all<'a>(polys: impl Iterator<Item = &'a Vec<Vec2>>) -> Vec<Self> {
        polys
            .filter_map(|p| Box2::from_points(p).map(|bx| Self { poly: p.clone(), bx }))
            .collect()
    }

    /// `within_poly(p, poly, box, tol)`: within `tol` of the outline (0 inside).
    fn within(&self, p: Vec2, tol: f64) -> bool {
        self.bx.contains(p, tol + BOX_SLACK) && dist_pt_poly(p, &self.poly) <= tol
    }

    /// `in_poly_boxed(p, poly, box)`.
    fn holds(&self, p: Vec2) -> bool {
        self.bx.contains(p, BOX_SLACK) && in_poly(p, &self.poly)
    }
}

/// Whether `p` lies in a gap between the drum and a tower's footprint narrower than a piece's least width and a joint
/// each side (`sliver`): no piece is laid there, so it stays a joint.
fn sliver(v: &SiteView, p: Vec2) -> bool {
    let gap = MIN_PIECE + 2.0 * v.joint;
    let rim = (p - v.root).length() - v.drum_r;
    rim < gap && v.foundations.iter().any(|f| rim + dist_pt_poly(p, f) < gap)
}

/// A few of `pts`, rounded to a tenth, for a message.
fn some(pts: &[Vec2]) -> String {
    let r = |x: f64| (x * 10.0).round() / 10.0;
    let shown: Vec<(f64, f64)> = pts.iter().map(|p| (r(p.x), r(p.y))).collect();
    listed(&shown)
}

/// `site.no_holes`: the plaza on a 1-stud grid out to the lawn ring, the grounds beyond on a `walk_step` grid.
pub fn no_holes(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let tops = s.tops(|_| true)?;
    let owners = Boxed::all(v.owners().iter().map(|o| &o.poly));
    let tol = D_HOLE_TOL;
    let mut holes = Vec::new();
    let mut test = |p: Vec2| -> Result<(), SiteError> {
        if (p - v.root).length() < v.drum_r + tol || tops.covered(p, tol)? {
            return Ok(());
        }
        let near_head = v
            .head_boxes
            .iter()
            .any(|b| b[0] - tol <= p.x && p.x <= b[2] + tol && b[1] - tol <= p.y && p.y <= b[3] + tol);
        if near_head || owners.iter().any(|o| o.within(p, tol)) || sliver(v, p) {
            return Ok(());
        }
        holes.push(p);
        Ok(())
    };
    let rr = D_PLAZA_R + D_LAWN_RING;
    let half = COVER_STEP / 2.0;
    for x in frange(v.root.x - rr + half, v.root.x + rr, COVER_STEP) {
        for y in frange(v.root.y - rr + half, v.root.y + rr, COVER_STEP) {
            let p = Vec2::new(x, y);
            if (p - v.root).length() <= rr {
                test(p)?;
            }
        }
    }
    let step = D_WALK_STEP;
    for [x0, y0, x1, y1] in v.areas() {
        for x in frange(x0 + step / 2.0, x1, step) {
            for y in frange(y0 + step / 2.0, y1, step) {
                let p = Vec2::new(x, y);
                if (p - v.root).length() > rr {
                    test(p)?;
                }
            }
        }
    }
    let named = if holes.is_empty() {
        String::new()
    } else {
        format!("; {} holes, e.g. {}", holes.len(), some(&holes))
    };
    Ok(vec![s.outcome(
        "no_holes",
        holes.is_empty(),
        &format!(
            "no holes: every sampled point of the site is paved, planted, an opening or another owner's (or a sliver \
             under a piece's least width between the drum and a tower, left as a joint){named}"
        ),
    )?])
}

/// `site.cut_closed_below`: every point of each PlateCut on a 1-stud grid, outside the drum, the footprints and the
/// other owners, lies over a base within a joint and a half; one outcome per cut.
pub fn cut_closed_below(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let bases = s.bases()?;
    let owners = Boxed::all(v.owners().iter().map(|o| &o.poly));
    let foundations = Boxed::all(v.foundations.iter());
    let tol = v.joint * CUT_TOL_JOINTS;
    let half = COVER_STEP / 2.0;
    let cuts = &v.facts.block.plate_cuts;
    let mut out = Vec::new();
    for (k, c) in cuts.iter().enumerate() {
        let mut open = Vec::new();
        for x in frange(c[0] + half, c[2] - half, COVER_STEP) {
            for y in frange(c[1] + half, c[3] - half, COVER_STEP) {
                let p = Vec2::new(x, y);
                if cuts[..k]
                    .iter()
                    .any(|e| e[0] <= x && x <= e[2] && e[1] <= y && y <= e[3])
                {
                    continue;
                }
                if (p - v.root).length() < v.drum_r + tol || foundations.iter().any(|f| f.holds(p)) {
                    continue;
                }
                if bases.covered(p, tol)? || sliver(v, p) {
                    continue;
                }
                if !owners.iter().any(|o| o.within(p, tol)) {
                    open.push(p);
                }
            }
        }
        let named = if open.is_empty() {
            String::new()
        } else {
            format!("; {} open points, e.g. {}", open.len(), some(&open))
        };
        out.push(s.outcome(
            "cut_closed_below",
            open.is_empty(),
            &format!(
                "the plate's cut {c:?} is closed from below by the site outside the drum and the towers' \
                 footprints{named}"
            ),
        )?);
    }
    Ok(out)
}

/// `site.underside_height`: the site's lowest part stands at or over the plate's underside.
pub fn underside_height(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let d = &s.view.facts.district;
    let low = s
        .lowest()
        .ok_or_else(|| SiteError::Name("the site has no part".to_owned()))?;
    let floor = d.road_z - d.ground_t;
    Ok(vec![s.outcome(
        "underside_height",
        low >= floor,
        &format!(
            "the site's underside at z {low:.2} or higher: never under the plate's underside z {floor:.2} (road_z {} \
             - ground_t {}), where Below's roofs stop",
            d.road_z, d.ground_t
        ),
    )?])
}
