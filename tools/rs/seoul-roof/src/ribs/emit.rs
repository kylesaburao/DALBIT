//! A lattice element's rows (`seoul_roof_ribs.write` for one element, decision 11: per-element lattice models) and its
//! keep-outs: each part a Parts row with its Meta row (its sourceId, the Roof's group, its component, its model's
//! name), a new `Lattice<NN>` model (or another stem's, [`LatticeRows::with_stem`]) every `CHUNK` parts counted within
//! the element; and each part as written reserved as the element's keep-out class at contact.

use geom::{Frame, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut, KeepOutClass};
use seoul_core::assemble::ledger::CHUNK;
use seoul_core::consts::RoofDims;
use seoul_core::rows::names::{FINISH_PALETTE, FLAG_DECOR, FLAG_STRUCTURAL};
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape as RowShape, Stream};
use seoul_core::{ElementId, ElementRows};

use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::names::keepout::CONTACT;
use crate::names::rows::{GROUP, chunk_model, model};
use crate::peers::rows::solid_of;
use crate::ribs::reads::geom_err;

/// The contact keep-outs' clearance: none (the `CONTACT` rows of `names::keepout`).
const NO_CLEARANCE: f64 = 0.0;

/// A part's look: its finish and flags.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Look {
    /// Oak, structural (`sz.oak`, `LOCKED`): pieces, fills and caps.
    Oak,
    /// Bronze, structural (`sz.bronze`, `LOCKED`): a node's plate.
    Bronze,
    /// Brass, decor (`sz.brass`, `DECOR`): a node's bolt caps.
    Brass,
    /// Oak, decor (`sz.oak`, `DECOR`): a node's tenon ends.
    OakDecor,
}

impl Look {
    fn finish(self) -> String {
        let swatch = match self {
            Self::Oak | Self::OakDecor => RoofDims::OAK,
            Self::Bronze => RoofDims::BRONZE,
            Self::Brass => RoofDims::BRASS,
        };
        format!("{FINISH_PALETTE}{swatch}")
    }

    fn flags(self) -> String {
        match self {
            Self::Oak | Self::Bronze => FLAG_STRUCTURAL,
            Self::Brass | Self::OakDecor => FLAG_DECOR,
        }
        .to_string()
    }
}

/// One lattice element's writer.
pub struct LatticeRows {
    w: ElementWriter,
    model: Ref,
    name: String,
    in_model: usize,
    models: u32,
    stem: &'static str,
}

impl LatticeRows {
    /// A writer for element `id`, its models `Lattice<NN>`.
    pub fn new(id: &NodeId) -> Result<Self, RoofError> {
        Self::with_stem(id, model::LATTICE)
    }

    /// A writer for element `id`, its models `<stem><NN>` (`Deck<NN>` for a deck run).
    pub fn with_stem(id: &NodeId, stem: &'static str) -> Result<Self, RoofError> {
        Ok(Self {
            w: ElementWriter::new(ElementId::new(id.as_str())?),
            model: Ref::None,
            name: String::new(),
            in_model: CHUNK,
            models: 0,
            stem,
        })
    }

    /// Writes a part of `shape` (`box`, `wedge` or `cyl`) laid as `s`, under sourceId `sid` and Meta `component`;
    /// returns its local index.
    pub fn part(
        &mut self,
        shape: RowShape,
        s: &Shape,
        sid: &str,
        component: &str,
        look: Look,
    ) -> Result<u32, RoofError> {
        if self.in_model >= CHUNK {
            self.models += 1;
            self.name = chunk_model(self.stem, self.models);
            self.model = self
                .w
                .model(&self.name, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
            self.in_model = 0;
        }
        self.in_model += 1;
        let meta = self.w.meta(sid, GROUP, component, &self.name)?;
        let a = Frame::from_axes(s.c, s.ex, s.ey).map_err(geom_err)?.row_angles();
        let (finish, flags) = (look.finish(), look.flags());
        Ok(self.w.part(&PartSpec {
            shape,
            centre: s.c,
            size: Vec3::new(s.size[0], s.size[1], s.size[2]),
            angles: [a.yaw, a.pitch, a.roll],
            finish: &finish,
            meta,
            flags: &flags,
            model: self.model.clone(),
        })?)
    }

    /// The rows written.
    #[must_use]
    pub fn finish(self) -> ElementRows {
        self.w.finish()
    }
}

/// Each part of `rows` as written, reserved as `class` at contact, owned by `owner`.
pub fn keep_outs(owner: &NodeId, class: &KeepOutClass, rows: &ElementRows) -> Result<Vec<KeepOut>, RoofError> {
    let contact = Clearance::new(CONTACT, NO_CLEARANCE)?;
    rows.parts
        .iter()
        .map(|p| {
            Ok(KeepOut::inflated(
                owner.clone(),
                class.clone(),
                &solid_of(p)?,
                contact.clone(),
            )?)
        })
        .collect()
}
