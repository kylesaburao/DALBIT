//! `site.ring_furniture.main` (layer 4, package S6): the ring of trees in grates round `tree_r` in the free arcs
//! between the exits, columns and entry band, with lamps, benches and bins between (`ring_furniture`, `blocked`,
//! `free_arcs`, `put`); a piece within its reach of an owner's keep-out isn't placed.

pub mod arcs;

use geom::Vec2;
use geom::pymath::{degrees, py_divmod};
use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::consts::base::{D_FRAME, D_SEED, D_TREE_ARC, D_TREE_R};
use crate::consts::landscape::BENCH_GAP_JOINTS;
use crate::error::SiteError;
use crate::facts::{FillFacts, PieceRow, StreetDims};
use crate::names::ids;
use crate::names::kinds::{Layer, RING_FURNITURE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::pieces::put::{BENCH, BIN, GRATE, LAMP, TREE, piece, put};

/// What the ring's layout reads besides its free arcs and the owners.
#[derive(Clone, Copy, Debug)]
pub struct Ring<'a> {
    /// The root.
    pub root: Vec2,
    /// The StreetKit dimensions.
    pub street: &'a StreetDims,
    /// The house joint (`JOINT`).
    pub joint: f64,
}

/// The point at `ang` radians and radius `rad` about `root` (`Site.at`).
fn at(root: Vec2, ang: f64, rad: f64) -> Vec2 {
    Vec2::new(root.x + rad * ang.cos(), root.y + rad * ang.sin())
}

/// The ring's pieces in the Python's order: trees in grates evenly in each free arc about every `tree_arc`; between
/// two, a lamp, then a pair of benches facing the stadium with a bin either side, in turn. Each tree's seed runs on
/// from `D["seed"]`; a piece within its reach of a polygon of `keep` isn't placed, nor is a tree's grate.
#[must_use]
pub fn ring_pieces(ring: &Ring<'_>, free: &[(f64, f64)], keep: &[&[Vec2]]) -> Vec<PieceRow> {
    let rad = D_TREE_R;
    let st = ring.street;
    let mut seed = D_SEED as u64;
    let mut out = Vec::new();
    for &(a0, arc) in free {
        let n = py_divmod(arc * rad, D_TREE_ARC).0 as usize;
        let angs: Vec<f64> = (0..n).map(|j| a0 + arc * (j as f64 + 0.5) / n as f64).collect();
        for (j, &ang) in angs.iter().enumerate() {
            let p = at(ring.root, ang, rad);
            seed += 1;
            if put(&mut out, keep, piece(TREE, p, 0.0, 0.0, seed), st.tree_crown) {
                out.push(piece(GRATE, p, 0.0, 0.0, 0));
            }
            if j + 1 == n {
                continue;
            }
            let mid = (ang + angs[j + 1]) / 2.0;
            let inward = degrees(mid) + 180.0;
            if j % 2 == 0 {
                put(
                    &mut out,
                    keep,
                    piece(LAMP, at(ring.root, mid, rad), 0.0, inward, 0),
                    st.lamp_head_l,
                );
                continue;
            }
            let step = (st.bench_l + ring.joint * BENCH_GAP_JOINTS) / 2.0;
            for sg in [-1.0, 1.0] {
                let bench = at(ring.root, mid + sg * step / rad, rad);
                put(
                    &mut out,
                    keep,
                    piece(BENCH, bench, 0.0, inward, 0),
                    st.bench_l / 2.0 + D_FRAME,
                );
                let bin = at(ring.root, mid + sg * (2.0 * step + st.bin_r) / rad, rad);
                put(&mut out, keep, piece(BIN, bin, 0.0, 0.0, 0), D_FRAME);
            }
        }
    }
    out
}

/// `seoul.site.ring_furniture.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(RING_FURNITURE, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(RING_FURNITURE)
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
    element_node(ctx, RING_FURNITURE, key, inputs, build)
}
