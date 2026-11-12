//! The grounds' lawn (`seoul_landscape.py:1006-1061`): what it keeps off ([`keep_out`]), its strips' y breaks
//! ([`rows`]), and its tiles ([`lawn`]): east-west strips across the site broken by every owner's outline and the
//! plaza, and a polar ring past the plaza's edge under the strips' stepped ends, the tops a step under the paving's bed.

use geom::Vec2;
use poly::eps::BAND_EPS;
use poly::fit::cut_round;
use poly::polygon::ccw;
use poly::spans::free_spans;
use poly::triangulate::convex_parts;
use poly::{Box2, Rect};

use crate::consts::base::{D_LAWN_RING, D_PLAZA_R, D_TILE_T};
use crate::consts::geom::MIN_PIECE;
use crate::consts::landscape::LAWN_RUN_EPS;
use crate::error::SiteError;
use crate::facts::PlanRect;
use crate::facts::Surface;
use crate::fills::plaza::courses::{LAWN_STRIP, grid_arc};
use crate::fills::plaza::ring::{chords, ring_pieces, sag};
use crate::fills::plaza::slab::{Rules, Slab, polys};
use crate::names::rows::family;
use crate::names::rows::finish as look;
use crate::primaries::view::SiteView;

/// The box of a plan rect.
fn box2(b: &PlanRect) -> Box2 {
    Box2::new(b[0], b[1], b[2], b[3])
}

/// What the lawn keeps off (`lawn_keep_out`): the district's boxes and the blocks (the ramp, Below's shafts, the heads)
/// grown by a joint, then each footprint's polygon (the hull: the lawn's boundary at a tower) as its convex parts. On
/// the Stage A footprints those are the footprints' own parts; on the Stage B ones the hull holds the grade parts and
/// what lies between them, which the tower's apron paves.
pub fn keep_out(s: &SiteView, rules: &Rules) -> Result<Vec<Vec<Vec2>>, SiteError> {
    let mut out: Vec<Vec<Vec2>> = s
        .district_boxes
        .iter()
        .chain(&s.block_boxes)
        .map(|b| box2(b).grow(rules.paving.joint).corners().to_vec())
        .collect();
    for f in &s.foundations {
        out.extend(convex_parts(f)?.iter().map(|p| ccw(p)));
    }
    Ok(out)
}

/// The lawn strips' y bands (`lawn_rows`): the strip grid from the site's south edge and every axis-aligned keep-out's
/// y edges (so the strips meet them flush), edges within `BAND_EPS` of the last kept one a single break.
pub fn rows(s: &SiteView, rules: &Rules) -> Result<Vec<(f64, f64)>, SiteError> {
    let (y0, y1) = (s.frame().bounds[1], s.frame().bounds[3]);
    let mut edges: Vec<f64> = s
        .district_boxes
        .iter()
        .chain(&s.block_boxes)
        .flat_map(|b| [b[1] - rules.paving.joint, b[3] + rules.paving.joint])
        .collect();
    if let Some(e) = s.frame().east {
        edges.extend([e[1], e[3]]);
    }
    edges.retain(|y| y0 < *y && *y < y1);
    edges.sort_by(f64::total_cmp);
    let mut cuts: Vec<f64> = Vec::new();
    for y in edges {
        if cuts.last().is_none_or(|m| y - m > BAND_EPS) {
            cuts.push(y);
        }
    }
    let strip = grid_arc(rules, LAWN_STRIP)?;
    let mut ys: Vec<f64> = poly::spans::frange(y0, y1, strip)
        .into_iter()
        .filter(|y| cuts.iter().all(|c| (y - c).abs() >= MIN_PIECE))
        .chain(cuts.iter().copied())
        .chain([y0, y1])
        .collect();
    ys.sort_by(f64::total_cmp);
    ys.dedup();
    Ok(ys.windows(2).map(|w| (w[0], w[1])).collect())
}

/// The span `a..b` across the band `ya..yb` as rects no longer than `max_part`, from `a` (`lawn`'s run).
#[must_use]
pub fn runs(a: f64, b: f64, (ya, yb): (f64, f64), max_part: f64) -> Vec<Rect> {
    let mut out = Vec::new();
    let mut a = a;
    while b - a > LAWN_RUN_EPS {
        let e = b.min(a + max_part);
        out.push(Rect::new(
            Vec2::new((a + e) / 2.0, (ya + yb) / 2.0),
            (e - a) / 2.0,
            (yb - ya) / 2.0,
            0.0,
        ));
        a = e;
    }
    out
}

fn turf(rect: Rect, z: (f64, f64)) -> Slab {
    Slab {
        rect,
        z0: z.0,
        z1: z.1,
        finish: look::F_LAWN,
        family: family::LAWN,
        flags: look::LOCKED,
        surface: Some(Surface::Lawn),
        base: true,
    }
}

/// `site.lawn.main`: the strips and the ring (`lawn`).
pub fn lawn(s: &SiteView, rules: &Rules) -> Result<Vec<Slab>, SiteError> {
    let x0 = s.frame().bounds[0];
    let z = -(D_TILE_T + rules.paving.set);
    let big_r = D_PLAZA_R + rules.paving.joint;
    let keep = keep_out(s, rules)?;
    let c = s.root;
    let mut out = Vec::new();
    for (ya, yb) in rows(s, rules)? {
        let mut cuts: Vec<(f64, f64)> = keep
            .iter()
            .filter_map(|p| poly::band::band_overlap_xrange(p, ya, yb))
            .map(|(a, b)| (a - rules.paving.joint, b + rules.paving.joint))
            .collect();
        let dy = if ya <= c.y && c.y <= yb {
            0.0
        } else {
            (ya - c.y).abs().min((yb - c.y).abs())
        };
        if dy < big_r {
            let hw = (big_r * big_r - dy * dy).sqrt();
            cuts.push((c.x - hw, c.x + hw));
        }
        for (a, b) in free_spans(x0, s.east_x1(ya, yb), &cuts, MIN_PIECE) {
            for r in runs(a, b, (ya, yb), rules.max_part) {
                out.push(turf(r, (rules.paving.road_z, z)));
            }
        }
    }
    let r1 = big_r + D_LAWN_RING;
    let n = chords(r1, rules.paving.grid);
    let keep_refs = polys(&keep);
    for p in ring_pieces(s, big_r, r1 + sag(r1, n), rules.paving.grid, 0.0, true) {
        #[allow(clippy::cast_precision_loss)]
        let lv = rules.paving.set * (1 + p.i % 2) as f64;
        for q in cut_round(&[p.rect], &keep_refs, rules.paving.joint, MIN_PIECE) {
            out.push(turf(q, (rules.paving.road_z - lv, z - lv)));
        }
    }
    Ok(out)
}
