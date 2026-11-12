//! `site.path_lamps.main` (layer 4, package S6): lamps every `lamp_step` just off the grounds' flush paths and walks,
//! none on paving or near an owner (`path_lamps`).
//!
//! A piece within its reach of an owner's outline or a site block (the SiteView's `blocks` and `owners()`, the outlines
//! the owner keep-outs carry) isn't placed: the Python's plan rule (`dist_pt_poly` under the reach), never a test
//! against placed rows; the plan-region probes are S8's assertion checks.

use geom::Vec2;
use geom::pymath::{degrees, dist};
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishSet, Swatches};
use seoul_core::sources::kit_number_from;
use seoul_core::{ElementId, ElementOut};

use crate::consts::base::kit_reads::COPLANAR_SET_PATH;
use crate::consts::base::{D_LAMP_OFF, D_LAMP_STEP, D_PLAZA_R, D_TILE_T};
use crate::consts::landscape::{LAMP_OWNER_MARGIN, TOWER_PATH_PREFIX, WALK_WORD};
use crate::error::SiteError;
use crate::facts::{FillFacts, PathLine};
use crate::fills::out::Out;
use crate::names::ids;
use crate::names::kinds::{Layer, PATH_LAMPS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::pieces::ground::{Ground, Tops, tile_entries, tops_of};
use crate::pieces::kinds::LAMP;
use crate::primaries::view::{SiteView, poly_center};

/// The side of `path` a lamp stands on: 1 left of a to b, -1 right; a tower's walk's outer edge, away from the
/// footprint whose vertex mean lies nearest its start.
fn side(path: &PathLine, u: Vec2, foundations: &[Vec<Vec2>]) -> f64 {
    if !(path.name.starts_with(TOWER_PATH_PREFIX) && path.name.contains(WALK_WORD)) {
        return 1.0;
    }
    let mut best: Option<(f64, Vec2)> = None;
    for f in foundations {
        let c = poly_center(f);
        let d = dist(c, path.a);
        if best.is_none_or(|(b, _)| d < b) {
            best = Some((d, c));
        }
    }
    match best {
        Some((_, c)) if (c.x - path.a.x) * -u.y + (c.y - path.a.y) * u.x >= 0.0 => -1.0,
        _ => 1.0,
    }
}

/// The lamps along `paths` (in the Python's `o.paths` order) into `o`, `z` their foot: each flush path at least
/// `lamp_step` long gets a lamp every `lamp_step` from half a step in, `lamp_off` off its edge, its head reaching over
/// it; none on paving, near an owner or over the plaza.
pub fn lamps(o: &mut Out, g: &Ground<'_>, z: f64, paths: &[PathLine]) -> Result<(), SiteError> {
    let reach = g.view.facts.district.street.lamp_foot_r;
    for path in paths {
        let ln = dist(path.a, path.b);
        if path.top != 0.0 || ln < D_LAMP_STEP {
            continue;
        }
        let u = Vec2::new((path.b.x - path.a.x) / ln, (path.b.y - path.a.y) / ln);
        let sd = side(path, u, &g.view.foundations);
        let off = sd * (path.width / 2.0 + D_LAMP_OFF);
        for d in poly::spans::frange(D_LAMP_STEP / 2.0, ln - D_LAMP_STEP / 2.0, D_LAMP_STEP) {
            let p = Vec2::new(path.a.x + u.x * d - u.y * off, path.a.y + u.y * d + u.x * off);
            if g.paved.covered(p, reach + g.view.joint) || !g.clear_of_owners(p, reach + LAMP_OWNER_MARGIN) {
                continue;
            }
            if dist(p, g.view.root) < D_PLAZA_R + reach {
                continue;
            }
            o.piece(LAMP, [p.x, p.y, z], degrees((-u.x * sd).atan2(u.y * sd)), 0)?;
        }
    }
    Ok(())
}

/// The lamps from the Site's view, the paths in lay order and the walkable tops, `set` Kit's `COPLANAR_SET` (no part
/// is written, so `swatches` only satisfies `Out::finish`).
pub fn lamps_out(
    v: &SiteView,
    key: &str,
    paths: &[PathLine],
    paved: &Tops,
    set: f64,
    swatches: &impl Swatches,
) -> Result<ElementOut<FillFacts>, SiteError> {
    let owners = v.owners();
    let none = Tops::default();
    let g = Ground {
        view: v,
        paved,
        lawn: &none,
        owners: owners
            .iter()
            .map(|w| w.poly.as_slice())
            .chain(v.blocks.iter().map(Vec::as_slice))
            .collect(),
    };
    let mut o = Out::new(ElementId::of(ids::SECTION, PATH_LAMPS, key)?);
    lamps(&mut o, &g, -(D_TILE_T + set), paths)?;
    o.finish(FillFacts::default(), swatches, &v.facts.district)
}

/// The build: the Site's view, the paths of the fill nodes in `extra` (in their order), the tops from its tiles, Kit's
/// `COPLANAR_SET`, then [`lamps_out`].
pub fn build(inputs: &BuildInputs, key: &str, extra: &[NodeId]) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Pieces, &TowerKey::ALL)?;
    let mut paths = Vec::new();
    for id in extra.iter().filter(|id| id.kind() != keepout::TILE_KIND) {
        let out: ElementOut<FillFacts> = inputs.get(&ids::link(Layer::Pieces, id)?)?;
        paths.extend(out.facts.paths);
    }
    let (paved, _) = tops_of(&tile_entries(inputs, extra)?);
    let set = kit_number_from(inputs, &COPLANAR_SET_PATH)?;
    let swatches = FinishSet::from_inputs(inputs, std::iter::empty())?;
    Ok(lamps_out(&v, key, &paths, &paved, set, &swatches)?)
}

/// `seoul.site.path_lamps.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(PATH_LAMPS, key)
}

/// `seoul.site.path_lamps.<key>`: the primaries (`fills::primaries`), `extra` (the fills that lay paths, and the
/// `paved` tiles), then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Pieces).nodes(reads)?.nodes(extra)?.sources(consts);
    let (owned, reads_after) = (key.to_owned(), extra.to_vec());
    element_node(ctx, PATH_LAMPS, key, inputs, move |i| build(i, &owned, &reads_after))
}
