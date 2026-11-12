//! `site.head.<head>` (layer 2): a service head's box over one of Below's stairs (`Site.heads`,
//! `seoul_landscape_base.py:290`): walls on the sides no footprint part or column closes ([`closed`]), cut clear of
//! them by `JOINT` (`clip_all`), reserving `head` grown by `JOINT` over the plate's band. A head whose opening isn't
//! on the site (`site.opening.<head>` is `None`) is a recorded give-up (`lost_heads`): `None`, no keep-out. The frame
//! fits its eaves and door once the roads are final. Inputs: its opening, the footprints, the columns, the district's
//! facts.

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;
use poly::Rect;
use poly::fit::clip_all;

use crate::consts::base::D_WALL;
use crate::consts::geom::MIN_PIECE;
use crate::error::SiteError;
use crate::facts::{District, Footprint, Head, PlateOpening};
use crate::names::ids::{self, OpeningName};
use crate::names::keepout::HEAD as HEAD_CLASS;
use crate::names::kinds::{HEAD, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::keep::{element, joint_clearance, prism_keep_outs};
use crate::primaries::view::{closed, fact, rect_poly};

/// The sides of a box, `Site.closed`'s numbering.
const SIDES: [u8; 4] = [0, 1, 2, 3];
/// The yaw of an axis-aligned rect.
const AXIS_YAW: f64 = 0.0;

/// `seoul.site.head.<head>`.
pub fn id(h: OpeningName) -> Result<NodeId, SiteError> {
    ids::site(HEAD, h.key)
}

/// The head over `opening`: walled on each side no solid (`solids`: the footprints' convex parts, then the columns, as
/// the Python's order) closes, grown there by a wall, then cut clear of the solids by `joint`.
pub fn head(opening: &PlateOpening, solids: &[Vec<Vec2>], joint: f64) -> Result<Head, SiteError> {
    let over = opening.rect;
    let walls: Vec<u8> = SIDES
        .into_iter()
        .filter(|&k| !closed(&over, k, solids, joint))
        .collect();
    let grow = SIDES.map(|k| if walls.contains(&k) { D_WALL } else { 0.0 });
    let b = [
        over[0] - grow[0],
        over[1] - grow[1],
        over[2] + grow[2],
        over[3] + grow[3],
    ];
    let centre = Vec2::new((b[0] + b[2]) / 2.0, (b[1] + b[3]) / 2.0);
    let r = Rect::new(centre, (b[2] - b[0]) / 2.0, (b[3] - b[1]) / 2.0, AXIS_YAW);
    let polys: Vec<&[Vec2]> = solids.iter().map(Vec::as_slice).collect();
    let cut = clip_all(&r, &polys, joint, MIN_PIECE)
        .ok_or_else(|| SiteError::Name(format!("{}'s head is cut away by the owners", opening.key)))?;
    let (c, hu, hv) = (cut.centre, cut.hu, cut.hv);
    Ok(Head {
        key: opening.key.clone(),
        rect: [c.x - hu, c.y - hv, c.x + hu, c.y + hv],
        opening: over,
        walls,
    })
}

/// The head's keep-out: its box grown by `JOINT` (none for a lost head).
pub fn keep_outs(owner: &NodeId, h: Option<&Head>, d: &District) -> Result<Vec<KeepOut>, SiteError> {
    let polys: Vec<_> = h.iter().map(|h| rect_poly(&h.rect)).collect();
    prism_keep_outs(owner, HEAD_CLASS, &polys, d, &joint_clearance(d)?)
}

/// The solids a head is closed and cut by: the footprints' convex parts in tower order, then the columns.
#[must_use]
pub fn solids(footprints: &[Footprint], columns: &[Vec<Vec2>]) -> Vec<Vec<Vec2>> {
    footprints
        .iter()
        .flat_map(|f| f.parts.iter().cloned())
        .chain(columns.iter().cloned())
        .collect()
}

/// The build of head `h` over the footprints `fps`.
pub fn build(h: OpeningName, fps: &[NodeId], inputs: &BuildInputs) -> BuildResult<Option<Head>> {
    let at = Layer::Primary;
    let opening: Option<PlateOpening> = fact(inputs, at, &super::opening::id(h)?)?;
    let footprints = fps
        .iter()
        .map(|f| fact(inputs, at, f))
        .collect::<Result<Vec<Footprint>, _>>()?;
    let columns: Vec<Vec<Vec2>> = fact(inputs, at, &super::columns::id()?)?;
    let district: District = fact(inputs, at, &crate::inputs::district::id()?)?;
    let got = match opening {
        Some(o) => Some(head(&o, &solids(&footprints, &columns), district.joint)?),
        None => None,
    };
    let keep = keep_outs(&id(h)?, got.as_ref(), &district)?;
    Ok(element(HEAD, h.key, keep, got)?)
}

/// `seoul.site.head.<head>`: its opening, the footprints, the columns, the district's facts.
pub fn node(ctx: &NodeCtx, h: OpeningName, footprints: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&super::opening::id(h)?)?
        .nodes(footprints)?
        .node(&super::columns::id()?)?
        .node(&crate::inputs::district::id()?)?;
    let fps = footprints.to_vec();
    element_node(ctx, HEAD, h.key, inputs, move |i| build(h, &fps, i))
}
