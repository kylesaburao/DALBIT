//! The towers' graph nodes and the source items they read:
//!
//! - `seoul.towers.form.<Tower>` ([`form_node`]): inputs, in order: the pad's archive mass
//!   (`archive.<id>`, the object, whose first ring the build reads), the joint line ([`JOINT_LINE_SOURCE`]), Kit's `COLLAR_PROUD`, the tower's form
//!   law (`seoul.towers.form_law.<Tower>`), Kit's `SEAM_W` (`SET`), then the plan frame (the datum's items,
//!   `seoul_core::sources::frames_inputs`). Output: [`PlacedForm`].
//! - `seoul.towers.joint.<Tower>` ([`joint_node`]): inputs: the form node, [`LOBBY_TOP_SOURCE`], then the plan frame.
//!   Output: [`JointRecord`]. The drum's dims are seoul-core constants (the code hash covers them).
//! - `seoul.towers.stone_spec.<Tower>` ([`crate::spec::node::stone_spec_node`]): the form node, Production's rig list
//!   and the tower's stone spec values. Output: `TowerStoneSpec`.
//!
//! Archive objects, Kit values and the frame's datum items are `seoul_core::sources`' ids, each carrying its value's
//! fingerprint; a derived source (the joint line, a form law, `LOBBY_TOP`) is the towers' own, and a derived one with
//! no fingerprint of its own carries the hash of its encoded value, so it changes exactly when its value does.

use cache::{Fingerprint, FingerprintBuilder};
use graph::{BuildInputs, Graph, InputId, Node, NodeId, Output, SourceId, encode};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::JointRecord;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::{archive_object, frames_from, frames_inputs, kit_path, object_from, object_source};
use serde::Serialize;

use crate::context::{TowerContext, pad_base};
use crate::error::{Result, TowersError};
use crate::form::{FormInputs, placed_form};
use crate::joint::joint;
use crate::joint_line::{JointLine, joint_line};
use crate::law::FormLaw;
use crate::spec::node::{stone_spec_node, values_source};
use crate::towers::{ALL, pad_mass};

/// The code hash of this crate's and seoul-core's sources and the workspace's lock (made by `build.rs`).
pub const CODE_HASH: &str = env!("CODE_HASH");
/// The form nodes' id prefix (`seoul.towers.form.<Tower>`).
pub const FORM_PREFIX: &str = "seoul.towers.form";
/// The joint nodes' id prefix (`seoul.towers.joint.<Tower>`).
pub const JOINT_PREFIX: &str = "seoul.towers.joint";
/// The form node's build function.
pub const FORM_KIND: &str = "placed_form";
/// The joint node's build function.
pub const JOINT_KIND: &str = "joint";
/// The joint line's source ([`JointLine`]).
pub const JOINT_LINE_SOURCE: &str = "seoul.towers.joint_line";
/// `LOBBY_TOP`'s source.
pub const LOBBY_TOP_SOURCE: &str = "seoul.towers.LOBBY_TOP";
/// A form law's source prefix (`seoul.towers.form_law.<Tower>`).
pub const FORM_LAW_PREFIX: &str = "seoul.towers.form_law";
/// The domain of a derived source's value hash.
const DERIVED_DOMAIN: &str = "seoul.towers.derived";
/// The domain of the form and joint nodes' parameters.
const PARAMS_DOMAIN: &str = "seoul.towers.params";

/// Joins id segments.
fn id(parts: &[&str]) -> String {
    parts.join(".")
}

/// `seoul.towers.form.<Tower>`.
pub fn form_id(key: TowerKey) -> Result<NodeId> {
    Ok(NodeId::new(id(&[FORM_PREFIX, key.key()]))?)
}

/// `seoul.towers.joint.<Tower>`.
pub fn joint_id(key: TowerKey) -> Result<NodeId> {
    Ok(NodeId::new(id(&[JOINT_PREFIX, key.key()]))?)
}

/// `seoul.towers.form_law.<Tower>`.
pub fn form_law_source(key: TowerKey) -> Result<SourceId> {
    Ok(SourceId::new(id(&[FORM_LAW_PREFIX, key.key()]))?)
}

/// The fingerprint of a derived source: its id and encoded value.
fn derived(source: &SourceId, value: &Output) -> Fingerprint {
    FingerprintBuilder::new(DERIVED_DOMAIN)
        .str(source.as_str())
        .bytes(value.as_bytes())
        .finish()
}

/// The nodes' parameters: the node's kind and tower (every number they read is an input or a code constant).
pub(crate) fn params(kind: &str, key: TowerKey) -> Fingerprint {
    FingerprintBuilder::new(PARAMS_DOMAIN).str(kind).str(key.key()).finish()
}

/// The code fingerprint.
pub(crate) fn code() -> Result<Fingerprint> {
    Fingerprint::from_hex(CODE_HASH).map_err(|e| TowersError::Graph(e.to_string()))
}

/// Adds one source with its fingerprint and value.
fn add<T: Serialize>(graph: &mut Graph, source: SourceId, fingerprint: Option<Fingerprint>, value: &T) -> Result<()> {
    let value = encode(value)?;
    let fingerprint = fingerprint.unwrap_or_else(|| derived(&source, &value));
    graph.add_source(source, fingerprint, value)?;
    Ok(())
}

/// Adds every source the towers' nodes read: the frame's datum items (each unless the graph holds it already: they
/// are the datum's, shared by every section), Kit's three values, `LOBBY_TOP`, the joint line, each form law, each
/// pad mass and each tower's stone spec values.
pub fn add_sources(graph: &mut Graph, cx: &TowerContext) -> Result<()> {
    use crate::context::COLLAR_PROUD_PATH;
    use seoul_core::consts::kit_refs::SEAM_W_PATH;
    for (source, fingerprint, value) in &cx.frame_sources {
        if graph.source(source).is_none() {
            graph.add_source(source.clone(), *fingerprint, value.clone())?;
        }
    }
    add(
        graph,
        kit_path(&COLLAR_PROUD_PATH)?,
        Some(cx.collar_proud.fingerprint),
        &cx.collar_proud.value,
    )?;
    add(
        graph,
        kit_path(&SEAM_W_PATH)?,
        Some(cx.seam_w.fingerprint),
        &cx.seam_w.value,
    )?;
    add(
        graph,
        SourceId::new(LOBBY_TOP_SOURCE)?,
        Some(cx.lobby_top.fingerprint),
        &cx.lobby_top.value,
    )?;
    let line = joint_line(&cx.frame, cx.coplanar_set.value);
    add(graph, SourceId::new(JOINT_LINE_SOURCE)?, None, &line)?;
    let laws = cx.law_context();
    for key in ALL {
        add(graph, form_law_source(key)?, None, &FormLaw::of(key, &laws))?;
        let pad = cx.pad(key)?;
        let (source, fingerprint, value) = object_source(&pad.object)?;
        graph.add_source(source, fingerprint, value)?;
        let spec = cx.spec_values(key)?;
        add(graph, values_source(key)?, Some(spec.fingerprint), &spec.value)?;
    }
    Ok(())
}

/// `seoul.towers.form.<Tower>` (module doc).
pub fn form_node(key: TowerKey) -> Result<Node> {
    use crate::context::COLLAR_PROUD_PATH;
    use seoul_core::consts::kit_refs::SEAM_W_PATH;
    let mass_id = pad_mass(key);
    let mass = archive_object(mass_id)?;
    let line = SourceId::new(JOINT_LINE_SOURCE)?;
    let proud = kit_path(&COLLAR_PROUD_PATH)?;
    let law = form_law_source(key)?;
    let seam = kit_path(&SEAM_W_PATH)?;
    let mut inputs = [&mass, &line, &proud, &law, &seam]
        .map(|s| InputId::Source(s.clone()))
        .to_vec();
    inputs.extend(frames_inputs()?);
    Ok(Node::new(
        form_id(key)?,
        FORM_KIND,
        code()?,
        params(FORM_KIND, key),
        inputs,
        move |ins: &BuildInputs| {
            let base_m = pad_base(&object_from(ins, mass_id)?)?;
            let line: JointLine = ins.source(&line)?;
            let law: FormLaw = ins.source(&law)?;
            let ctx = frames_from(ins)?;
            let placed = placed_form(&FormInputs {
                ctx: &ctx,
                line: &line,
                collar_proud: ins.source(&proud)?,
                seam_w: ins.source(&seam)?,
                pad_base_m: &base_m,
                law: &law,
            })?;
            Ok(encode(&placed)?)
        },
    ))
}

/// `seoul.towers.joint.<Tower>` (module doc).
pub fn joint_node(key: TowerKey) -> Result<Node> {
    let form = form_id(key)?;
    let lobby = SourceId::new(LOBBY_TOP_SOURCE)?;
    let mut inputs = vec![InputId::Node(form.clone()), InputId::Source(lobby.clone())];
    inputs.extend(frames_inputs()?);
    Ok(Node::new(
        joint_id(key)?,
        JOINT_KIND,
        code()?,
        params(JOINT_KIND, key),
        inputs,
        move |ins: &BuildInputs| {
            let placed: PlacedForm = ins.node(&form)?;
            let ctx = frames_from(ins)?;
            let record: JointRecord = joint(&ctx, key, &placed, ins.source(&lobby)?)?;
            Ok(encode(&record)?)
        },
    ))
}

/// Every towers node: each tower's form, then its joint and its stone spec.
pub fn nodes() -> Result<Vec<Node>> {
    let mut out = Vec::new();
    for key in ALL {
        out.push(form_node(key)?);
        out.push(joint_node(key)?);
        out.push(stone_spec_node(key)?);
    }
    Ok(out)
}
