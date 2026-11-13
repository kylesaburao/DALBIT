//! `production.pa.<n>` (layer 1, package PR3): the central PA hangs (`_pa_hangs`, `seoul_production.py:588-603`), the
//! archive's PA hangers in plan azimuth order about the stage, `n` from 1 in that order. Each hangs its modules nearest
//! it in plan, top first (`Index` from 1, `Aim` the audience-facing azimuth as a plan yaw), from the carrier whose end
//! is nearest the hanger's start. The node writes the hang's steel and its ram ([`crate::rig::rams`],
//! [`crate::frame::pa`]) and reserves its carrier as `pa-carrier`, grown by [`STRIP_BREAK_CLEAR`].

use geom::pymath::{degrees, dist, py_mod};
use geom::{Vec2, Vec3};
use graph::{BuildInputs, Node, NodeId, SourceId};
use keepout::{Clearance, KeepOut};
use seoul_core::ElementId;
use seoul_core::archive::{Geometry, Object};
use seoul_core::facts::RigRing;
use seoul_core::facts::production::PaHang;
use seoul_core::facts::production::compounds::ArrayModule;
use seoul_core::frames::{FULL_TURN, Frames};
use seoul_core::rows::geometry::solid_of;
use seoul_core::sources::{frames_from, kit_number_from};

use crate::error::ProductionError;
use crate::frame::pa::pa_parts;
use crate::names::ids;
use crate::names::keepout::{PA_CARRIER, class, row as keep_out_row};
use crate::names::kinds::{Layer, PA};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::portal::{portal_beam, portal_box, r};
use crate::rig::rams::{TRAVEL_PATH, carrier_ring, layout};
use crate::rig::rings::ring_ids;
use crate::rig::{archive_objects, element_of, of_role, one, rings_from};

/// The PA carriers' archive role (`Role.PA_CARRIER`, `seoul_production.py:86`).
pub const ROLE_PA_CARRIER: &str = "central_pa_carrier";
/// The PA hangers' (`Role.PA_HANGER`, `:87`).
pub const ROLE_PA_HANGER: &str = "central_pa_hanger";
/// The PA modules' (`Role.PA_MODULE`, `:88`).
pub const ROLE_PA_MODULE: &str = "main_array_module";
/// The stage's, whose centre the azimuths are about (`Role.STAGE`, `:92`).
pub const ROLE_STAGE: &str = "stage_base";
/// A PA module's metadata key of its audience-facing azimuth, archive degrees (`_pa_hangs`).
pub const AUDIENCE_AZIMUTH: &str = "audience_facing_azimuth_deg";
/// The clear gap each side between a broken LED strip's end and the PA carrier through it (`STRIP_BREAK_CLEAR`,
/// `seoul_production_strips.py:59`): the `pa-carrier` keep-out's clearance.
pub const STRIP_BREAK_CLEAR: f64 = 0.2;

/// `_mid`: an archive object's centre, position, or its beam's midpoint, metres.
fn mid(o: &Object) -> Result<[f64; 3], ProductionError> {
    match &o.geometry {
        Geometry::Box { center, .. } => Ok(*center),
        Geometry::Point { position_m } => Ok(*position_m),
        Geometry::Beam { start, end, .. } => Ok([
            (start[0] + end[0]) / 2.0,
            (start[1] + end[1]) / 2.0,
            (start[2] + end[2]) / 2.0,
        ]),
        _ => Err(ProductionError::Name(format!("{} has no centre to read", o.id))),
    }
}

/// `_centre_xy`: the stage's plan centre, archive metres.
fn stage_centre(objects: &[Object]) -> Result<Vec2, ProductionError> {
    let stage = one(objects, ROLE_STAGE)?;
    match &stage.geometry {
        Geometry::Cylinder { center_xy, .. }
        | Geometry::Annulus { center_xy, .. }
        | Geometry::AnnularSector { center_xy, .. }
        | Geometry::ArcWall { center_xy, .. } => Ok(Vec2::new(center_xy[0], center_xy[1])),
        _ => Err(ProductionError::Name(format!("{} has no centre_xy", stage.id))),
    }
}

/// `ctx.yaw(_azimuth(ctx, _mid(o))) % 360`: an object's plan azimuth about the stage, degrees in [0, 360).
fn plan_azimuth(o: &Object, centre: Vec2) -> Result<f64, ProductionError> {
    let p = mid(o)?;
    let archive = py_mod(degrees((p[1] - centre.y).atan2(p[0] - centre.x)), FULL_TURN);
    Ok(py_mod(seoul_core::frames::yaw(archive), FULL_TURN))
}

/// The first of `items` with the least `key` (Python's `min`).
fn least<'a, T>(items: &[&'a T], key: impl Fn(&T) -> Result<f64, ProductionError>) -> Result<&'a T, ProductionError> {
    let mut best: Option<(&T, f64)> = None;
    for &item in items {
        let k = key(item)?;
        if best.is_none_or(|(_, b)| k < b) {
            best = Some((item, k));
        }
    }
    best.map(|(item, _)| item)
        .ok_or_else(|| ProductionError::Name("nothing to choose from".to_owned()))
}

/// A beam's start or end, metres.
fn beam_end(o: &Object, start: bool) -> Result<[f64; 3], ProductionError> {
    match &o.geometry {
        Geometry::Beam { start: s, end: e, .. } => Ok(if start { *s } else { *e }),
        _ => Err(ProductionError::Name(format!("{} isn't a beam", o.id))),
    }
}

/// `math.dist` of two archive points.
fn dist3(p: [f64; 3], q: [f64; 3]) -> f64 {
    let d = Vec3::new(p[0] - q[0], p[1] - q[1], p[2] - q[2]);
    d.length()
}

/// A hang's modules, top first, as rows (`_box`, `Index` from 1, `Aim`).
fn module_rows(frames: &Frames, modules: &mut [&Object]) -> Result<Vec<ArrayModule>, ProductionError> {
    let mut keyed = Vec::new();
    for m in modules.iter() {
        let Geometry::Box { center, .. } = &m.geometry else {
            return Err(ProductionError::Name(format!("{} isn't a box", m.id)));
        };
        keyed.push((-center[2], *m));
    }
    keyed.sort_by(|a, b| a.0.total_cmp(&b.0));
    (1..)
        .zip(keyed)
        .map(|(index, (_, m))| {
            let aim = m
                .meta(AUDIENCE_AZIMUTH)
                .and_then(|v| v.as_f64())
                .ok_or_else(|| ProductionError::Name(format!("{} has no {AUDIENCE_AZIMUTH}", m.id)))?;
            Ok(ArrayModule {
                row: portal_box(frames, m)?,
                index,
                aim: r(frames.yaw(aim)),
            })
        })
        .collect()
}

/// `_pa_hangs`: every central PA hang in plan azimuth order.
pub fn pa_hangs(frames: &Frames, objects: &[Object]) -> Result<Vec<PaHang>, ProductionError> {
    let centre = stage_centre(objects)?;
    let mut keyed = Vec::new();
    for h in of_role(objects, ROLE_PA_HANGER) {
        keyed.push((plan_azimuth(h, centre)?, h));
    }
    keyed.sort_by(|a, b| a.0.total_cmp(&b.0));
    let hangers: Vec<&Object> = keyed.into_iter().map(|(_, h)| h).collect();
    let mut modules: Vec<Vec<&Object>> = vec![Vec::new(); hangers.len()];
    for m in of_role(objects, ROLE_PA_MODULE) {
        let p = mid(m)?;
        let near = least(&hangers, |h| {
            let q = mid(h)?;
            Ok(dist(Vec2::new(q[0], q[1]), Vec2::new(p[0], p[1])))
        })?;
        let k = hangers.iter().position(|h| std::ptr::eq(*h, near)).unwrap_or_default();
        modules[k].push(m);
    }
    let carriers = of_role(objects, ROLE_PA_CARRIER);
    hangers
        .iter()
        .zip(modules.iter_mut())
        .map(|(h, mods)| {
            let start = beam_end(h, true)?;
            let carrier = least(&carriers, |c| Ok(dist3(beam_end(c, false)?, start)))?;
            Ok(PaHang {
                carrier: portal_beam(frames, carrier)?,
                hanger: portal_beam(frames, h)?,
                modules: module_rows(frames, mods)?,
            })
        })
        .collect()
}

/// The hang element: its steel and ram rows, its carrier reserved as `pa-carrier` grown by [`STRIP_BREAK_CLEAR`]
/// (owned by `owner`), and the hang as its fact. The ram's ring is the one whose band holds the carrier's inner end,
/// among `rings`; `travel` is the most the ring falls.
pub fn pa(
    owner: ElementId,
    hang: &PaHang,
    rings: &[RigRing],
    travel: f64,
) -> Result<ElementOut<PaHang>, ProductionError> {
    let ram = layout(&hang.carrier, carrier_ring(&hang.carrier, rings)?, travel)?;
    let (rows, carrier) = pa_parts(owner.clone(), hang, &ram)?;
    let part = usize::try_from(carrier)
        .ok()
        .and_then(|i| rows.parts.get(i.wrapping_sub(1)))
        .ok_or_else(|| ProductionError::Name(format!("carrier part {carrier} isn't written")))?;
    let name = keep_out_row(PA_CARRIER)
        .ok_or_else(|| ProductionError::Name(format!("no keep-out class {PA_CARRIER:?}")))?
        .clearance;
    let keep = KeepOut::inflated(
        owner.node_id().clone(),
        class(PA_CARRIER)?,
        &solid_of(part)?,
        Clearance::new(name, STRIP_BREAK_CLEAR)?,
    )?;
    Ok(ElementOut {
        rows,
        keep_outs: vec![keep],
        facts: hang.clone(),
        layout: (),
    })
}

/// `production.pa.<n>`.
pub fn pa_id(n: u32) -> Result<NodeId, ProductionError> {
    ids::production(PA, &ids::number_key(n))
}

/// The ids of every PA hang node, in order.
pub fn pa_ids(hangs: &[u32]) -> Result<Vec<NodeId>, ProductionError> {
    hangs.iter().map(|&n| pa_id(n)).collect()
}

/// Hang `n`'s build: the rings, the frames, the archive's PA objects and the stage, and Kit's travel from `sources`.
pub fn build_pa(inputs: &BuildInputs, n: u32, rings: &[String], sources: &[SourceId]) -> BuildResult<PaHang> {
    let rows: Vec<RigRing> = rings_from(inputs, Layer::Interface, rings)?;
    let frames = frames_from(inputs)?;
    let travel = kit_number_from(inputs, &TRAVEL_PATH)?;
    let hangs = pa_hangs(&frames, &archive_objects(inputs, sources)?)?;
    let hang = usize::try_from(n)
        .ok()
        .and_then(|k| hangs.get(k.wrapping_sub(1)))
        .ok_or_else(|| ProductionError::Name(format!("no PA hang {n} of {}", hangs.len())))?;
    Ok(pa(element_of(&pa_id(n)?)?, hang, &rows, travel)?)
}

/// `production.pa.<n>`: every ring (the ram's ring bracket), then the source items it reads (the frames' datum items,
/// the archive's PA hangers, carriers and modules and the stage, Kit's `Ripple.Travel`).
pub fn pa_node(ctx: &NodeCtx, n: u32, rings: &[String], sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).nodes(&ring_ids(rings)?)?.sources(sources);
    let (rings, reads) = (rings.to_vec(), sources.to_vec());
    element_node(ctx, PA, &ids::number_key(n), inputs, move |i| {
        build_pa(i, n, &rings, &reads)
    })
}
