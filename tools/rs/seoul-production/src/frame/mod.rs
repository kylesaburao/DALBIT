//! The frame's part rows (`seoul_production_rig.py`), one module per member family: the portal's footings, columns
//! and beams (package PR2), and the rings, hangers, cross members and PA steel (package PR3). This module holds the
//! portal member node, `production.portal.<archive id>` (layer 1, PR2), which writes its member's rows from the lowered
//! row its envelope node gives ([`portal_rows`]), [`Parts`] (the parts of one or more members, each under its Meta, in one chunk model) and
//! the finishes the frame reads from Production's Finish table.
//!
//! Each frame element declares its chunk model by the chunk's name (`Footings`, `Columns`, `Beams`, `Rings`,
//! `Hangers`, `CrossMembers`, `PaSteel`), Atomic; the Production page (package PR6) parents the chunks under `Frame` and
//! chunks them as the Python does.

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
use seoul_core::rows::{AttrValue, ElementWriter, PartSpec, Ref, Shape, Stream};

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
/// `technical`, cabinets, cable trays, sensors and monitors: matte black enclosures.
pub const TECHNICAL: &str = "Hood";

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

/// Parts in one chunk model, in order, each under the Meta of the member being written (the first member's from
/// [`Parts::new`], the next from [`Parts::member_of`], a component in its role's place when given).
pub struct Parts {
    w: ElementWriter,
    meta: u32,
    model: Ref,
}

impl Parts {
    /// The parts of element `owner` for the archive member `source_id` (`_meta`: its group and role from the id, after
    /// a house prefix; placement `Frame`), in the Atomic chunk model `chunk`.
    pub fn new(owner: ElementId, source_id: &str, chunk: &str) -> Result<Self, ProductionError> {
        let mut w = ElementWriter::new(owner);
        let model = w.model(chunk, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
        let meta = member_meta(&mut w, source_id, None)?;
        Ok(Self { w, meta, model })
    }

    /// The parts that follow go under the member `source_id`'s Meta (`_meta`), `component` in its role's place when
    /// given, in the same chunk model: a chunk holding several members' parts (`_Chunks.write`).
    pub fn member_of(&mut self, source_id: &str, component: Option<&str>) -> Result<(), ProductionError> {
        self.meta = member_meta(&mut self.w, source_id, component)?;
        Ok(())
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
        self.shaped_member(Shape::Box, a, b, w, h, finish, flags)
    }

    /// A member of `shape` (a box or a round) from `a` to `b`, `w` across and `h` up (`rs.member(.., shape=)`).
    #[allow(clippy::too_many_arguments)]
    pub fn shaped_member(
        &mut self,
        shape: Shape,
        a: Vec3,
        b: Vec3,
        w: f64,
        h: f64,
        finish: &str,
        flags: &str,
    ) -> Result<u32, ProductionError> {
        let spec = self.spec(shape, a, Vec3::new(w, w, h), [0.0; 3], finish, flags);
        Ok(self.w.member(a, b, w, h, &spec)?)
    }

    /// A part turned to row angles `[yaw, pitch, roll]` (`SPEC_TURNED`: `rs.wedge` with all three).
    pub fn turned(
        &mut self,
        shape: Shape,
        centre: Vec3,
        size: Vec3,
        angles: [f64; 3],
        finish: &str,
        flags: &str,
    ) -> Result<u32, ProductionError> {
        Ok(self.w.part(&self.spec(shape, centre, size, angles, finish, flags))?)
    }

    /// An attribute on part `part`, a Parts index this writer returned (`rs.attr`).
    pub fn attr(&mut self, part: u32, name: &str, value: AttrValue) -> Result<u32, ProductionError> {
        Ok(self.w.attr(Ref::Local(part), name, value)?)
    }

    /// The rows written so far.
    #[must_use]
    pub fn rows(&self) -> &seoul_core::element::ElementRows {
        self.w.rows()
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

/// `_meta`: the Meta row of the member `source_id`, its group and role from the id (after a house prefix), `component`
/// in the role's place when given; placement `Frame`.
fn member_meta(w: &mut ElementWriter, source_id: &str, component: Option<&str>) -> Result<u32, ProductionError> {
    let mut fields: Vec<&str> = source_id.split(ID_SEP).collect();
    if fields.first() == Some(&HOUSE) {
        fields.remove(0);
    }
    let [group, role, ..] = fields.as_slice() else {
        return Err(ProductionError::Name(format!(
            "{source_id:?} isn't a [house.]<group>.<role>.<nnn> id"
        )));
    };
    Ok(w.meta(source_id, group, component.unwrap_or(role), model::FRAME)?)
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
