//! A compound's `Compounds` row (`_compounds`, `seoul_production.py:560-577`) from its moved members: the plinth's
//! centre, yaw and azimuth, the pad, the plinth, the fences, the gate (`_gate`, `:483`), the cabinets kind by kind and
//! the pylon (`_pylon`, `:541`), every value as the table rounds it ([`r`], [`v`]). [`CompoundParts`] is the row before
//! its riser; [`CompoundParts::with_riser`] completes it.

use geom::Vec2;
use geom::Vec3;
use geom::pymath::degrees;
use geom::pymath::dist_312;
use seoul_core::archive::Object;
use seoul_core::facts::peers::{RigBar, RigBox};
use seoul_core::facts::production::{
    ArrayModule, Cabinet, CabinetKind, CompoundRow, Gate, Ladder, Pylon, PylonArray, RiserBox,
};
use seoul_core::frames::Frames;
use serde::{Deserialize, Serialize};

use crate::compound_index::{CompoundObjects, beam_of, box_of, meta_f64, meta_u32};
use crate::compounds::detail::{GATE_CLEARANCE, POST_TOL, QUARTER, meta, role};
use crate::compounds::plan::{Turn, unit};
use crate::error::{ProductionError, Result};
use crate::names::rows::{numbered, source};
use crate::portal::{portal_beam, portal_box, r, v};

/// `_local(origin, deg, p)`: p's (along, across) in a frame at `origin` turned `deg`.
#[must_use]
pub fn local(origin: [f64; 3], deg: f64, p: [f64; 3]) -> (f64, f64) {
    Turn::new(origin[0], origin[1], deg).to_local((p[0], p[1]))
}

/// `_world(origin, deg, along, across, z)`.
#[must_use]
pub fn world(origin: [f64; 3], deg: f64, along: f64, across: f64, z: f64) -> [f64; 3] {
    let (x, y) = Turn::new(origin[0], origin[1], deg).to_plan(along, across);
    [x, y, z]
}

/// `_pt`: an archive point (metres) as a plan point (studs), rounded.
#[must_use]
pub fn pt(frames: &Frames, p: [f64; 3]) -> Vec3 {
    let q = frames.xy(p[0], p[1]);
    v(Vec3::new(q.x, q.y, frames.z(p[2])))
}

/// The fence line in the plinth's frame (metres): its free ends (the gap's posts, sorted), its rectangle's half sizes and
/// the first panel's section width.
#[derive(Clone, Debug, PartialEq)]
pub struct FenceFrame {
    /// The free ends.
    pub free: Vec<(f64, f64)>,
    /// The half sizes along the plinth's x and y.
    pub half: (f64, f64),
    /// The section width.
    pub t: f64,
}

/// `_fence_frame`.
pub fn fence_frame(plinth: &Object, fences: &[Object]) -> Result<FenceFrame> {
    let (centre, _, rot) = box_of(plinth)?;
    let mut ends = Vec::with_capacity(2 * fences.len());
    for f in fences {
        let (a, b, _, _) = beam_of(f)?;
        ends.push(local(centre, rot, a));
        ends.push(local(centre, rot, b));
    }
    let near = |e: (f64, f64), o: (f64, f64)| dist_312(Vec2::new(e.0, e.1), Vec2::new(o.0, o.1)) < POST_TOL;
    let mut free: Vec<(f64, f64)> = ends
        .iter()
        .copied()
        .filter(|&e| ends.iter().filter(|&&o| near(e, o)).count() == 1)
        .collect();
    free.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1)));
    let half = ends
        .iter()
        .fold((0.0f64, 0.0f64), |(x, y), e| (x.max(e.0.abs()), y.max(e.1.abs())));
    let first = fences
        .first()
        .ok_or_else(|| ProductionError::Name(format!("{}: no fence panel", plinth.id)))?;
    Ok(FenceFrame {
        free,
        half,
        t: beam_of(first)?.2,
    })
}

/// `_gate`: the gate in the fence's gap, from the plinth's top to the fence's top.
pub fn gate(frames: &Frames, n: u32, plinth: &Object, fences: &[Object]) -> Result<Gate> {
    let (centre, size, rot) = box_of(plinth)?;
    let free = fence_frame(plinth, fences)?.free;
    let [hinge_end, latch_end] = free.as_slice() else {
        return Err(ProductionError::Name(format!(
            "seoul_production: {}'s fence has {} free ends, expected a gap's two",
            plinth.id,
            free.len()
        )));
    };
    let top = centre[2] + size[2] / 2.0;
    let hinge = pt(frames, world(centre, rot, hinge_end.0, hinge_end.1, top));
    let latch = pt(frames, world(centre, rot, latch_end.0, latch_end.1, top));
    let mut fence_top = f64::NEG_INFINITY;
    for f in fences {
        let (a, _, _, h) = beam_of(f)?;
        fence_top = fence_top.max(a[2] + h / 2.0);
    }
    let closed = degrees((latch.y - hinge.y).atan2(latch.x - hinge.x));
    let plan_centre = pt(frames, centre);
    let mid = ((hinge.x + latch.x) / 2.0, (hinge.y + latch.y) / 2.0);
    let out = (mid.0 - plan_centre.x, mid.1 - plan_centre.y);
    let (ox, oy) = unit(closed + QUARTER);
    let swing = if ox * out.0 + oy * out.1 > 0.0 {
        QUARTER
    } else {
        -QUARTER
    };
    let gap = dist_312(Vec2::new(hinge.x, hinge.y), Vec2::new(latch.x, latch.y));
    Ok(Gate {
        id: numbered(source::GATE, n),
        hinge,
        gap: r(gap),
        width: r(gap - 2.0 * GATE_CLEARANCE),
        height: r(frames.studs(fence_top - top)),
        closed_yaw: r(closed),
        open_yaw: r(closed + swing),
    })
}

/// A compound's `Compounds` row before its riser.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CompoundParts {
    /// Its compound.
    pub index: u32,
    /// The plinth's archive id.
    pub id: String,
    /// The plinth's centre.
    pub centre: Vec3,
    /// The plinth's plan yaw.
    pub yaw: f64,
    /// The plinth's archive azimuth.
    pub azimuth: f64,
    /// The pad.
    pub pad: RigBox,
    /// The plinth.
    pub plinth: RigBox,
    /// The fence panels, by id.
    pub fences: Vec<RigBar>,
    /// The gate.
    pub gate: Gate,
    /// The cabinets, kind by kind.
    pub cabinets: Vec<Cabinet>,
    /// The pylon.
    pub pylon: Pylon,
}

impl CompoundParts {
    /// The whole row, with its riser.
    #[must_use]
    pub fn with_riser(self, riser: RiserBox) -> CompoundRow {
        CompoundRow {
            index: self.index,
            id: self.id,
            centre: self.centre,
            yaw: self.yaw,
            azimuth: self.azimuth,
            pad: self.pad,
            plinth: self.plinth,
            fences: self.fences,
            gate: self.gate,
            cabinets: self.cabinets,
            riser,
            pylon: self.pylon,
        }
    }
}

/// `_box` over each object.
fn boxes(frames: &Frames, objs: &[Object]) -> Result<Vec<RigBox>> {
    objs.iter().map(|o| portal_box(frames, o)).collect()
}

/// `_beam` over each object.
fn beams(frames: &Frames, objs: &[Object]) -> Result<Vec<RigBar>> {
    objs.iter().map(|o| portal_beam(frames, o)).collect()
}

/// A cabinet role's kind.
fn kind_of(role_name: &str) -> Result<CabinetKind> {
    match role_name {
        role::DISTRIBUTION => Ok(CabinetKind::Distribution),
        role::NETWORK => Ok(CabinetKind::Network),
        role::HAZE => Ok(CabinetKind::Haze),
        other => Err(ProductionError::Name(format!("{other} isn't a cabinet role"))),
    }
}

/// The line array's modules by `array_index`, each with its index and aim (`_pylon`'s `modules`).
fn modules(frames: &Frames, objs: &CompoundObjects) -> Result<Vec<ArrayModule>> {
    let mut list: Vec<(u32, &Object)> = objs
        .role(role::LINE_ARRAY)
        .iter()
        .map(|o| Ok((meta_u32(o, meta::ARRAY_INDEX)?, o)))
        .collect::<Result<_>>()?;
    list.sort_by_key(|&(i, _)| i);
    list.into_iter()
        .map(|(index, o)| {
            Ok(ArrayModule {
                row: portal_box(frames, o)?,
                index,
                aim: r(frames.yaw(meta_f64(o, meta::OUTWARD_AZIMUTH)?)),
            })
        })
        .collect()
}

/// `_pylon`.
fn pylon(frames: &Frames, objs: &CompoundObjects) -> Result<Pylon> {
    Ok(Pylon {
        columns: beams(frames, objs.role(role::COLUMN))?,
        horizontals: beams(frames, objs.role(role::HORIZONTAL))?,
        diagonals: beams(frames, objs.role(role::DIAGONAL))?,
        cap: portal_box(frames, objs.one(role::CAP)?)?,
        ladder: Ladder {
            stiles: beams(frames, objs.role(role::STILE))?,
            rungs: beams(frames, objs.role(role::RUNG))?,
        },
        platforms: boxes(frames, objs.role(role::PLATFORM))?,
        guards: beams(frames, objs.role(role::GUARD))?,
        tray: portal_box(frames, objs.one(role::TRAY)?)?,
        array: PylonArray {
            hanger: portal_beam(frames, objs.one(role::ARRAY_HANGER)?)?,
            suspension: portal_beam(frames, objs.one(role::ARRAY_SUSPENSION)?)?,
            modules: modules(frames, objs)?,
        },
    })
}

/// A compound's row before its riser (`_compounds`' loop body).
pub fn compound_parts(frames: &Frames, objs: &CompoundObjects) -> Result<CompoundParts> {
    let plinth = objs.one(role::PLINTH)?;
    let (centre, _, rot) = box_of(plinth)?;
    let mut cabinets = Vec::new();
    for cab in role::CABINETS {
        for o in objs.role(cab) {
            cabinets.push(Cabinet {
                row: portal_box(frames, o)?,
                kind: kind_of(cab)?,
            });
        }
    }
    let fences = objs.role(role::FENCE);
    Ok(CompoundParts {
        index: objs.n,
        id: plinth.id.clone(),
        centre: pt(frames, centre),
        yaw: r(frames.yaw(rot)),
        azimuth: meta_f64(plinth, meta::AZIMUTH)?,
        pad: portal_box(frames, objs.one(role::PAD)?)?,
        plinth: portal_box(frames, plinth)?,
        fences: beams(frames, fences)?,
        gate: gate(frames, objs.n, plinth, fences)?,
        cabinets,
        pylon: pylon(frames, objs)?,
    })
}
