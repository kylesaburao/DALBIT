//! `site.ring_furniture.main` (layer 4, package S6): the ring of trees in grates round `tree_r` in the free arcs
//! between the exits, columns and entry band, with lamps, benches and bins between (`ring_furniture`, `blocked`,
//! `free_arcs`, `put`); a piece within its reach of an owner's keep-out isn't placed.
//!
//! A piece within its reach of an owner's outline or a site block (the SiteView's `blocks` and `owners()`, the outlines
//! the owner keep-outs carry) isn't placed: the Python's plan rule (`dist_pt_poly` under the reach), never a test
//! against placed rows; the plan-region probes are S8's assertion checks.

pub mod arcs;

use geom::Vec2;
use geom::pymath::{degrees, py_divmod};
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishSet, Swatches};

use crate::consts::base::{D_BOLLARD_OFF, D_COLLAR, D_FRAME, D_SEED, D_TREE_ARC, D_TREE_R};
use crate::consts::landscape::BENCH_GAP_JOINTS;
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills::out::Out;
use crate::names::ids;
use crate::names::kinds::{Layer, RING_FURNITURE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::pieces::ground::keep_of;
use crate::pieces::kinds::{BENCH, BIN, GRATE, LAMP, TREE};
use crate::pieces::ring_furniture::arcs::{BlockInputs, blocked, free_arcs};
use crate::primaries::view::SiteView;

/// The ring's pieces in the Python's order, into `o`: trees in grates evenly in each free arc (`free`) about every
/// `tree_arc`; between two, a lamp, then a pair of benches facing the stadium with a bin either side, in turn. Each
/// tree's seed runs on from `D["seed"]`; a piece within its reach of a polygon of `keep` isn't placed, nor is a tree's
/// grate.
pub fn ring_pieces(o: &mut Out, v: &SiteView, free: &[(f64, f64)], keep: &[&[Vec2]]) -> Result<(), SiteError> {
    let rad = D_TREE_R;
    let st = &v.facts.district.street;
    let at = |ang: f64| {
        let p = v.at(ang, rad);
        [p.x, p.y, 0.0]
    };
    let mut seed = D_SEED as u64;
    for &(a0, arc) in free {
        let n = py_divmod(arc * rad, D_TREE_ARC).0 as usize;
        let angs: Vec<f64> = (0..n).map(|j| a0 + arc * (j as f64 + 0.5) / n as f64).collect();
        for (j, &ang) in angs.iter().enumerate() {
            seed += 1;
            if o.put(TREE, at(ang), 0.0, seed, st.tree_crown, keep)? {
                o.piece(GRATE, at(ang), 0.0, 0)?;
            }
            if j + 1 == n {
                continue;
            }
            let mid = (ang + angs[j + 1]) / 2.0;
            let inward = degrees(mid) + 180.0;
            if j % 2 == 0 {
                o.put(LAMP, at(mid), inward, 0, st.lamp_head_l, keep)?;
                continue;
            }
            let step = (st.bench_l + v.joint * BENCH_GAP_JOINTS) / 2.0;
            for sg in [-1.0, 1.0] {
                o.put(
                    BENCH,
                    at(mid + sg * step / rad),
                    inward,
                    0,
                    st.bench_l / 2.0 + D_FRAME,
                    keep,
                )?;
                let bin = mid + sg * (2.0 * step + st.bin_r) / rad;
                o.put(BIN, at(bin), 0.0, 0, D_FRAME, keep)?;
            }
        }
    }
    Ok(())
}

/// The ring's free arcs: the exits (with their bollards), the columns (a crown's reach past their collars) and the
/// entry band blocked.
#[must_use]
pub fn ring_arcs(v: &SiteView) -> Vec<(f64, f64)> {
    let st = &v.facts.district.street;
    let exits: Vec<(f64, f64)> = v.facts.archive.exits.iter().map(|e| (e.angle, e.width)).collect();
    let bv = v.frame().boulevard;
    free_arcs(&blocked(&BlockInputs {
        root: v.root,
        rad: D_TREE_R,
        crown: st.tree_crown,
        grate_w: st.grate_w,
        bollard_off: D_BOLLARD_OFF,
        collar: D_COLLAR,
        exits: &exits,
        columns: &v.columns,
        boulevard: (bv[0][1], bv[2][3]),
    }))
}

/// The ring from the Site's view: its pieces kept off the site's blocks and the owners.
/// It writes no part, so `swatches` (any set) only satisfies `Out::finish`.
pub fn ring_out(v: &SiteView, key: &str, swatches: &impl Swatches) -> Result<crate::ElementOut<FillFacts>, SiteError> {
    let owners = v.owners();
    let mut o = Out::new(ElementId::of(ids::SECTION, RING_FURNITURE, key)?);
    ring_pieces(&mut o, v, &ring_arcs(v), &keep_of(v, &owners))?;
    o.finish(FillFacts::default(), swatches, &v.facts.district)
}

/// `seoul.site.ring_furniture.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(RING_FURNITURE, key)
}

/// The build: the Site's view from the primaries, then [`ring_out`].
pub fn build(inputs: &BuildInputs, key: &str) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Pieces, &TowerKey::ALL)?;
    let swatches = FinishSet::from_inputs(inputs, std::iter::empty())?;
    Ok(ring_out(&v, key, &swatches)?)
}

/// `seoul.site.ring_furniture.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Pieces).nodes(reads)?.nodes(extra)?.sources(consts);
    let owned = key.to_owned();
    element_node(ctx, RING_FURNITURE, key, inputs, move |i| build(i, &owned))
}
