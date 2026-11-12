//! `site.service_head.<head>` (layer 3, package S6): a service head's pavilion over Below's stair: walls, the roof
//! with its eaves, the door leaf in its gate model, the lettered signs and its path to the yard's link
//! (`service_heads`, `head_top`, `walls_round`, `pavilion_over`, `clear_path`; `seoul_landscape.py:767`).
//!
//! The pavilion keeps a joint off every other owner but its own opening's shaft. A head off the plaza gets a path from
//! its door past its kerb: from a north or south door east or west to the yard's link (`site.footpath.yard`'s
//! `yard_link_x`), under a pad there; from an east or west door south or north along the kerb to the yard's edge, or
//! to the ring plaza's edge where the plaza lies between. A head lost inside another owner (no `site.head` fact) lays
//! nothing.

pub mod path;
pub mod top;
pub mod walls;

use geom::Vec2;
use geom::pymath::dist;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::locate::in_poly;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishSet, Swatches};
use seoul_core::sources::kit_number_from;
use seoul_core::{ElementId, ElementOut};

use crate::consts::base::kit_reads::{BRASS_LINE_PATH, COPLANAR_SET_PATH, DOOR_H};
use crate::consts::base::{D_FRAME, D_PAD, D_PATH, D_PAVILION_H, D_PLAZA_R};
use crate::consts::landscape::{HEAD_PAD, PATH_SUFFIX, PLAN_TABLE};
use crate::error::SiteError;
use crate::facts::{Face, FillFacts, Lost};
use crate::fills::out::{Out, finish_keys};
use crate::fills::path::{Paving, pad};
use crate::fills::service_head::path::{Clear, clear_path, to_plaza};
use crate::fills::service_head::top::{Top, head_top};
use crate::fills::service_head::walls::{Walls, walls_round};
use crate::fills::walk::towers_of;
use crate::names::ids;
use crate::names::kinds::{Layer, SERVICE_HEAD};
use crate::names::rows::finish::{F_BRASS, F_BRONZE, F_DARK, F_GLOW, F_INK, F_SLAB};
use crate::names::rows::role;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::frame::doors::head_door_point;
use crate::primaries::view::{SiteView, ViewHead, poly_center, rect_poly};

/// The finishes a head writes (its sign colour among them), then its path's (`fills::path::FINISHES`).
pub const FINISHES: [&str; 10] = [
    F_DARK,
    F_SLAB,
    F_BRASS,
    F_BRONZE,
    F_GLOW,
    F_INK,
    crate::fills::path::FINISHES[0],
    crate::fills::path::FINISHES[1],
    crate::fills::path::FINISHES[2],
    crate::fills::path::FINISHES[3],
];

/// The Kit and Plan values a head reads.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct HeadKit {
    /// Kit.Detail's `COPLANAR_SET`.
    pub set: f64,
    /// Kit.Detail's `BRASS_LINE`.
    pub brass_w: f64,
    /// Plan's `DOOR_H`.
    pub door_h: f64,
}

impl HeadKit {
    /// From a node's Kit inputs.
    pub fn from_inputs(inputs: &BuildInputs) -> Result<Self, graph::BuildError> {
        Ok(Self {
            set: kit_number_from(inputs, &COPLANAR_SET_PATH)?,
            brass_w: kit_number_from(inputs, &BRASS_LINE_PATH)?,
            door_h: kit_number_from(inputs, &[PLAN_TABLE, DOOR_H])?,
        })
    }
}

/// The pavilion over `head` into `o` (`pavilion_over`): its walls and top, cut clear of every owner but its own
/// opening's shaft. Its door's face, wall edge and gap, with the sign plates it couldn't lay pushed to `lost`.
fn pavilion(
    o: &mut Out,
    v: &SiteView,
    head: &ViewHead,
    k: &HeadKit,
    lost: &mut Vec<Lost>,
) -> Result<walls::Door, SiteError> {
    let name = head.opening_name.name;
    let meta = o.house_meta(role::SERVICE_HEAD, name)?;
    let all = v.owners();
    let opening = rect_poly(&head.opening);
    let owners: Vec<&[Vec2]> = all
        .iter()
        .filter(|w| !in_poly(poly_center(&w.poly), &opening))
        .map(|w| w.poly.as_slice())
        .collect();
    let d = &v.facts.district;
    let walls = Walls {
        rect: head.rect,
        opening: head.opening,
        sides: &head.walls,
        h: D_PAVILION_H,
        face: head.door,
        span: head.span,
        road_z: d.road_z,
        door_h: k.door_h,
        joint: v.joint,
        meta,
    };
    let door = walls_round(o, &walls, &owners)?;
    let top = Top {
        name,
        rect: head.rect,
        opening: head.opening,
        door,
        h: D_PAVILION_H,
        eaves: &head.eaves,
        joint: v.joint,
        brass_w: k.brass_w,
        door_h: k.door_h,
        meta,
    };
    lost.extend(head_top(o, &top, &owners)?);
    Ok(door)
}

/// The head `key` from the Site's view and the yard link's x into an element.
pub fn head_out(
    v: &SiteView,
    key: &str,
    link_x: Option<f64>,
    k: &HeadKit,
    swatches: &impl Swatches,
) -> Result<ElementOut<FillFacts>, SiteError> {
    let mut o = Out::new(ElementId::of(ids::SECTION, SERVICE_HEAD, key)?);
    let mut lost = Vec::new();
    let Some(head) = v.heads.iter().find(|h| h.opening_name.key == key) else {
        return o.finish(FillFacts::default(), swatches, &v.facts.district);
    };
    let door = pavilion(&mut o, v, head, k, &mut lost)?;
    if dist(head_door_point(&head.rect, head.door, head.span, 0.0), v.root) >= D_PLAZA_R {
        let pv = Paving::new(&v.facts.district, k.set);
        let all = v.owners();
        let owners: Vec<&[Vec2]> = all.iter().map(|w| w.poly.as_slice()).collect();
        let blocks: Vec<&[Vec2]> = v.blocks.iter().map(Vec::as_slice).collect();
        let c = Clear {
            pv: &pv,
            blocks: &blocks,
            owners: &owners,
        };
        let name = format!("{}{PATH_SUFFIX}", head.opening_name.name);
        let out = if matches!(door.face, Face::N | Face::E) {
            1.0
        } else {
            -1.0
        };
        let off = door.edge + out * (D_FRAME + D_PATH / 2.0);
        if matches!(door.face, Face::N | Face::S) {
            let x = link_x.ok_or_else(|| SiteError::Name(format!("{name}: no yard link x")))?;
            let ends = (Vec2::new(door.g0, off), Vec2::new(x, off));
            if clear_path(&mut o, &c, &name, ends, &mut lost)?.is_some() {
                let s = D_PATH + 2.0 * D_PAD;
                pad(&mut o, &pv, Vec2::new(x, off), (s, s), 0.0, HEAD_PAD)?;
            }
        } else {
            let [_, yy0, _, yy1] = v.yard();
            let (j, root) = (v.joint, v.root);
            if door.g0 >= yy1 {
                let a = Vec2::new(off, door.g1);
                let b = to_plaza(root, j, a, Vec2::new(off, yy1 + j));
                clear_path(&mut o, &c, &name, (a, b), &mut lost)?;
            } else if door.g1 <= yy0 {
                let a = Vec2::new(off, door.g0);
                let b = to_plaza(root, j, a, Vec2::new(off, yy0 - j));
                clear_path(&mut o, &c, &name, (a, b), &mut lost)?;
            } else {
                lost.push(Lost {
                    name,
                    why: format!(
                        "its {:?} door lies beside the yard (y {:.1} to {:.1}), not north or south of it",
                        door.face, door.g0, door.g1
                    ),
                });
            }
        }
    }
    o.finish(
        FillFacts {
            lost,
            ..FillFacts::default()
        },
        swatches,
        &v.facts.district,
    )
}

/// `seoul.site.service_head.<key>` (`key` a key of `names::ids::HEADS`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(SERVICE_HEAD, key)
}

/// The yard link's x from `site.footpath.yard`'s facts.
pub fn yard_link_x(inputs: &BuildInputs) -> Result<Option<f64>, graph::BuildError> {
    let id = crate::fills::footpath::id(ids::YARD_PATH)?;
    let out: ElementOut<FillFacts> = inputs.get(&ids::link(Layer::Fill, &id)?)?;
    Ok(out.facts.yard_link_x)
}

/// The build: the Site's view, the yard link's x and the Kit values, then [`head_out`].
pub fn build(inputs: &BuildInputs, towers: &[TowerKey], key: &str) -> BuildResult<FillFacts> {
    let v = SiteView::from_inputs(inputs, Layer::Fill, towers)?;
    let link_x = yard_link_x(inputs)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(head_out(&v, key, link_x, &HeadKit::from_inputs(inputs)?, &swatches)?)
}

/// `seoul.site.service_head.<key>`: the primaries (`fills::primaries`), `extra` (`site.footpath.yard`), then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    let (owned, towers) = (key.to_owned(), towers_of(reads));
    element_node(ctx, SERVICE_HEAD, key, inputs, move |i| build(i, &towers, &owned))
}
