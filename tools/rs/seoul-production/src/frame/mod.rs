//! The frame's part rows (`seoul_production_rig.py`), one module per member family: the portal's footings, columns
//! and beams (package PR2), and the rings, hangers, cross members and PA steel (package PR3). This module holds the
//! portal member node, `production.portal.<archive id>` (layer 1, PR2), which writes its member's rows from the lowered
//! row its envelope node gives ([`portal_rows`]), [`Parts`] (one member's parts under its Meta, in one chunk model) and
//! the finishes the frame reads from Production's Finish table.
//!
//! Each portal element declares its chunk model by the chunk's name (`Footings`, `Columns`, `Beams`), Atomic; the
//! Production page (package PR6) parents the chunks under `Frame` and chunks them as the Python does.

pub mod beam;
pub mod column;
pub mod cross;
pub mod footing;
pub mod hanger;
pub mod pa;
pub mod ring;

use geom::Vec3;
use graph::{BuildInputs, Node, NodeId};
use seoul_core::ElementId;
use seoul_core::rows::names::{FINISH_PALETTE, FLAG_STRUCTURAL};
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape, Stream};

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{Layer, PORTAL};
use crate::names::rows::{HOUSE, ID_SEP, model};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::nodes::{MemberOut, envelope_id};
use crate::portal::PortalRow;

/// The Finish table's palette entries the portal reads (`seoul_production.FINISH`, `seoul_production.py:170-173`):
/// `concrete`, the footings'.
pub const CONCRETE: &str = "Concrete";
/// `structural`, the collecting beams': dark bronze steel.
pub const STRUCTURAL: &str = "Fin";
/// `steel_light`, the megacolumns'.
pub const STEEL_LIGHT: &str = "Stainless";

/// A palette entry as a finish key (`PALETTE + entry`).
#[must_use]
pub fn palette(entry: &str) -> String {
    format!("{FINISH_PALETTE}{entry}")
}

/// The steel's and concrete's flags (`FLAGS_STEEL`, `seoul_production_rig.py:243`): structural.
#[must_use]
pub fn steel_flags() -> String {
    FLAG_STRUCTURAL.to_string()
}

/// One member's parts: written under its Meta row in one chunk model, in order.
pub struct Parts {
    w: ElementWriter,
    meta: u32,
    model: Ref,
}

impl Parts {
    /// The parts of element `owner` for the archive member `source_id` (`_meta`: its group and role from the id, after
    /// a house prefix; placement `Frame`), in the Atomic chunk model `chunk`.
    pub fn new(owner: ElementId, source_id: &str, chunk: &str) -> Result<Self, ProductionError> {
        let mut fields: Vec<&str> = source_id.split(ID_SEP).collect();
        if fields.first() == Some(&HOUSE) {
            fields.remove(0);
        }
        let [group, role, ..] = fields.as_slice() else {
            return Err(ProductionError::Name(format!(
                "{source_id:?} isn't a [house.]<group>.<role>.<nnn> id"
            )));
        };
        let mut w = ElementWriter::new(owner);
        let model = w.model(chunk, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
        let meta = w.meta(source_id, group, role, model::FRAME)?;
        Ok(Self { w, meta, model })
    }

    /// A part (`rs.box`, `rs.wedge`, `rs.cyl` at yaw and pitch, roll 0).
    #[allow(clippy::too_many_arguments)]
    pub fn part(
        &mut self,
        shape: Shape,
        centre: Vec3,
        size: Vec3,
        yaw: f64,
        pitch: f64,
        finish: &str,
        flags: &str,
    ) -> Result<u32, ProductionError> {
        Ok(self
            .w
            .part(&self.spec(shape, centre, size, [yaw, pitch, 0.0], finish, flags))?)
    }

    /// A box member from `a` to `b`, `w` across and `h` up (`rs.member`).
    pub fn member(
        &mut self,
        a: Vec3,
        b: Vec3,
        w: f64,
        h: f64,
        finish: &str,
        flags: &str,
    ) -> Result<u32, ProductionError> {
        let spec = self.spec(Shape::Box, a, Vec3::new(w, w, h), [0.0; 3], finish, flags);
        Ok(self.w.member(a, b, w, h, &spec)?)
    }

    /// The rows written.
    #[must_use]
    pub fn finish(self) -> seoul_core::element::ElementRows {
        self.w.finish()
    }

    fn spec<'a>(
        &self,
        shape: Shape,
        centre: Vec3,
        size: Vec3,
        angles: [f64; 3],
        finish: &'a str,
        flags: &'a str,
    ) -> PartSpec<'a> {
        PartSpec {
            shape,
            centre,
            size,
            angles,
            finish,
            meta: self.meta,
            flags,
            model: self.model.clone(),
        }
    }
}

/// `production.portal.<archive id>`.
pub fn portal_id(member: &str) -> Result<NodeId, ProductionError> {
    ids::production(PORTAL, member)
}

/// The member's rows from its lowered row (`seoul_production_rig.rows`' Footings, Columns and Beams loops): a
/// footing, a column built to its `Top` with its cap plate by `Cap`, or a collecting beam.
pub fn portal_rows(owner: ElementId, row: &PortalRow) -> Result<ElementOut<()>, ProductionError> {
    let rows = match row {
        PortalRow::Footing(f) => footing::footing_parts(owner, f)?,
        PortalRow::Column(c) => column::column_parts(owner, c)?,
        PortalRow::Beam(b) => beam::beam_parts(owner, b)?,
    };
    Ok(ElementOut {
        rows,
        keep_outs: Vec::new(),
        facts: (),
        layout: (),
    })
}

/// A portal member's rows, from its envelope node's lowered row.
pub fn build_portal(inputs: &BuildInputs, member: &str) -> BuildResult<()> {
    let row = inputs.node::<MemberOut>(&envelope_id(member)?)?.layout;
    Ok(portal_rows(portal_element(member)?, &row)?)
}

/// The element id of `production.portal.<member>`.
fn portal_element(member: &str) -> Result<ElementId, ProductionError> {
    Ok(ElementId::new(portal_id(member)?.as_str())?)
}

/// `production.portal.<archive id>`: its envelope node (`production.rig_envelope.<archive id>`), whose layout is the
/// member's lowered row.
pub fn portal_node(ctx: &NodeCtx, member: &str) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).node(&envelope_id(member)?)?;
    let key = member.to_owned();
    element_node(ctx, PORTAL, member, inputs, move |i| build_portal(i, &key))
}
