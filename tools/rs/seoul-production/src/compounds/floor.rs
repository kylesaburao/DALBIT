//! `production.compound_floor.<n>` (layer 1, package PR1): a compound's `Compounds` row before its riser
//! ([`CompoundParts`]) and its floor items reserved as `compound-floor` before its riser is placed (`_floor_items`,
//! `seoul_production_compounds.py:511`): each cabinet with `CAB_BASE`'s reveal, each column's base plate, the cable
//! tray's foot and each fence post's foot plate, as the plinth-local rectangles the riser guard breaks at, and each
//! reserved as that footprint through the plinth (the floor the item stands on, which the riser well must not cut).
//!
//! The node's layout ([`CompoundFloor`]) carries the row, the items with their kinds (the keep-outs' order) and the
//! riser's site in archive metres ([`RiserSite`]): the riser is fitted in the archive frame as the Python fits it, so
//! its box keeps the page's thousandths (`crate::risers`).

use geom::solid::Block;
use geom::{Frame, RowAngles, Solid, Vec3};
use graph::{BuildInputs, Node, NodeId, SourceId};
use keepout::{Clearance, KeepOut};
use seoul_core::archive::Object;
use seoul_core::facts::production::CompoundIndex;
use seoul_core::frames::Frames;
use seoul_core::keepouts::CONTACT;
use seoul_core::sources::{frames_from, frames_inputs};
use seoul_core::{ElementId, ElementRows};
use serde::{Deserialize, Serialize};

use crate::compound_index::{CompoundObjects, beam_of, box_of, compound_index_id, objects_from};
use crate::compounds::detail::{BASE_PLATE, CAB_BASE, FENCE_FOOT, role};
use crate::compounds::fence::{free_ends, posts};
use crate::compounds::plan::{Rect, box_corners, frame};
use crate::compounds::table::{CompoundParts, compound_parts, fence_frame};
use crate::error::{ProductionError, Result};
use crate::names::ids;
use crate::names::keepout::{COMPOUND_FLOOR as FLOOR_CLASS, class};
use crate::names::kinds::{COMPOUND_FLOOR, Layer};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};

/// A compound floor node's place and reads.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CompoundFloorSpec {
    /// The compound (1 to 8).
    pub n: u32,
    /// The archive objects it reads (its members: plinth, pad, fences, cabinets, the pylon's members).
    pub sources: Vec<SourceId>,
}

/// What a floor item is.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum FloorKind {
    /// A cabinet with its base's reveal.
    Cabinet,
    /// A column's base plate.
    BasePlate,
    /// The cable tray's foot.
    TrayFoot,
    /// A fence post's foot plate.
    FenceFoot,
}

impl FloorKind {
    /// Whether the riser well stands clear of it: the cabinets and base plates (`_house_detail`'s); a fence foot reaches
    /// over the well's edge where the riser stands against the fence (`_hatch`'s and `_fence_reach`'s reach).
    #[must_use]
    pub const fn riser_clears(self) -> bool {
        matches!(self, Self::Cabinet | Self::BasePlate)
    }
}

/// A floor item: its kind and its plinth-local rectangle (u0, u1, v0, v1).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct FloorItem {
    /// Its kind.
    pub kind: FloorKind,
    /// Its rectangle.
    pub rect: Rect,
}

/// `_floor_items`: what stands on the plinth beside the well, in the Python's order.
#[must_use]
pub fn floor_items(c: &CompoundParts) -> Vec<FloorItem> {
    let f = frame(&c.plinth);
    let local_box = |points: &[(f64, f64)], grow: f64| {
        let loc: Vec<(f64, f64)> = points.iter().map(|&p| f.to_local(p)).collect();
        let pick = |g: fn(&(f64, f64)) -> f64, low: bool| {
            loc.iter()
                .map(g)
                .reduce(|a, b| if low { a.min(b) } else { a.max(b) })
                .unwrap_or(0.0)
        };
        [
            pick(|q| q.0, true) - grow,
            pick(|q| q.0, false) + grow,
            pick(|q| q.1, true) - grow,
            pick(|q| q.1, false) + grow,
        ]
    };
    let mut out: Vec<FloorItem> = c
        .cabinets
        .iter()
        .map(|cab| FloorItem {
            kind: FloorKind::Cabinet,
            rect: local_box(&box_corners(&cab.row), CAB_BASE[1]),
        })
        .collect();
    for col in &c.pylon.columns {
        let half = col.w * BASE_PLATE[0] / 2.0;
        out.push(FloorItem {
            kind: FloorKind::BasePlate,
            rect: local_box(&[(col.a.x, col.a.y)], half),
        });
    }
    out.push(FloorItem {
        kind: FloorKind::TrayFoot,
        rect: local_box(&box_corners(&c.pylon.tray), 0.0),
    });
    let free = free_ends(&c.fences);
    for fb in &c.fences {
        let (pf, stops) = posts(fb, &free);
        for s in stops {
            out.push(FloorItem {
                kind: FloorKind::FenceFoot,
                rect: local_box(&[pf.to_plan(s, 0.0)], FENCE_FOOT[0] / 2.0),
            });
        }
    }
    out
}

/// A plinth-local rectangle through the plinth, as a solid.
pub fn floor_solid(c: &CompoundParts, rect: Rect) -> Result<Solid> {
    let f = frame(&c.plinth);
    let [u0, u1, v0, v1] = rect;
    let (x, y) = f.to_plan((u0 + u1) / 2.0, (v0 + v1) / 2.0);
    let angles = RowAngles {
        yaw: f.yaw,
        pitch: 0.0,
        roll: 0.0,
    };
    let size = Vec3::new(u1 - u0, v1 - v0, c.plinth.s.z);
    let block = Block::new(Frame::from_row(Vec3::new(x, y, c.plinth.c.z), angles), size)
        .map_err(|e| ProductionError::Name(format!("compound {}: a floor item: {e}", c.index)))?;
    Ok(Solid::Block(block))
}

/// A box in the archive frame (metres, degrees), its size in its own axes.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct SiteBox {
    /// The centre.
    pub centre: [f64; 3],
    /// The size, own axes.
    pub size: [f64; 3],
    /// The turn.
    pub rot: f64,
}

/// What the riser fit reads of its compound, in the archive frame (metres), moved by the compound's shift: the plinth,
/// the fence's rectangle half sizes and section width (`_fence_frame`'s), the cabinets (kind by kind) and the columns'
/// feet with their section widths.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RiserSite {
    /// The compound.
    pub n: u32,
    /// The plinth's id.
    pub plinth_id: String,
    /// The plinth.
    pub plinth: SiteBox,
    /// The fence's half sizes in the plinth's frame.
    pub fence_half: (f64, f64),
    /// The fence's section width.
    pub fence_t: f64,
    /// The cabinets.
    pub cabinets: Vec<SiteBox>,
    /// The columns' starts and section widths.
    pub columns: Vec<([f64; 3], f64)>,
}

/// `_own_axes`: a box object's size in its own axes (the pad's and plinth's read swapped).
fn own_axes(obj: &Object, s: [f64; 3]) -> [f64; 3] {
    if crate::detail::SIZE_YX_ROLES.contains(&obj.role.as_str()) {
        [s[1], s[0], s[2]]
    } else {
        s
    }
}

/// A box object as a site box.
fn site_box(obj: &Object) -> Result<SiteBox> {
    let (centre, size, rot) = box_of(obj)?;
    Ok(SiteBox {
        centre,
        size: own_axes(obj, size),
        rot,
    })
}

/// The riser's site from the compound's moved members.
pub fn riser_site(objs: &CompoundObjects) -> Result<RiserSite> {
    let plinth = objs.one(role::PLINTH)?;
    let fence = fence_frame(plinth, objs.role(role::FENCE))?;
    let mut cabinets = Vec::new();
    for cab in role::CABINETS {
        for o in objs.role(cab) {
            cabinets.push(site_box(o)?);
        }
    }
    let columns = objs
        .role(role::COLUMN)
        .iter()
        .map(|o| beam_of(o).map(|(a, _, w, _)| (a, w)))
        .collect::<Result<_>>()?;
    Ok(RiserSite {
        n: objs.n,
        plinth_id: plinth.id.clone(),
        plinth: site_box(plinth)?,
        fence_half: fence.half,
        fence_t: fence.t,
        cabinets,
        columns,
    })
}

/// The floor node's layout: the row before its riser, the floor items (in the keep-outs' order) and the riser's site.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CompoundFloor {
    /// The row before its riser.
    pub parts: CompoundParts,
    /// The floor items.
    pub items: Vec<FloorItem>,
    /// The riser's site.
    pub site: RiserSite,
}

/// A compound floor node's output: its keep-outs and its layout.
pub type FloorOut = ElementOut<(), CompoundFloor>;

/// `production.compound_floor.<n>`.
pub fn compound_floor_id(n: u32) -> Result<NodeId> {
    ids::production(COMPOUND_FLOOR, &ids::number_key(n))
}

/// `compound_floor(n, ..)`: compound `n`'s floor from its moved members: its row before its riser, its floor items,
/// each reserved as `compound-floor` (contact), and its riser's site.
pub fn compound_floor(n: u32, frames: &Frames, objs: &CompoundObjects) -> Result<FloorOut> {
    let owner = compound_floor_id(n)?;
    let parts = compound_parts(frames, objs)?;
    let items = floor_items(&parts);
    let class = class(FLOOR_CLASS)?;
    let contact = Clearance::new(CONTACT, 0.0)?;
    let keep_outs = items
        .iter()
        .map(|item| {
            Ok(KeepOut::inflated(
                owner.clone(),
                class.clone(),
                &floor_solid(&parts, item.rect)?,
                contact.clone(),
            )?)
        })
        .collect::<Result<Vec<_>>>()?;
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(owner.as_str())?),
        keep_outs,
        facts: (),
        layout: CompoundFloor {
            parts,
            items,
            site: riser_site(objs)?,
        },
    })
}

/// The frames' constants as source ids ([`frames_inputs`]'s).
pub fn frame_sources() -> Result<Vec<SourceId>> {
    Ok(frames_inputs()?
        .into_iter()
        .filter_map(|i| match i {
            graph::InputId::Source(s) => Some(s),
            graph::InputId::Node(_) => None,
        })
        .collect())
}

/// A compound's floor build: the index, the frames, then its objects.
pub fn build_compound_floor(inputs: &BuildInputs, spec: &CompoundFloorSpec) -> BuildResult<(), CompoundFloor> {
    let index = inputs.node::<ElementOut<CompoundIndex>>(&compound_index_id()?)?.facts;
    let frames = frames_from(inputs)?;
    let read = objects_from(inputs, &spec.sources)?;
    let refs: Vec<&Object> = read.iter().collect();
    let objs = CompoundObjects::new(&frames, &index, &refs, spec.n)?;
    Ok(compound_floor(spec.n, &frames, &objs)?)
}

/// `production.compound_floor.<n>`: the compound index, the frames' constants, then its archive objects.
pub fn compound_floor_node(ctx: &NodeCtx, spec: &CompoundFloorSpec) -> Result<Node> {
    let inputs = Inputs::new(Layer::Interface)
        .node(&compound_index_id()?)?
        .sources(&frame_sources()?)
        .sources(&spec.sources);
    let key = spec.clone();
    element_node(ctx, COMPOUND_FLOOR, &ids::number_key(spec.n), inputs, move |i| {
        build_compound_floor(i, &key)
    })
}
