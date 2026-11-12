//! The rig envelopes as graph nodes: one per portal member (`seoul.production.rig_envelope.<archive id>`: 6 footings, 6
//! columns with shaft and foot, beam 002) and their list (`seoul.production.rig_envelopes.all`), in the Python's order:
//! footings by id, columns by id (shaft then foot), the kept collecting beams by id. A member node reads the frames'
//! constants and its archive object; a column's also reads the beams standing on it (`column_top`'s), chosen when the
//! graph is made by the same test the build applies.

use cache::{Fingerprint, FingerprintBuilder};
use datum::Datum;
use graph::{BuildError, BuildInputs, InputId, Node, NodeId, Output, encode};
use seoul_core::ElementId;
use seoul_core::archive::{Archive, Object};
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::frames::Frames;
use seoul_core::sources::{self, SourceItem};

use crate::detail::{DROPPED_BEAMS, ROLE_COLLECTOR, ROLE_FOOTING, ROLE_MEGACOLUMN};
use crate::envelope::{beam_envelope, column_envelopes, footing_envelope};
use crate::error::Result;
use crate::portal::{column_top, portal_beam, portal_box, r, stands_on};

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

/// One member's envelopes (one, or a column's shaft and foot), from its object and, for a column, its beams'.
pub fn member_envelopes(
    frames: &Frames,
    obj: &Object,
    kind: &MemberKind,
    beams: &[Object],
) -> Result<Vec<RigEnvelope>> {
    Ok(match kind {
        MemberKind::Footing => vec![footing_envelope(&portal_box(frames, obj)?)],
        MemberKind::Column { .. } => {
            let column = portal_box(frames, obj)?;
            let rows = beams
                .iter()
                .map(|b| portal_beam(frames, b))
                .collect::<std::result::Result<Vec<_>, _>>()?;
            // Every archive column carries its cap plate (its oracle's dump).
            column_envelopes(&column, r(column_top(&column, &rows)), true).to_vec()
        }
        MemberKind::Beam => vec![beam_envelope(&portal_beam(frames, obj)?)],
    })
}

/// Every envelope, in order, without the graph (`seoul_production.rig_envelopes`).
pub fn rig_envelopes(archive: &Archive, frames: &Frames) -> Result<Vec<RigEnvelope>> {
    let mut out = Vec::new();
    for m in members(archive, frames)? {
        let beams = column_beams(&m)
            .iter()
            .map(|id| archive.object(id).cloned())
            .collect::<std::result::Result<Vec<_>, _>>()?;
        out.extend(member_envelopes(frames, archive.object(&m.id)?, &m.kind, &beams)?);
    }
    Ok(out)
}

/// A column's beams' ids; none for another member.
fn column_beams(m: &Member) -> &[String] {
    match &m.kind {
        MemberKind::Column { beams } => beams,
        _ => &[],
    }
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

/// A member's node: inputs the frames' constants, its object and (a column) its beams', in that order.
pub fn envelope_node(member: &Member, code: Fingerprint) -> Result<Node> {
    let mut inputs = sources::frames_inputs()?;
    for id in std::iter::once(&member.id).chain(column_beams(member)) {
        inputs.push(InputId::Source(sources::archive_object(id)?));
    }
    let params = FingerprintBuilder::new(PARAMS_DOMAIN)
        .str(&member.id)
        .str(member.kind.name())
        .finish();
    let m = member.clone();
    let build = move |inp: &BuildInputs| -> std::result::Result<Output, BuildError> {
        let frames = sources::frames_from(inp)?;
        let obj = sources::object_from(inp, &m.id)?;
        let beams = column_beams(&m)
            .iter()
            .map(|id| sources::object_from(inp, id))
            .collect::<std::result::Result<Vec<_>, _>>()?;
        let out = member_envelopes(&frames, &obj, &m.kind, &beams).map_err(failed)?;
        Ok(encode(&out)?)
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
            out.extend(inp.node::<Vec<RigEnvelope>>(id)?);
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
pub fn sources(archive: &Archive, datum: &Datum) -> Result<Vec<SourceItem>> {
    let mut out = sources::frames_sources(datum)?;
    for m in members(archive, &Frames::from_datum(datum)?)? {
        out.push(sources::object_source(archive.object(&m.id)?)?);
    }
    Ok(out)
}
