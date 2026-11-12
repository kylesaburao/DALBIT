//! Writing a spine's rows (`_write_spine`, `_Out`): one element's [`ElementWriter`] with its models by name, each
//! part's Meta row (`house.roof.spine.<T>.<bay:03>`, the spines' group and placement, the piece's component) and the
//! rows each piece wrote; and the `structure` keep-outs of the rows as written (design section 4: the members' real
//! solids, grown by `MEMBER_DEPTH`).

use std::collections::BTreeMap;

use geom::Vec3;
use graph::NodeId;
use keepout::{Clearance, KeepOut};
use seoul_core::consts::roof_dims::RoofDims;
use seoul_core::rows::names::FINISH_PALETTE;
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape, Stream};
use seoul_core::{ElementId, ElementRows};
use serde::{Deserialize, Serialize};

use crate::names::keepout::{STRUCTURE, class};
use crate::names::rows::GROUP;
use crate::peers::rows::solid_of;
use crate::spines::consts::PLACEMENT;
use crate::spines::error::Result;
use crate::spines::pieces::{STEEL_FLAGS, Stuff, TRIM_FLAGS};
use crate::spines::solids::PartSolid;

/// `MEMBER_DEPTH` (`studio/context/seoul_roof_deck_base.py:83`): the `structure` keep-out's clearance.
pub const MEMBER_DEPTH: f64 = 0.0;
/// The clearance's name (the keep-out table's).
pub const MEMBER_DEPTH_NAME: &str = "MEMBER_DEPTH";

/// The rows one piece wrote: its bay (0 the spring end), its component and its parts' local indices.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PieceRows {
    /// The bay.
    pub bay: u32,
    /// The Meta component.
    pub component: String,
    /// The parts, 1-based local indices in write order.
    pub parts: Vec<u32>,
}

/// A finish and flags.
fn look(stuff: Stuff) -> (String, &'static str) {
    match stuff {
        Stuff::Steel => (format!("{FINISH_PALETTE}{}", RoofDims::BRONZE), STEEL_FLAGS),
        Stuff::Oak => (format!("{FINISH_PALETTE}{}", RoofDims::OAK), STEEL_FLAGS),
        Stuff::Brass => (format!("{FINISH_PALETTE}{}", RoofDims::BRASS), TRIM_FLAGS),
    }
}

/// One element's writer, its models by name and its rows by piece.
pub struct Out {
    w: ElementWriter,
    models: BTreeMap<String, Ref>,
    /// The rows by piece, in write order.
    pub pieces: Vec<PieceRows>,
}

impl Out {
    /// A writer for element `id`.
    pub fn new(id: &NodeId) -> Result<Self> {
        Ok(Self {
            w: ElementWriter::new(ElementId::new(id.as_str())?),
            models: BTreeMap::new(),
            pieces: Vec::new(),
        })
    }

    /// The model `name`, made the first time.
    pub fn model(&mut self, name: &str) -> Result<Ref> {
        if let Some(r) = self.models.get(name) {
            return Ok(r.clone());
        }
        let r = self
            .w
            .model(name, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
        self.models.insert(name.to_owned(), r.clone());
        Ok(r)
    }

    fn note(&mut self, bay: u32, component: &str, part: u32) {
        match self
            .pieces
            .iter_mut()
            .find(|p| p.bay == bay && p.component == component)
        {
            Some(p) => p.parts.push(part),
            None => self.pieces.push(PieceRows {
                bay,
                component: component.to_owned(),
                parts: vec![part],
            }),
        }
    }

    /// A box or wedge part.
    pub fn solid(&mut self, key: (u32, &str), source: &str, sol: &PartSolid, stuff: Stuff, model: &Ref) -> Result<u32> {
        let meta = self.w.meta(source, GROUP, key.1, PLACEMENT)?;
        let (finish, flags) = look(stuff);
        let i = self.w.part(&PartSpec {
            shape: sol.shape,
            centre: sol.centre,
            size: sol.size,
            angles: sol.angles,
            finish: &finish,
            meta,
            flags,
            model: model.clone(),
        })?;
        self.note(key.0, key.1, i);
        Ok(i)
    }

    /// A cylinder cap from `base` along the unit `out`, `d` round and `h` long.
    #[allow(clippy::too_many_arguments)]
    pub fn cap(
        &mut self,
        key: (u32, &str),
        source: &str,
        base: Vec3,
        out: Vec3,
        (d, h): (f64, f64),
        stuff: Stuff,
        model: &Ref,
    ) -> Result<u32> {
        let meta = self.w.meta(source, GROUP, key.1, PLACEMENT)?;
        let (finish, flags) = look(stuff);
        let tip = Vec3::new(base.x + out.x * h, base.y + out.y * h, base.z + out.z * h);
        let spec = PartSpec {
            shape: Shape::Cyl,
            centre: base,
            size: Vec3::new(d, d, d),
            angles: [0.0; 3],
            finish: &finish,
            meta,
            flags,
            model: model.clone(),
        };
        let i = self.w.member(base, tip, d, d, &spec)?;
        self.note(key.0, key.1, i);
        Ok(i)
    }

    /// The rows written.
    #[must_use]
    pub fn finish(self) -> (ElementRows, Vec<PieceRows>) {
        (self.w.finish(), self.pieces)
    }
}

/// The `structure` keep-outs of `rows` as written, one a part, owned by `owner`.
pub fn structure_keep_outs(owner: &NodeId, rows: &ElementRows) -> std::result::Result<Vec<KeepOut>, crate::RoofError> {
    let class = class(STRUCTURE)?;
    let clearance = Clearance::new(MEMBER_DEPTH_NAME, MEMBER_DEPTH)?;
    rows.parts
        .iter()
        .map(|p| {
            Ok(KeepOut::inflated(
                owner.clone(),
                class.clone(),
                &solid_of(p)?,
                clearance.clone(),
            )?)
        })
        .collect()
}
