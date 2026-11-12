//! `roof.envelopes.main` (the envelopes layer, package P11): the Roof's clearance volumes Towers' checks read
//! (`seoul_roof.roof_envelopes`, `seoul_roof_envelopes.envelopes`), none reaching into a shoe, by decision A10's rule
//! (design section 6): the members' boxes, in `rig_envelopes`' shape, are their runs cut along their length against
//! the `shoe` keep-outs ([`members`]), and the shell's tiles are the convex pieces of the shell's domain less the `slot`
//! and `shoe` footprints, each a prism ([`tiles`]), covering the domain exactly; no halving and no quartering.
//!
//! In order, each role numbered from 1 (`house.roof.<role>.<n:03d>`):
//! - `spine`: each spine along its curve from its spring, within `ENVELOPE_SEG` of the spring in runs that rise at
//!   most `RUN_RISE` (sampled every `RUN_STEP`), beyond it in runs of at most `ENVELOPE_SEG`;
//! - `mouth_edge`: each mouth's edge beam with its light line, inside the mouth's edge line; then the return's beam
//!   and its light line as its own band;
//! - `tower_edge`: each tower edge's member, a run per chain segment;
//! - `shell`: the shell's tiles ([`ShellTile`]s, numbered after their own role).
//!
//! The `shoe` keep-outs are made here from `towers.shoes.all`'s pairs ([`shoe_keep_outs`]: each shoe's box, owned by
//! that node, grown by Kit.Detail's `JOINT_TOL` as the keep-out table names it), as seoul-towers can't read the Roof's
//! class table.

pub mod members;
pub mod tiles;

use geom::{Solid, Vec2, Vec3};
use graph::{BuildInputs, Node, SourceId};
use keepout::{Clearance, KeepOut};
use poly::convex::convex_hull;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::JOINT_TOL_PATH;
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{EnvelopeRole, RoofEnvelope, RoofEnvelopes, ShellTile, ShoePair, SpineCurve};
use seoul_core::sources::kit_path;
use seoul_core::{ElementId, ElementRows};
use seoul_roofshell::ShellEval;

use crate::element::ElementOut;
use crate::error::RoofError;
use crate::names::ids::{self, MAIN};
use crate::names::keepout::{self as classes, SHOE};
use crate::names::kinds::{ENVELOPES, Layer, SLOT, SPINE_CURVE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::{shell_id, tower_kind_id};
use members::{Station, UprightBox, clear_boxes, densify_plan, inset, on_shell, runs, spine_stations};

/// An envelope Id's prefix (`ENV_ID = "house.roof.%s.%03d"`, `studio/context/seoul_roof_envelopes.py:47`).
pub const ENV_PREFIX: &str = "house.roof";
/// The spines' role (`ENV_SPINE`, `studio/context/seoul_roof_envelopes.py:46`, and the three after it).
pub const ENV_SPINE: &str = "spine";
/// The mouths' and the return's role.
pub const ENV_MOUTH: &str = "mouth_edge";
/// The tower edges' role.
pub const ENV_TOWER_EDGE: &str = "tower_edge";
/// The shell tiles' role.
pub const ENV_SHELL: &str = "shell";
/// The shoe keep-outs' clearance name (the keep-out table's for `shoe`).
pub const JOINT_TOL_NAME: &str = "JOINT_TOL";

/// A role's name in an Id; `None` for a shoe (Towers' own Ids).
#[must_use]
pub fn role_name(role: EnvelopeRole) -> Option<&'static str> {
    match role {
        EnvelopeRole::Spine => Some(ENV_SPINE),
        EnvelopeRole::MouthEdge => Some(ENV_MOUTH),
        EnvelopeRole::TowerEdge => Some(ENV_TOWER_EDGE),
        EnvelopeRole::Shell => Some(ENV_SHELL),
        EnvelopeRole::Shoe => None,
    }
}

/// The envelopes made so far, numbered per role.
struct Envelopes {
    out: Vec<RoofEnvelope>,
}

impl Envelopes {
    fn push(&mut self, role: EnvelopeRole, b: UprightBox) {
        let n = 1 + self.out.iter().filter(|e| e.role == role).count();
        let name = role_name(role).unwrap_or_default();
        self.out.push(RoofEnvelope {
            id: format!("{ENV_PREFIX}.{name}.{n:03}"),
            role,
            c: b.c,
            s: b.s,
            yaw: b.yaw,
        });
    }

    /// `_member_boxes`: each run's kept pieces.
    fn member(
        &mut self,
        role: EnvelopeRole,
        stations: &[Station],
        w: f64,
        near: f64,
        shoes: &[Solid],
    ) -> Result<(), RoofError> {
        for run in runs(stations, near) {
            for b in clear_boxes(&run, w, shoes)? {
                self.push(role, b);
            }
        }
        Ok(())
    }
}

/// The shoes' keep-outs: each shoe's box, owned by `towers.shoes.all`, grown by `joint_tol` (module doc).
pub fn shoe_keep_outs(pairs: &[ShoePair], joint_tol: f64) -> Result<Vec<KeepOut>, RoofError> {
    let owner = ids::shoes()?;
    let class = classes::class(SHOE)?;
    let clearance = Clearance::new(JOINT_TOL_NAME, joint_tol)?;
    pairs
        .iter()
        .map(|p| {
            let e = &p.envelope;
            let raw = Solid::Block(
                UprightBox {
                    c: e.c,
                    s: e.s,
                    yaw: e.yaw,
                }
                .block()?,
            );
            Ok(KeepOut::inflated(
                owner.clone(),
                class.clone(),
                &raw,
                clearance.clone(),
            )?)
        })
        .collect()
}

/// A keep-out's plan footprint: the hull of its solid's bounding polyhedron's corners.
pub fn footprint(k: &KeepOut) -> Result<Vec<Vec2>, RoofError> {
    let poly = k.solid().bounding_polyhedron()?;
    let pts: Vec<Vec2> = poly.vertices().iter().map(|v| Vec2::new(v.x, v.y)).collect();
    Ok(convex_hull(&pts)?)
}

/// `envelopes(shell, spines, keep, seats)` under decision A10 (module doc): the spine curves in seat order, the
/// towers' `slot` keep-outs and the `shoe` keep-outs.
pub fn envelopes(
    shell: &ShellData,
    curves: &[SpineCurve],
    slot: &[KeepOut],
    shoes: &[KeepOut],
) -> Result<RoofEnvelopes, RoofError> {
    let solids: Vec<Solid> = shoes.iter().map(|k| k.solid().clone()).collect();
    let mut e = Envelopes { out: Vec::new() };
    let zone = RoofDims::ENVELOPE_SEG;
    for c in curves {
        let points: Vec<Vec3> = std::iter::once(c.spring).chain(c.points.iter().copied()).collect();
        let stations = spine_stations(shell, &points, c.section.h, zone)?;
        e.member(EnvelopeRole::Spine, &stations, c.section.w, zone, &solids)?;
    }
    let n = shell.edges.len();
    let half_seg = RoofDims::ENVELOPE_SEG / 2.0;
    for k in 0..n {
        let mouth: Vec<Vec2> = shell
            .mouth(k, RoofDims::EDGE_SAMPLES as usize)?
            .iter()
            .map(|p| Vec2::new(p.x, p.y))
            .collect();
        let line = inset(shell, &densify_plan(&mouth, half_seg), RoofDims::EDGE_W / 2.0)?;
        let depth = RoofDims::EDGE_H + RoofDims::EDGE_LIGHT_T;
        e.member(
            EnvelopeRole::MouthEdge,
            &on_shell(shell, &line, depth)?,
            RoofDims::EDGE_W,
            0.0,
            &solids,
        )?;
    }
    for k in 0..n {
        let Some(ends) = shell.return_edge(k) else {
            continue;
        };
        let line = inset(shell, &densify_plan(&ends, half_seg), RoofDims::EDGE_W / 2.0)?;
        let beam = on_shell(shell, &line, RoofDims::EDGE_H)?;
        let band: Vec<Station> = beam
            .iter()
            .map(|s| Station {
                z0: s.z0 - RoofDims::EDGE_LIGHT_T,
                z1: s.z0,
                ..*s
            })
            .collect();
        e.member(EnvelopeRole::MouthEdge, &beam, RoofDims::EDGE_W, 0.0, &solids)?;
        e.member(EnvelopeRole::MouthEdge, &band, RoofDims::EDGE_LIGHT_W, 0.0, &solids)?;
    }
    for i in 0..n {
        let chain = shell.tower_edge(i)?;
        for w in chain.windows(2) {
            let line = densify_plan(&inset(shell, w, RoofDims::TOWER_EDGE_W / 2.0)?, half_seg);
            let stations = on_shell(shell, &line, RoofDims::TOWER_EDGE_H)?;
            e.member(EnvelopeRole::TowerEdge, &stations, RoofDims::TOWER_EDGE_W, 0.0, &solids)?;
        }
    }
    let mut keep = Vec::with_capacity(slot.len() + shoes.len());
    for k in slot.iter().chain(shoes) {
        keep.push(footprint(k)?);
    }
    let name = role_name(EnvelopeRole::Shell).unwrap_or_default();
    let shell = tiles::shell_tiles(shell, &keep)?
        .into_iter()
        .enumerate()
        .map(|(i, prism)| ShellTile {
            id: format!("{ENV_PREFIX}.{name}.{:03}", i + 1),
            prism,
        })
        .collect();
    Ok(RoofEnvelopes { members: e.out, shell })
}

/// The build: the shell, the spine curves and the slots in seat order, the shoes and Kit's `JOINT_TOL`.
fn build(inputs: &BuildInputs, towers: &[TowerKey]) -> BuildResult<RoofEnvelopes> {
    let shell: ElementOut<ShellData> = inputs.node(&shell_id()?)?;
    let mut curves = Vec::with_capacity(towers.len());
    let mut slot = Vec::new();
    for &t in towers {
        let c: ElementOut<SpineCurve> = inputs.node(&tower_kind_id(SPINE_CURVE, t)?)?;
        curves.push(c.facts);
        let s: ElementOut<()> = inputs.node(&tower_kind_id(SLOT, t)?)?;
        slot.extend(s.keep_outs);
    }
    let shoes_id = SourceId::new(ids::shoes()?.as_str()).map_err(|e| RoofError::Name(e.to_string()))?;
    let pairs: Vec<ShoePair> = inputs.source(&shoes_id)?;
    let joint_tol: f64 = inputs.source(&kit_path(&JOINT_TOL_PATH).map_err(RoofError::from)?)?;
    let shoes = shoe_keep_outs(&pairs, joint_tol)?;
    let element = ElementId::new(ids::roof(ENVELOPES, MAIN)?.as_str()).map_err(RoofError::from)?;
    Ok(ElementOut {
        rows: ElementRows::new(element),
        keep_outs: Vec::new(),
        facts: envelopes(&shell.facts, &curves, &slot, &shoes)?,
        layout: (),
    })
}

/// `roof.envelopes.main`: the shell, the spine curves and the slots in seat order, the shoes, then Kit's `JOINT_TOL`.
pub fn node(ctx: &NodeCtx, towers: &[TowerKey]) -> Result<Node, RoofError> {
    let per = |kind| {
        towers
            .iter()
            .map(|&t| tower_kind_id(kind, t))
            .collect::<Result<Vec<_>, _>>()
    };
    let inputs = Inputs::new(Layer::Envelopes)
        .node(&shell_id()?)?
        .nodes(&per(SPINE_CURVE)?)?
        .nodes(&per(SLOT)?)?
        .node(&ids::shoes()?)?
        .sources(&[kit_path(&JOINT_TOL_PATH)?]);
    let towers = towers.to_vec();
    element_node(ctx, ENVELOPES, MAIN, inputs, move |i| build(i, &towers))
}
