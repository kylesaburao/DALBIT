//! `site.walk.<T>` (layer 3, package S5): the walk round a tower's free faces off the plaza (`walks`,
//! `seoul_landscape.py:398`), each face's walk running on past its end vertex over a convex corner, a layer up where
//! the corner is blunter than a right angle, and lying over the next face's walk at a reflex corner ([`corner_reach`]),
//! with a junction pad where it meets the plaza's edge ([`walk_pad`]). The walk's width is the caller's (`D["walk"]`
//! in Stage A; Stage B sets its own). The Python's gallery cuts and gallery walks aren't ported: no tower has a gallery.
//!
//! Also the edge kernels the face kerbs and footpaths read: [`tower_edges`], [`corner_reach`], [`local_rect`],
//! [`plaza_span`], and [`towers_of`], the towers a fill's reads name.

use geom::Vec2;
use geom::pymath::{degrees, hypot};
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::Rect;
use poly::disc::disc_span;
use poly::fit::clip_all;
use poly::spans::free_spans;
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::kit_number_from;

use crate::consts::base::layer::{L_PAD, L_WALK};
use crate::consts::base::{D_PAD, D_PLAZA_R, D_WALK};
use crate::error::SiteError;
use crate::facts::{FillFacts, Surface};
use crate::fills::out::{Course, Out, finish_keys};
use crate::fills::path::{PathSpec, Paving, class, path};
use crate::names::ids;
use crate::names::kinds::{FOOTPRINT, Layer, WALK};
use crate::names::rows::finish::F_DARK;
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;

/// A walk's name: `tower<n>_` ([`walk_prefix`]), this, the face's number and the span's.
pub const WALK_NAME: &str = "walk";
/// A corner's name: `tower<n>_`, this, the face's number and the span's.
pub const CORNER_NAME: &str = "corner";
/// A pad's end matches the plaza's span within this (`walk_pad`'s literal, `seoul_landscape.py:455`).
pub const PAD_END_EPS: f64 = 1e-6;

/// The finishes the walks lay (`fills::path`'s).
pub const FINISHES: [&str; 4] = crate::fills::path::FINISHES;

/// `seoul.site.walk.<key>` (`key` `names::ids::tower_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(WALK, key)
}

/// The towers a fill's reads name, in their order (the footprints among `fills::primaries`).
#[must_use]
pub fn towers_of(reads: &[NodeId]) -> Vec<TowerKey> {
    reads
        .iter()
        .filter(|id| id.kind() == FOOTPRINT)
        .filter_map(|id| TowerKey::from_key(id.key()))
        .collect()
}

/// One edge of a CCW footprint (`tower_edges`, `seoul_landscape.py:352`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Edge {
    /// Its index.
    pub i: usize,
    /// Its start.
    pub p: Vec2,
    /// Its unit direction.
    pub u: Vec2,
    /// Its outward normal.
    pub n: Vec2,
    /// Its length.
    pub ln: f64,
    /// The turn at its end vertex onto the next edge, radians: positive to the left (convex), negative (reflex).
    pub turn: f64,
}

/// Each edge of a CCW footprint, convex or not (`tower_edges`).
#[must_use]
pub fn tower_edges(poly: &[Vec2]) -> Vec<Edge> {
    let n = poly.len();
    (0..n)
        .map(|i| {
            let (p, q, r) = (poly[i], poly[(i + 1) % n], poly[(i + 2) % n]);
            let ln = hypot(q.x - p.x, q.y - p.y);
            let u = Vec2::new((q.x - p.x) / ln, (q.y - p.y) / ln);
            let w = Vec2::new(r.x - q.x, r.y - q.y);
            let turn = (u.x * w.y - u.y * w.x).atan2(u.x * w.x + u.y * w.y);
            Edge {
                i,
                p,
                u,
                n: Vec2::new(u.y, -u.x),
                ln,
                turn,
            }
        })
        .collect()
}

/// How a strip `width` out from a joint off an edge meets the next edge's strip at its end vertex (`corner_reach`):
/// `(run, lap, over)`. At a convex corner it runs `run` past the vertex, over the next strip (a layer up) unless that run
/// stays off it; at a reflex corner it runs no further and its last `lap` lies over the next strip.
#[must_use]
pub fn corner_reach(width: f64, turn: f64, joint: f64) -> (f64, f64, bool) {
    if turn <= 0.0 {
        return (0.0, (joint + width) * (-turn / 2.0).tan(), true);
    }
    let run = (joint + width) * turn.min(std::f64::consts::FRAC_PI_2).sin();
    (run, 0.0, (joint + width) * turn.cos() > joint)
}

/// The rect along an edge from `p` (direction `u`, outward `n = (u.y, -u.x)`) over `t` (`t0..t1`) and `d` (`d0..d1`
/// out from it) (`local_rect`).
#[must_use]
pub fn local_rect(p: Vec2, u: Vec2, t: (f64, f64), d: (f64, f64)) -> Rect {
    let n = Vec2::new(u.y, -u.x);
    let (tm, dm) = ((t.0 + t.1) / 2.0, (d.0 + d.1) / 2.0);
    Rect::new(
        Vec2::new(p.x + u.x * tm + n.x * dm, p.y + u.y * tm + n.y * dm),
        (t.1 - t.0) / 2.0,
        (d.1 - d.0) / 2.0,
        degrees(u.y.atan2(u.x)),
    )
}

/// The `(t0, t1)` where a strip along an edge, `d0..d1` out from it, lies over the plaza (its edge and a joint), or
/// `None` (`plaza_span`).
#[must_use]
pub fn plaza_span(view: &SiteView, p: Vec2, u: Vec2, d0: f64, d1: f64) -> Option<(f64, f64)> {
    disc_span(view.root, D_PLAZA_R + view.joint, p, u, d0, d1)
}

/// The name every path of foundation `fi`'s walk starts with (`walk_prefix`).
#[must_use]
pub fn walk_prefix(fi: usize) -> String {
    format!("tower{}_", fi + 1)
}

/// The walk round foundation `fi`, `width` wide (`walks`' body for one foundation).
pub fn walks(o: &mut Out, view: &SiteView, pv: &Paving, fi: usize, width: f64) -> Result<(), SiteError> {
    let g = pv.joint;
    let poly = view
        .foundations
        .get(fi)
        .ok_or_else(|| SiteError::Name(format!("no foundation {fi}")))?;
    let blocks: Vec<&[Vec2]> = view.blocks.iter().map(Vec::as_slice).collect();
    let prefix = walk_prefix(fi);
    for e in tower_edges(poly) {
        let (run, lap, over) = corner_reach(width, e.turn, g);
        let mut spans = vec![(0.0, e.ln + run)];
        let plaza = plaza_span(view, e.p, e.u, g, g + width);
        if let Some(cut) = plaza {
            spans = spans
                .iter()
                .flat_map(|&(a, b)| free_spans(a, b, &[cut], pv.min_piece))
                .collect();
        }
        let off = g + width / 2.0;
        let at = |t: f64| Vec2::new(e.p.x + e.u.x * t + e.n.x * off, e.p.y + e.u.y * t + e.n.y * off);
        for (k, &(a, b)) in spans.iter().enumerate() {
            let name = format!("{prefix}{WALK_NAME}{}{}", e.i + 1, k + 1);
            let end = a.max(if over { b.min(e.ln - lap) } else { b });
            if end > a {
                let spec = PathSpec::new(&name, at(a), at(end), width, class::PRIMARY).bed_lip(-e.n);
                path(o, pv, &blocks, &spec)?;
            }
            if end < b {
                let corner = format!("{prefix}{CORNER_NAME}{}{}", e.i + 1, k + 1);
                let spec = PathSpec::new(&corner, at(end), at(b), width, class::PRIMARY)
                    .top(pv.layer(L_WALK))
                    .family(family::WALKS);
                path(o, pv, &blocks, &spec)?;
            }
            if let Some(plaza) = plaza {
                walk_pad(o, view, pv, (fi, &e, width), (a, b), plaza, &name)?;
            }
        }
    }
    Ok(())
}

/// A junction pad over where foundation `fi`'s walk along edge `e`, `w` wide (`walk`), over `span` meets the plaza's
/// edge (`plaza`, its [`plaza_span`]): from the walk's end back over the wedge of lawn between it and the plaza's
/// curve, cut clear of the footprint and the columns (`walk_pad`, `seoul_landscape.py:448`).
pub fn walk_pad(
    o: &mut Out,
    view: &SiteView,
    pv: &Paving,
    walk: (usize, &Edge, f64),
    span: (f64, f64),
    plaza: (f64, f64),
    name: &str,
) -> Result<(), SiteError> {
    let (fi, e, w) = walk;
    let (g, pd) = (pv.joint, D_PAD);
    let r = D_PLAZA_R + g;
    let mut cuts: Vec<&[Vec2]> = view.foundation_parts[fi].iter().map(Vec::as_slice).collect();
    cuts.extend(view.columns.iter().map(Vec::as_slice));
    for (end, inward) in [(span.1, -1.0), (span.0, 1.0)] {
        let edge = if inward < 0.0 { plaza.0 } else { plaza.1 };
        if (end - edge).abs() > PAD_END_EPS {
            continue;
        }
        let ts: Vec<f64> = [g, g + w]
            .into_iter()
            .filter_map(|d| disc_span(view.root, r, e.p, e.u, d, d))
            .map(|q| if inward < 0.0 { q.0 } else { q.1 })
            .collect();
        let far = if inward < 0.0 {
            ts.iter().copied().reduce(f64::max)
        } else {
            ts.iter().copied().reduce(f64::min)
        };
        let Some(far) = far else {
            continue;
        };
        let (a, b) = if end <= far { (end, far) } else { (far, end) };
        let rect = local_rect(e.p, e.u, (a - pd, b + pd), (g - pd, g + w + pd));
        if let Some(q) = clip_all(&rect, &cuts, g, pv.min_piece) {
            let meta = o.house_meta(role::PATH_PAD, name)?;
            let c = Course::new(-pv.tile_t, pv.layer(L_PAD), F_DARK, family::PATHS, meta).surface(Surface::Over);
            o.part(&q, &c)?;
        }
    }
    Ok(())
}

/// The build of tower `t`'s walk.
pub fn build(i: &BuildInputs, towers: &[TowerKey], t: TowerKey) -> BuildResult<FillFacts> {
    let view = SiteView::from_inputs(i, Layer::Fill, towers)?;
    let pv = Paving::new(&view.facts.district, kit_number_from(i, &COPLANAR_SET_PATH)?);
    let fi = view
        .towers
        .iter()
        .position(|&k| k == t)
        .ok_or_else(|| SiteError::Name(format!("no footprint of {}", t.key())))?;
    let mut o = Out::new(ElementId::of(ids::SECTION, WALK, ids::tower_key(t)).map_err(SiteError::from)?);
    walks(&mut o, &view, &pv, fi, D_WALK)?;
    let swatches = FinishSet::from_inputs(i, &finish_keys(&FINISHES)?)?;
    Ok(o.finish(FillFacts::default(), &swatches, &view.facts.district)?)
}

/// `seoul.site.walk.<key>`: the primaries (`fills::primaries`), `extra`, then `consts` (Kit's `COPLANAR_SET` among
/// them).
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let t = TowerKey::from_key(key).ok_or_else(|| SiteError::Name(format!("no tower keyed {key}")))?;
    let towers = towers_of(reads);
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    element_node(ctx, WALK, key, inputs, move |i| build(i, &towers, t))
}

#[cfg(test)]
mod tests {
    use super::*;

    const EPS: f64 = 1e-12;

    #[test]
    fn a_squares_edges_turn_left_a_quarter_and_a_notch_turns_right() {
        let sq = [
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.0, 10.0),
            Vec2::new(0.0, 10.0),
        ];
        let e = tower_edges(&sq);
        assert_eq!(e.len(), 4);
        assert!((e[0].turn - std::f64::consts::FRAC_PI_2).abs() < EPS);
        assert_eq!(e[0].n, Vec2::new(0.0, -1.0));
        assert!((e[0].ln - 10.0).abs() < EPS);
        let notch = [
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.0, 10.0),
            Vec2::new(5.0, 5.0),
            Vec2::new(0.0, 10.0),
        ];
        assert!(tower_edges(&notch)[2].turn < 0.0);
    }

    #[test]
    fn a_right_angle_runs_the_width_and_stays_off_a_reflex_laps() {
        let (run, lap, over) = corner_reach(12.0, std::f64::consts::FRAC_PI_2, 0.1);
        assert!((run - 12.1).abs() < EPS && lap == 0.0 && !over);
        let (run, lap, over) = corner_reach(12.0, std::f64::consts::FRAC_PI_4, 0.1);
        assert!(run < 12.1 && lap == 0.0 && over);
        let (run, lap, over) = corner_reach(12.0, -std::f64::consts::FRAC_PI_2, 0.1);
        assert!(run == 0.0 && (lap - 12.1).abs() < 1e-9 && over);
    }

    #[test]
    fn a_local_rect_lies_out_along_the_edges_normal() {
        let r = local_rect(Vec2::new(0.0, 0.0), Vec2::new(1.0, 0.0), (2.0, 6.0), (1.0, 3.0));
        assert_eq!((r.centre, r.hu, r.hv, r.yaw), (Vec2::new(4.0, -2.0), 2.0, 1.0, 0.0));
    }
}
