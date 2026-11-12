//! `site.face_kerb.<T>` (layer 3, package S5): the dark-stone kerb (an overlay, `D["frame"]` wide) along a tower's faces
//! over the plaza, under which every cut course ends (`face_kerbs`, `seoul_landscape.py:467`). Each face's kerb runs on
//! past its end vertex over the corner, a layer over the next face's where the corner is blunter than a right angle;
//! near the drum it runs in `D["kerb_step"]` lengths, each cut back clear of the drum ([`kerb_pieces`]); every piece
//! is cut clear of the other owners. Under the joint between the kerb and the face lies a bed ([`face_beds`], laid
//! over [`bed_runs`]).

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::disc::{disc_clear, disc_span};
use poly::fit::clip_all;
use poly::spans::free_spans;
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;
use seoul_core::sources::kit_number_from;

use crate::consts::base::layer::L_FACE;
use crate::consts::base::{D_FRAME, D_KERB_STEP, D_WALK};
use crate::error::SiteError;
use crate::facts::{FillFacts, Surface};
use crate::fills::out::{Course, Out, finish_keys};
use crate::fills::path::Paving;
use crate::fills::walk::{corner_reach, local_rect, plaza_span, tower_edges, towers_of};
use crate::names::ids;
use crate::names::kinds::{FACE_KERB, Layer};
use crate::names::rows::finish::{F_BED, F_DARK};
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;

/// The kerb's Meta placement.
pub const PLACEMENT: &str = "plaza";

/// The finishes the kerbs and beds lay.
pub const FINISHES: [&str; 2] = [F_DARK, F_BED];

/// `seoul.site.face_kerb.<key>` (`key` `names::ids::tower_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(FACE_KERB, key)
}

/// A disc: its centre and radius.
pub type Disc = (Vec2, f64);

/// `x..y` in `k` equal lengths of at most `step`, at least one: each `(t0, t1)` (`x + (y - x) * j / k`).
#[must_use]
pub fn lengths(x: f64, y: f64, step: f64) -> Vec<(f64, f64)> {
    let k = ((y - x) / step).ceil().max(1.0);
    let mut out = Vec::new();
    let mut j = 0.0;
    while j < k {
        out.push((x + (y - x) * j / k, x + (y - x) * (j + 1.0) / k));
        j += 1.0;
    }
    out
}

/// A kerb's pieces `(t0, t1, d0, d1)` along an edge from `p` (direction `u`) over `span`, across `across`: whole (at
/// most `max_part` long) clear of `disc`, in `D["kerb_step"]` lengths each cut back clear of it where it comes near
/// (`near`, the edge's `disc_span`) (`kerb_pieces`, `seoul_landscape.py:546`).
#[must_use]
pub fn kerb_pieces(
    disc: Disc,
    edge: (Vec2, Vec2),
    span: (f64, f64),
    across: (f64, f64),
    near: Option<(f64, f64)>,
    pv: &Paving,
    max_part: f64,
) -> Vec<(f64, f64, f64, f64)> {
    let (a, b) = span;
    if b - a < pv.min_piece {
        return Vec::new();
    }
    let (p, u) = edge;
    let cuts: Vec<(f64, f64)> = near.into_iter().collect();
    let mut runs: Vec<(f64, f64, bool)> = free_spans(a, b, &cuts, pv.min_piece)
        .into_iter()
        .map(|(x, y)| (x, y, false))
        .collect();
    if let Some(nr) = near
        && b.min(nr.1) - a.max(nr.0) > 0.0
    {
        runs.push((a.max(nr.0), b.min(nr.1), true));
    }
    let mut out = Vec::new();
    for (x, y, close) in runs {
        let step = if close { D_KERB_STEP } else { max_part };
        for (t0, t1) in lengths(x, y, step) {
            let keep = if close {
                disc_clear(disc.0, disc.1, p, u, (t0, t1), across, pv.min_piece)
            } else {
                vec![across]
            };
            out.extend(keep.into_iter().map(|(e0, e1)| (t0, t1, e0, e1)));
        }
    }
    out
}

/// One face's bed (`bed_runs`): along the face from `p` (direction `u`) over `a..b`, out `depth`, with a run-on block
/// `run` past its end vertex.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct BedRun {
    /// The face's start.
    pub p: Vec2,
    /// Its direction.
    pub u: Vec2,
    /// The span's start.
    pub a: f64,
    /// Its end.
    pub b: f64,
    /// The run-on block's length past the end vertex (0: none).
    pub run: f64,
    /// How far out from the face the bed reaches.
    pub depth: f64,
}

/// Each face's bed over the plaza (`bed_runs`, `seoul_landscape.py:518`): its span from vertex to vertex, out a joint;
/// a face shorter than the least piece between two bedded faces deeper (to where the neighbours' bed centre lines
/// pass over its middle, and `joint_tol` more); past a convex corner the joint gate reads open (half a joint times
/// `tan(turn / 2)` over `joint_tol`), a run-on block to where the two beds' outer edges meet.
#[must_use]
pub fn bed_runs(view: &SiteView, poly: &[Vec2], pv: &Paving, walk_w: f64, joint_tol: f64) -> Vec<BedRun> {
    let j = pv.joint;
    let edges = tower_edges(poly);
    let n = edges.len();
    let over: Vec<Option<(f64, f64)>> = edges
        .iter()
        .map(|e| plaza_span(view, e.p, e.u, j, j + walk_w))
        .collect();
    let mut out = Vec::new();
    for (i, e) in edges.iter().enumerate() {
        let Some(this) = over[i] else {
            continue;
        };
        let (prev, nxt) = ((i + n - 1) % n, (i + 1) % n);
        let (mut run, mut depth) = (0.0, j);
        if this.1 >= e.ln
            && over[nxt].is_some_and(|q| q.0 <= 0.0)
            && e.turn > 0.0
            && j / 2.0 * (e.turn / 2.0).tan() > joint_tol
        {
            run = j * (e.turn / 2.0).tan();
        }
        if e.ln < pv.min_piece && over[prev].is_some() && over[nxt].is_some() {
            let back = edges[prev].turn;
            depth = j
                .max(j / 2.0 * back.cos() - e.ln / 2.0 * back.sin())
                .max(j / 2.0 * e.turn.cos() + e.ln / 2.0 * e.turn.sin())
                + joint_tol;
        }
        out.push(BedRun {
            p: e.p,
            u: e.u,
            a: this.0.max(0.0),
            b: this.1.min(e.ln),
            run,
            depth,
        });
    }
    out
}

/// The beds under the joint between each face's kerb and the face (`face_beds`, `seoul_landscape.py:495`): clear of the
/// drum (`disc`), in equal lengths of at most `max_part`; a deeper bed and a run-on block each a coplanar step inside
/// the beds' top and bottom; each piece cut clear of `others`. `ctx` is the paving, `max_part` and the Meta row.
pub fn face_beds(
    o: &mut Out,
    runs: &[BedRun],
    disc: Disc,
    others: &[&[Vec2]],
    ctx: (&Paving, f64, u32),
) -> Result<(), SiteError> {
    let (pv, max_part, meta) = ctx;
    let (j, set) = (pv.joint, pv.set);
    let (z0, z1) = (pv.road_z, -pv.tile_t);
    for r in runs {
        let inset = if r.depth > j { set } else { 0.0 };
        let near = disc_span(disc.0, disc.1, r.p, r.u, 0.0, r.depth);
        let clear = near.is_none_or(|q| q.1 <= r.a || q.0 >= r.b);
        let spans = if clear && r.b > r.a {
            vec![(r.a, r.b)]
        } else {
            let cuts: Vec<(f64, f64)> = near.into_iter().collect();
            free_spans(r.a, r.b, &cuts, pv.min_piece)
        };
        for (x, y) in spans {
            for (t0, t1) in lengths(x, y, max_part) {
                let rect = local_rect(r.p, r.u, (t0, t1), (0.0, r.depth));
                if let Some(bed) = clip_all(&rect, others, j, pv.min_piece) {
                    o.part(
                        &bed,
                        &Course::new(z0 + inset, z1 - inset, F_BED, family::KERBS, meta).base(),
                    )?;
                }
            }
        }
        if r.run > 0.0 {
            let rect = local_rect(r.p, r.u, (r.b, r.b + r.run), (0.0, j));
            if let Some(block) = clip_all(&rect, others, j, pv.min_piece) {
                o.part(
                    &block,
                    &Course::new(z0 + set, z1 - set, F_BED, family::KERBS, meta).base(),
                )?;
            }
        }
    }
    Ok(())
}

/// The kerb along foundation `fi`'s faces over the plaza, and its beds (`face_kerbs`' body for one foundation); `walk`
/// is the walk's width (the plaza's reach off a face is measured over it) and Kit's `JOINT_TOL`.
pub fn face_kerbs(o: &mut Out, view: &SiteView, pv: &Paving, fi: usize, walk: (f64, f64)) -> Result<(), SiteError> {
    let (walk_w, joint_tol) = walk;
    let meta = o.house_meta(role::TOWER_KERB, PLACEMENT)?;
    let (k, g) = (D_FRAME, pv.joint);
    let max_part = view.facts.district.max_part;
    let disc = (view.root, view.drum_r + g);
    let poly = view
        .foundations
        .get(fi)
        .ok_or_else(|| SiteError::Name(format!("no foundation {fi}")))?;
    let mut others: Vec<&[Vec2]> = Vec::new();
    for (i, parts) in view.foundation_parts.iter().enumerate() {
        if i != fi {
            others.extend(parts.iter().map(Vec::as_slice));
        }
    }
    others.extend(view.columns.iter().map(Vec::as_slice));
    others.extend(view.blocks.iter().map(Vec::as_slice));
    for e in tower_edges(poly) {
        let Some(plaza) = plaza_span(view, e.p, e.u, g, g + walk_w) else {
            continue;
        };
        let (run, lap, over) = corner_reach(k, e.turn, g);
        let near = disc_span(disc.0, disc.1, e.p, e.u, g, k);
        let split = if over { e.ln - lap } else { e.ln + run };
        let courses = [
            (plaza.0.max(0.0), plaza.1.min(split), L_FACE),
            (plaza.0.max(split), plaza.1.min(e.ln + run), L_FACE + 1),
        ];
        for (a, b, level) in courses {
            for (t0, t1, d0, d1) in kerb_pieces(disc, (e.p, e.u), (a, b), (g, k), near, pv, max_part) {
                if let Some(r) = clip_all(&local_rect(e.p, e.u, (t0, t1), (d0, d1)), &others, g, pv.min_piece) {
                    let c = Course::new(-pv.tile_t, pv.layer(level), F_DARK, family::KERBS, meta)
                        .surface(Surface::Over)
                        .base();
                    o.part(&r, &c)?;
                }
            }
        }
    }
    let runs = bed_runs(view, poly, pv, walk_w, joint_tol);
    face_beds(o, &runs, disc, &others, (pv, max_part, meta))
}

/// The build of tower `t`'s face kerb.
pub fn build(i: &BuildInputs, towers: &[TowerKey], t: TowerKey) -> BuildResult<FillFacts> {
    let view = SiteView::from_inputs(i, Layer::Fill, towers)?;
    let pv = Paving::new(&view.facts.district, kit_number_from(i, &COPLANAR_SET_PATH)?);
    let joint_tol = kit_number_from(i, &JOINT_TOL_PATH)?;
    let fi = view
        .towers
        .iter()
        .position(|&k| k == t)
        .ok_or_else(|| SiteError::Name(format!("no footprint of {}", t.key())))?;
    let mut o = Out::new(ElementId::of(ids::SECTION, FACE_KERB, ids::tower_key(t)).map_err(SiteError::from)?);
    face_kerbs(&mut o, &view, &pv, fi, (D_WALK, joint_tol))?;
    let swatches = FinishSet::from_inputs(i, &finish_keys(&FINISHES)?)?;
    Ok(o.finish(FillFacts::default(), &swatches, &view.facts.district)?)
}

/// `seoul.site.face_kerb.<key>`: the primaries (`fills::primaries`), `extra`, then `consts` (Kit's `COPLANAR_SET` and
/// `JOINT_TOL` among them).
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
    element_node(ctx, FACE_KERB, key, inputs, move |i| build(i, &towers, t))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn paving() -> Paving {
        Paving {
            joint: 0.1,
            grid: 8.0,
            band: 1.0,
            band_every: 2,
            road_z: -3.0,
            set: 0.05,
            tile_t: crate::consts::base::D_TILE_T,
            frame: D_FRAME,
            min_piece: crate::consts::geom::MIN_PIECE,
        }
    }

    #[test]
    fn lengths_split_evenly_at_most_a_step() {
        assert_eq!(lengths(0.0, 10.0, 4.0).len(), 3);
        assert_eq!(lengths(0.0, 2.0, 4.0), vec![(0.0, 2.0)]);
    }

    #[test]
    fn a_kerb_near_the_drum_runs_in_steps_cut_clear_of_it() {
        let pv = paving();
        let disc = (Vec2::new(10.0, -3.0), 2.0);
        let edge = (Vec2::new(0.0, 0.0), Vec2::new(1.0, 0.0));
        let near = disc_span(disc.0, disc.1, edge.0, edge.1, 0.1, 6.0);
        let pieces = kerb_pieces(disc, edge, (0.0, 20.0), (0.1, 6.0), near, &pv, 30.0);
        // whole runs either side of the disc, kerb_step lengths over it
        assert!(pieces.iter().any(|p| p.0 == 0.0 && p.1 == 8.0));
        assert!(pieces.iter().any(|p| p.0 == 12.0 && p.1 == 20.0));
        assert!(pieces.iter().filter(|p| p.0 >= 8.0 && p.1 <= 12.0).count() >= 4);
        assert!(kerb_pieces(disc, edge, (0.0, 0.5), (0.1, 6.0), near, &pv, 30.0).is_empty());
    }
}
