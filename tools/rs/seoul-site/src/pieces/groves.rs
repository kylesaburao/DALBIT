//! `site.groves.main` (layer 4, package S6): the groves: seeded centres and jittered trees on the lawn, each candidate
//! tested against the keep-out registry (`paved`, `lawn`, the owners), never against placed rows (`groves`).
//!
//! The draws are the Python's, draw for draw (`random.Random(D["seed"])`, b5's ruling R2): up to `GROVE_TRIES`
//! centres drawn over the grounds, each kept when it is clear and further than `grove_r` from every kept centre; then
//! per centre a jittered `tree_pitch` grid within `grove_r`, each tree kept when it is clear and `tree_pitch` from every
//! kept tree; then each tree's seed.
//!
//! A piece within its reach of an owner's outline or a site block (the SiteView's `blocks` and `owners()`, the outlines
//! the owner keep-outs carry) isn't placed: the Python's plan rule (`dist_pt_poly` under the reach), never a test
//! against placed rows; the plan-region probes are S8's assertion checks.

use geom::Vec2;
use geom::pymath::{dist, hypot};
use graph::{BuildInputs, Node, NodeId, SourceId};
use pyrandom::Random;
use seoul_core::ElementId;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishSet, Swatches};
use seoul_core::sources::kit_number_from;

use crate::consts::base::kit_reads::COPLANAR_SET_PATH;
use crate::consts::base::{D_GROVE_R, D_GROVES, D_PLAZA_R, D_SEED, D_TILE_T, D_TREE_CLEAR, D_TREE_PITCH};
use crate::consts::landscape::{GROVE_JITTER_DIV, GROVE_TRIES, TREE_SEED_BITS};
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills::out::Out;
use crate::names::ids;
use crate::names::kinds::{GROVES, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::pieces::ground::{Ground, Tops, tile_entries, tops_of};
use crate::pieces::kinds::TREE;
use crate::primaries::view::{SiteView, rect_poly};

/// Whether a grove tree may stand at `p` (`groves.ok`): off the plaza by `tree_clear`, on the grounds that far in, on
/// the lawn, `tree_clear` off every walkable top and every owner.
#[must_use]
pub fn clear(g: &Ground<'_>, p: Vec2) -> bool {
    let c = D_TREE_CLEAR;
    if hypot(p.x - g.view.root.x, p.y - g.view.root.y) < D_PLAZA_R + c {
        return false;
    }
    if !g.view.inside(p, c) {
        return false;
    }
    if !g.lawn.covered(p, 0.0) || g.paved.covered(p, c) {
        return false;
    }
    g.clear_of_owners(p, c)
}

/// The groves' trees in the Python's order into `o`, `z` their foot (the lawn's top), with `ok` the clearance test
/// ([`clear`]).
pub fn grove_trees(o: &mut Out, g: &Ground<'_>, z: f64, ok: impl Fn(Vec2) -> bool) -> Result<(), SiteError> {
    let mut rng = Random::new(D_SEED as i128);
    let b = g.view.frame().bounds;
    let (x0, y0, x1, y1) = (b[0], b[1], g.x1(), b[3]);
    let (r, pitch) = (D_GROVE_R, D_TREE_PITCH);
    let mut centres: Vec<Vec2> = Vec::new();
    let mut tries = 0;
    while (centres.len() as f64) < D_GROVES && tries < GROVE_TRIES {
        tries += 1;
        let x = rng.uniform(x0, x1);
        let p = Vec2::new(x, rng.uniform(y0, y1));
        if ok(p) && centres.iter().all(|&c| dist(p, c) > r) {
            centres.push(p);
        }
    }
    let jitter = pitch / GROVE_JITTER_DIV;
    let mut trees: Vec<Vec2> = Vec::new();
    for &c in &centres {
        for gx in poly::spans::frange(c.x - r, c.x + r, pitch) {
            for gy in poly::spans::frange(c.y - r, c.y + r, pitch) {
                let x = gx + rng.uniform(-jitter, jitter);
                let p = Vec2::new(x, gy + rng.uniform(-jitter, jitter));
                if dist(p, c) <= r && ok(p) && trees.iter().all(|&q| dist(p, q) >= pitch) {
                    trees.push(p);
                }
            }
        }
    }
    for p in trees {
        let seed = rng
            .randrange(1, 1 << TREE_SEED_BITS, 1)
            .map_err(|e| SiteError::Name(format!("a grove tree's seed: {e}")))?;
        o.piece(TREE, [p.x, p.y, z], 0.0, seed.unsigned_abs())?;
    }
    Ok(())
}

/// The groves from the Site's view and the fills' tops, `set` Kit's `COPLANAR_SET` (no part is written, so `swatches`
/// only satisfies `Out::finish`).
pub fn groves_out(
    v: &SiteView,
    key: &str,
    paved: &Tops,
    lawn: &Tops,
    set: f64,
    swatches: &impl Swatches,
) -> Result<crate::ElementOut<FillFacts>, SiteError> {
    let owners = v.owners();
    let yard = rect_poly(&v.yard());
    let g = Ground {
        view: v,
        paved,
        lawn,
        owners: owners
            .iter()
            .map(|w| w.poly.as_slice())
            .chain(std::iter::once(yard.as_slice()))
            .chain(v.blocks.iter().map(Vec::as_slice))
            .collect(),
    };
    let mut o = Out::new(ElementId::of(ids::SECTION, GROVES, key)?);
    grove_trees(&mut o, &g, -(D_TILE_T + set), |p| clear(&g, p))?;
    o.finish(FillFacts::default(), swatches, &v.facts.district)
}

/// The build: the Site's view, the tops from the tiles in `extra`, Kit's `COPLANAR_SET`, then [`groves_out`].
pub fn build(inputs: &BuildInputs, key: &str, extra: &[NodeId]) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Pieces, &TowerKey::ALL)?;
    let (paved, lawn) = tops_of(&tile_entries(inputs, extra)?);
    let set = kit_number_from(inputs, &COPLANAR_SET_PATH)?;
    let swatches = FinishSet::from_inputs(inputs, std::iter::empty())?;
    Ok(groves_out(&v, key, &paved, &lawn, set, &swatches)?)
}

/// `seoul.site.groves.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(GROVES, key)
}

/// `seoul.site.groves.<key>`: the primaries (`fills::primaries`), `extra` (the `paved` and `lawn` tiles), then
/// `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Pieces).nodes(reads)?.nodes(extra)?.sources(consts);
    let (owned, tiles) = (key.to_owned(), extra.to_vec());
    element_node(ctx, GROVES, key, inputs, move |i| build(i, &owned, &tiles))
}
