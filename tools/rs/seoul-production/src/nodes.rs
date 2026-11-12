//! The rig envelopes as graph nodes: one per portal member (`seoul.production.rig_envelope.<archive id>`: 6 footings, 6
//! columns with shaft and foot, beam 002) and their list (`seoul.production.rig_envelopes.all`), in the Python's order:
//! footings by id, columns by id (shaft then foot), the kept collecting beams by id. The portal is lowered
//! (`seoul_production_rigtable._portal`): a member node reads the frames' constants, the Roof's trusses
//! (`roof.trusses.main`, for [`portal_top`]), the [`RETURN_COLUMN`]'s object (its bearing picks the return's truss), its
//! own object and, a column's, the beams standing on it (`column_top`'s), chosen when the graph is made by the same
//! test the build applies. Its output ([`MemberOut`]) is the member's envelopes (facts), each reserved as
//! `stadium-rig-clearance` grown by FIXTURE_CLEAR, and its lowered row (layout), which its portal node writes; its
//! build asserts `production.portal-under-rig-top`. The list node's output is the envelopes alone.

use cache::{Fingerprint, FingerprintBuilder};
use datum::Datum;
use graph::{BuildError, BuildInputs, InputId, Node, NodeId, Output, encode};
use keepout::{Clearance, KeepOut};
use seoul_core::ElementId;
use seoul_core::archive::{Archive, Object};
use seoul_core::consts::RoofDims;
use seoul_core::consts::stadium::DRUM_TOP;
use seoul_core::element::ElementRows;
use seoul_core::facts::Truss;
use seoul_core::facts::production::PortalTop;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::frames::Frames;
use seoul_core::keepouts::{self, RIG_CLEARANCE};
use seoul_core::sources::{self, SourceItem};

use crate::detail::{DROPPED_BEAMS, ROLE_COLLECTOR, ROLE_FOOTING, ROLE_MEGACOLUMN};
use crate::envelope::{check_under_rig_top, envelope_solid, row_envelopes};
use crate::error::{ProductionError, Result};
use crate::names::ids::{self, link, roof};
use crate::names::keepout::class;
use crate::names::kinds::Layer;
use crate::node::ElementOut;
use crate::portal::{
    PortalRow, RETURN_COLUMN, capped_top, column_row, lowered_beam, portal_beam, portal_box, portal_top, stands_on,
};

/// The section segment of the nodes' ids.
pub const SECTION: &str = "production";
/// A member node's kind.
pub const ENVELOPE_KIND: &str = "rig_envelope";
/// The list node's kind.
pub const ALL_KIND: &str = "rig_envelopes";
/// The list node's key.
pub const ALL_KEY: &str = "all";
/// The domain of the nodes' parameter fingerprints.
const PARAMS_DOMAIN: &str = "seoul.production.rig_envelope";

/// A member node's output: no rows, its envelopes' keep-outs, its envelopes (facts) and its lowered row (layout).
pub type MemberOut = ElementOut<Vec<RigEnvelope>, PortalRow>;

/// What a member is.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum MemberKind {
    /// A portal footing.
    Footing,
    /// A portal column, with the ids of the kept beams standing on it.
    Column {
        /// The beams.
        beams: Vec<String>,
    },
    /// A kept collecting beam.
    Beam,
}

impl MemberKind {
    /// The kind's name in the parameters.
    fn name(&self) -> &'static str {
        match self {
            Self::Footing => ROLE_FOOTING,
            Self::Column { .. } => ROLE_MEGACOLUMN,
            Self::Beam => ROLE_COLLECTOR,
        }
    }
}

/// One portal member with an envelope.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Member {
    /// Its archive id.
    pub id: String,
    /// What it is.
    pub kind: MemberKind,
}

/// The portal's members in the Python's order (footings, columns, kept beams, each by id).
pub fn members(archive: &Archive, frames: &Frames) -> Result<Vec<Member>> {
    let kept: Vec<&Object> = archive
        .role(ROLE_COLLECTOR)
        .into_iter()
        .filter(|o| !DROPPED_BEAMS.contains(&o.id.as_str()))
        .collect();
    let beams = kept
        .iter()
        .map(|o| portal_beam(frames, o))
        .collect::<std::result::Result<Vec<_>, _>>()?;
    let mut out: Vec<Member> = archive
        .role(ROLE_FOOTING)
        .into_iter()
        .map(|o| Member {
            id: o.id.clone(),
            kind: MemberKind::Footing,
        })
        .collect();
    for o in archive.role(ROLE_MEGACOLUMN) {
        let column = portal_box(frames, o)?;
        let on = beams.iter().filter(|b| stands_on(&column, b)).map(|b| b.id.clone());
        out.push(Member {
            id: o.id.clone(),
            kind: MemberKind::Column { beams: on.collect() },
        });
    }
    out.extend(kept.iter().map(|o| Member {
        id: o.id.clone(),
        kind: MemberKind::Beam,
    }));
    Ok(out)
}

/// The portal's tops (`portal_top(ctx)`) over the drum's top, the return's truss the one nearest the plan bearing of
/// the [`RETURN_COLUMN`] (`ret`, its archive object) about the root.
pub fn portal_top_of(frames: &Frames, trusses: &[Truss], ret: &Object) -> Result<PortalTop> {
    let c = portal_box(frames, ret)?.c;
    let bearing = (c.y - frames.root.y).atan2(c.x - frames.root.x);
    portal_top(trusses, frames.z(DRUM_TOP), bearing)
}

/// One member's lowered row from its object and, for a column, its beams' (`_portal`).
pub fn member_row(
    frames: &Frames,
    obj: &Object,
    kind: &MemberKind,
    beams: &[Object],
    top: &PortalTop,
) -> Result<PortalRow> {
    Ok(match kind {
        MemberKind::Footing => PortalRow::Footing(portal_box(frames, obj)?),
        MemberKind::Column { .. } => {
            let rows = beams
                .iter()
                .map(|b| portal_beam(frames, b))
                .collect::<std::result::Result<Vec<_>, _>>()?;
            PortalRow::Column(column_row(&portal_box(frames, obj)?, &rows, top))
        }
        MemberKind::Beam => PortalRow::Beam(lowered_beam(&portal_beam(frames, obj)?, capped_top(top))),
    })
}

/// Every member's lowered row in order, without the graph (`_portal`'s Footings, Columns and Beams).
pub fn lowered_portal(archive: &Archive, frames: &Frames, top: &PortalTop) -> Result<Vec<PortalRow>> {
    let mut out = Vec::new();
    for m in members(archive, frames)? {
        let beams = column_beams(&m)
            .iter()
            .map(|id| archive.object(id).cloned())
            .collect::<std::result::Result<Vec<_>, _>>()?;
        out.push(member_row(frames, archive.object(&m.id)?, &m.kind, &beams, top)?);
    }
    Ok(out)
}

/// Every envelope in order, without the graph (`seoul_production.rig_envelopes`), checked against
/// `production.portal-under-rig-top` as the member nodes check them.
pub fn rig_envelopes(archive: &Archive, frames: &Frames, trusses: &[Truss]) -> Result<Vec<RigEnvelope>> {
    let top = portal_top_of(frames, trusses, archive.object(RETURN_COLUMN)?)?;
    let envs: Vec<RigEnvelope> = lowered_portal(archive, frames, &top)?
        .iter()
        .flat_map(row_envelopes)
        .collect();
    check_under_rig_top(&envs, &top)?;
    Ok(envs)
}

/// A column's beams' ids; none for another member.
fn column_beams(m: &Member) -> &[String] {
    match &m.kind {
        MemberKind::Column { beams } => beams,
        _ => &[],
    }
}

/// The archive objects a member node reads, each once: the [`RETURN_COLUMN`], the member, a column's beams.
fn read_ids(m: &Member) -> Vec<&str> {
    let mut out = vec![RETURN_COLUMN];
    for id in std::iter::once(m.id.as_str()).chain(column_beams(m).iter().map(String::as_str)) {
        if !out.contains(&id) {
            out.push(id);
        }
    }
    out
}

/// The node id of a member's envelopes.
pub fn envelope_id(member_id: &str) -> Result<NodeId> {
    Ok(ElementId::of(SECTION, ENVELOPE_KIND, member_id)?.node_id().clone())
}

/// The list node's id.
pub fn all_id() -> Result<NodeId> {
    Ok(ElementId::of(SECTION, ALL_KIND, ALL_KEY)?.node_id().clone())
}

/// A build error from another error.
fn failed(e: impl std::fmt::Display) -> BuildError {
    BuildError::failed(e.to_string())
}

/// A member's output: its envelopes, checked against `production.portal-under-rig-top`, each reserved as
/// `stadium-rig-clearance` (owned by `owner`, grown by FIXTURE_CLEAR), and its row.
pub fn member_out(owner: &NodeId, row: PortalRow, top: &PortalTop) -> Result<MemberOut> {
    let envelopes = row_envelopes(&row);
    check_under_rig_top(&envelopes, top)?;
    let class = class(RIG_CLEARANCE)?;
    let name = keepouts::row(RIG_CLEARANCE)
        .ok_or_else(|| ProductionError::Name(format!("no keep-out class {RIG_CLEARANCE:?}")))?
        .clearance;
    let clearance = Clearance::new(name, RoofDims::FIXTURE_CLEAR)?;
    let keep_outs = envelopes
        .iter()
        .map(|e| {
            Ok(KeepOut::inflated(
                owner.clone(),
                class.clone(),
                &envelope_solid(e)?,
                clearance.clone(),
            )?)
        })
        .collect::<Result<Vec<_>>>()?;
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(owner.as_str())?),
        keep_outs,
        facts: envelopes,
        layout: row,
    })
}

/// A member's node: inputs the frames' constants, the Roof's trusses and the objects of [`read_ids`], in that order.
pub fn envelope_node(member: &Member, code: Fingerprint) -> Result<Node> {
    let trusses = link(Layer::Interface, &ids::roof_main(roof::TRUSSES)?)?;
    let mut inputs = sources::frames_inputs()?;
    inputs.push(trusses.clone());
    for id in read_ids(member) {
        inputs.push(InputId::Source(sources::archive_object(id)?));
    }
    let params = FingerprintBuilder::new(PARAMS_DOMAIN)
        .str(&member.id)
        .str(member.kind.name())
        .finish();
    let m = member.clone();
    let owner = envelope_id(&member.id)?;
    let build = move |inp: &BuildInputs| -> std::result::Result<Output, BuildError> {
        let frames = sources::frames_from(inp)?;
        let ts = inp.get::<ElementOut<Vec<Truss>>>(&trusses)?.facts;
        let ret = sources::object_from(inp, RETURN_COLUMN)?;
        let obj = sources::object_from(inp, &m.id)?;
        let beams = column_beams(&m)
            .iter()
            .map(|id| sources::object_from(inp, id))
            .collect::<std::result::Result<Vec<_>, _>>()?;
        let top = portal_top_of(&frames, &ts, &ret).map_err(failed)?;
        let row = member_row(&frames, &obj, &m.kind, &beams, &top).map_err(failed)?;
        Ok(encode(&member_out(&owner, row, &top).map_err(failed)?)?)
    };
    Ok(Node::new(
        envelope_id(&member.id)?,
        ENVELOPE_KIND,
        code,
        params,
        inputs,
        build,
    ))
}

/// The list node: every member node's envelopes, concatenated in `members`' order.
pub fn all_node(members: &[Member], code: Fingerprint) -> Result<Node> {
    let ids = members.iter().map(|m| envelope_id(&m.id)).collect::<Result<Vec<_>>>()?;
    let params = FingerprintBuilder::new(PARAMS_DOMAIN).str(ALL_KEY).finish();
    let inputs = ids.iter().cloned().map(InputId::Node).collect();
    let build = move |inp: &BuildInputs| -> std::result::Result<Output, BuildError> {
        let mut out: Vec<RigEnvelope> = Vec::new();
        for id in &ids {
            out.extend(inp.node::<MemberOut>(id)?.facts);
        }
        Ok(encode(&out)?)
    };
    Ok(Node::new(all_id()?, ALL_KIND, code, params, inputs, build))
}

/// The code fingerprint of this crate's nodes (`CODE_HASH`, made by `build.rs`).
pub fn code_fingerprint() -> Result<Fingerprint> {
    Ok(Fingerprint::from_hex(crate::CODE_HASH)?)
}

/// Every rig envelope node: the members' and the list's.
pub fn nodes(archive: &Archive, frames: &Frames) -> Result<Vec<Node>> {
    let code = code_fingerprint()?;
    let members = members(archive, frames)?;
    let mut out = members
        .iter()
        .map(|m| envelope_node(m, code))
        .collect::<Result<Vec<_>>>()?;
    out.push(all_node(&members, code)?);
    Ok(out)
}

/// The source items the nodes read: the frames' constants (datum's items), then each member's object (a beam once).
/// `roof.trusses.main`'s output comes from the Roof's node.
pub fn sources(archive: &Archive, datum: &Datum) -> Result<Vec<SourceItem>> {
    let mut out = sources::frames_sources(datum)?;
    for m in members(archive, &Frames::from_datum(datum)?)? {
        out.push(sources::object_source(archive.object(&m.id)?)?);
    }
    Ok(out)
}
