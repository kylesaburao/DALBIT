//! `site.path_lamps.main` (layer 4, package S6): lamps every `lamp_step` just off the grounds' flush paths and walks,
//! none on paving or near an owner (`path_lamps`).

use geom::Vec2;
use geom::pymath::{degrees, dist};
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::polygon::vertex_mean;

use crate::consts::base::{D_LAMP_OFF, D_LAMP_STEP, D_PLAZA_R};
use crate::consts::landscape::{LAMP_OWNER_MARGIN, TOWER_PATH_PREFIX, WALK_WORD};
use crate::error::SiteError;
use crate::facts::{FillFacts, PathLine, PieceRow};
use crate::names::ids;
use crate::names::kinds::{Layer, PATH_LAMPS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::pieces::frange;
use crate::pieces::ground::{Ground, covered};
use crate::pieces::put::{LAMP, piece};

/// What the lamps read besides the grounds.
#[derive(Clone, Copy, Debug)]
pub struct Lamps<'a> {
    /// A lamp's foot's reach (`STREET["lamp"]["foot_r"]`).
    pub foot_r: f64,
    /// The house joint.
    pub joint: f64,
    /// The lamps' foot (the lawn's top).
    pub z: f64,
    /// The towers' footprints, in `TOWER_NAMES` order.
    pub foundations: &'a [Vec<Vec2>],
}

/// The side of `path` a lamp stands on: 1 left of a to b, -1 right; a tower's walk's outer edge, away from the
/// footprint whose vertex mean lies nearest its start.
fn side(path: &PathLine, u: Vec2, foundations: &[Vec<Vec2>]) -> Result<f64, poly::PolyError> {
    if !(path.name.starts_with(TOWER_PATH_PREFIX) && path.name.contains(WALK_WORD)) {
        return Ok(1.0);
    }
    let mut best: Option<(f64, Vec2)> = None;
    for f in foundations {
        let c = vertex_mean(f)?;
        let d = dist(c, path.a);
        if best.is_none_or(|(b, _)| d < b) {
            best = Some((d, c));
        }
    }
    Ok(match best {
        Some((_, c)) if (c.x - path.a.x) * -u.y + (c.y - path.a.y) * u.x >= 0.0 => -1.0,
        _ => 1.0,
    })
}

/// The lamps along `paths` (in the Python's `o.paths` order): each flush path at least `lamp_step` long gets a lamp
/// every `lamp_step` from its middle out, `lamp_off` off its edge, its head reaching over it; none on paving, near an
/// owner or over the plaza.
pub fn lamps(g: &Ground<'_>, l: &Lamps<'_>, paths: &[PathLine]) -> Result<Vec<PieceRow>, poly::PolyError> {
    let reach = l.foot_r;
    let mut out = Vec::new();
    for path in paths {
        let ln = dist(path.a, path.b);
        if path.top != 0.0 || ln < D_LAMP_STEP {
            continue;
        }
        let u = Vec2::new((path.b.x - path.a.x) / ln, (path.b.y - path.a.y) / ln);
        let sd = side(path, u, l.foundations)?;
        let off = sd * (path.width / 2.0 + D_LAMP_OFF);
        for d in frange(D_LAMP_STEP / 2.0, ln - D_LAMP_STEP / 2.0, D_LAMP_STEP) {
            let p = Vec2::new(path.a.x + u.x * d - u.y * off, path.a.y + u.y * d + u.x * off);
            if covered(g.paved, p, reach + l.joint) || !g.clear_of_owners(p, reach + LAMP_OWNER_MARGIN) {
                continue;
            }
            if dist(p, g.root) < D_PLAZA_R + reach {
                continue;
            }
            out.push(piece(LAMP, p, l.z, degrees((-u.x * sd).atan2(u.y * sd)), 0));
        }
    }
    Ok(out)
}

/// `seoul.site.path_lamps.<key>` (`key` `names::ids::MAIN`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(PATH_LAMPS, key)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(PATH_LAMPS)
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
    element_node(ctx, PATH_LAMPS, key, inputs, build)
}
