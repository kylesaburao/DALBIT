//! A lobe's diamond cross pieces laid (`seoul_roof_ribs_cross.lobe` and `_along`; the node is `ribs::cross`, each
//! piece's try `ribs::cross_piece`): along each built rib with a neighbour in its family, every uncrossed stretch takes
//! a piece every pitch, each laid as a run of family `CROSS` and its parts placed as a rib's.

use graph::NodeId;
use keepout::{KeepOut, KeepOutSource};
use seoul_core::consts::RoofDims;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::joint::py_max;
use crate::names::keepout::{CONTACT, LATTICE, class};
use crate::names::rows::family::{FIRST, SECOND};
use crate::ribs::RibKey;
use crate::ribs::cross_lay::{
    CROSS_CLEAR_WIDTHS, End, UNCROSSED_PITCHES, cross2, crossings, ends_of, nearest, runs, uncrossed,
};
use crate::ribs::face::PlaneSolid;
use crate::ribs::frames::RibFrames;
use crate::ribs::lay::LobeCtx;
use crate::ribs::parts::{Landed, Landing, RibCounts, RibOut, classes, rib_parts};
use crate::ribs::pieces::{LatticePart, PadRule, PartCtx, PartKind};
use crate::ribs::reads::Both;
use crate::ribs::reserve::Reserve;
use crate::ribs::rib::RibLine;

/// The pieces' own keep-outs' clearance: none (the `CONTACT` rows of `names::keepout`).
const NO_CLEARANCE: f64 = 0.0;

/// What came of one cross piece's try.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Try {
    /// Laid.
    Built,
    /// Left out: no rib of either family met within reach (`N_CROSS_LEFT`).
    Left,
    /// No diamond to fill: the two ribs' sections meet along its line.
    Short,
}

/// One cross piece's try: its index, the rib it starts from, and what came of it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct CrossTry {
    /// Its index (the sourceId's).
    pub index: u32,
    /// The rib it starts from.
    pub rib: RibKey,
    /// What came of it.
    pub what: Try,
}

/// A lobe's cross pieces (node `roof.cross.l<k>`'s facts).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CrossOut {
    /// Each laid piece: its index and its parts.
    pub pieces: Vec<(u32, Vec<LatticePart>)>,
    /// Every try, in order.
    pub tries: Vec<CrossTry>,
    /// Stretches left with no bearing (`N_CROSS_LEFT`'s other half).
    pub no_bearing: u32,
    /// What laying the pieces counted.
    pub counts: RibCounts,
}

/// One rib of the lobe as the cross pieces read it: its line, its frames and its built parts.
pub struct LobeRib<'a> {
    /// Its line with its faces.
    pub line: RibLine,
    /// Its frames.
    pub frames: &'a RibFrames,
    /// Its built parts.
    pub out: &'a RibOut,
}

impl LobeRib<'_> {
    /// Its pieces' shapes.
    pub(crate) fn pieces(&self) -> impl Iterator<Item = &crate::joint::mitre::Shape> {
        self.out
            .parts
            .iter()
            .filter(|p| p.kind == PartKind::Piece)
            .map(|p| &p.shape)
    }
}

/// What a lobe's cross pieces are laid with.
pub struct CrossCtx<'a, S: KeepOutSource + ?Sized> {
    /// The frames' context (stand-in members, the lobe's lines).
    pub lobe: LobeCtx<'a>,
    /// The parts' context.
    pub parts: PartCtx<'a>,
    /// The keep-outs placed before the node.
    pub source: &'a S,
    /// The node's id (its keep-outs' owner).
    pub owner: &'a NodeId,
}

/// The lobe's cross pieces (module doc), `ribs` in key order.
pub fn lobe_cross<S: KeepOutSource + ?Sized>(
    c: &CrossCtx<'_, S>,
    k: u32,
    ribs: &[LobeRib<'_>],
) -> Result<CrossOut, RoofError> {
    let mut b = Builder {
        c,
        k,
        ribs,
        out: CrossOut {
            pieces: Vec::new(),
            tries: Vec::new(),
            no_bearing: 0,
            counts: RibCounts::default(),
        },
        index: 0,
        kept: Vec::new(),
        planes: Vec::with_capacity(ribs.len()),
        landed: Vec::new(),
    };
    for r in ribs {
        let landed = r.out.parts.iter().map(Landed::of).collect::<Result<Vec<_>, _>>()?;
        b.planes.push(landed.iter().map(|l| l.planes.clone()).collect());
        b.landed.extend(landed);
    }
    let sec = c.parts.rules.sec;
    let pitch = RoofDims::RIB_PITCH;
    let least = f64::from(CROSS_CLEAR_WIDTHS) * sec.w / pitch;
    for fam in [FIRST, SECOND] {
        let built: Vec<&LobeRib<'_>> = ribs
            .iter()
            .filter(|r| r.line.family == fam && r.out.extent.is_some())
            .collect();
        for (n, rib) in built.iter().enumerate() {
            let neighbour = built.get(n + 1).or_else(|| n.checked_sub(1).and_then(|m| built.get(m)));
            let Some(neighbour) = neighbour else { continue };
            let own = runs(rib.line.line.a, rib.line.d, rib.pieces(), sec.w);
            let ends = b.ends(fam)?;
            b.along(rib, neighbour, &ends, &own, (pitch, least))?;
        }
    }
    Ok(b.out)
}

/// A lobe's cross pieces as they are laid.
pub(crate) struct Builder<'a, 'r, S: KeepOutSource + ?Sized> {
    pub(crate) c: &'a CrossCtx<'a, S>,
    pub(crate) k: u32,
    pub(crate) ribs: &'a [LobeRib<'r>],
    pub(crate) out: CrossOut,
    pub(crate) index: u32,
    pub(crate) kept: Vec<KeepOut>,
    /// Each rib's parts' planes.
    pub(crate) planes: Vec<Vec<PlaneSolid>>,
    /// Every rib's parts as an end lands on them.
    pub(crate) landed: Vec<Landed>,
}

impl<S: KeepOutSource + ?Sized> Builder<'_, '_, S> {
    /// Every built piece end of the families other than `fam`, the cross pieces laid so far included (`_ends`).
    pub(crate) fn ends(&self, fam: u32) -> Result<Vec<End>, RoofError> {
        let mut shapes: Vec<&crate::joint::mitre::Shape> = Vec::new();
        for r in self.ribs.iter().filter(|r| r.line.family != fam) {
            shapes.extend(r.pieces());
        }
        for (_, parts) in &self.out.pieces {
            shapes.extend(parts.iter().filter(|p| p.kind == PartKind::Piece).map(|p| &p.shape));
        }
        ends_of(shapes)
    }

    /// The pieces along one rib's uncrossed stretches (`_along`).
    fn along(
        &mut self,
        rib: &LobeRib<'_>,
        neighbour: &LobeRib<'_>,
        ends: &[End],
        own: &[(f64, f64)],
        (pitch, least): (f64, f64),
    ) -> Result<(), RoofError> {
        let sec = self.c.parts.rules.sec;
        let found = crossings(rib.line.line.a, rib.line.d, ends, sec.w + sec.h);
        let extents: Vec<(f64, f64)> = if rib.line.family == FIRST {
            rib.out.extent.into_iter().collect()
        } else {
            own.to_vec()
        };
        for extent in extents {
            let limit = f64::from(UNCROSSED_PITCHES) * pitch;
            for (a, z, bearing) in uncrossed(extent, &found, limit, rib.line.d, least) {
                let Some(bearing) = bearing.or_else(|| nearest(ends, rib.line.xy(a), rib.line.d, least)) else {
                    self.out.no_bearing += 1;
                    continue;
                };
                let step = py_max(
                    pitch,
                    f64::from(CROSS_CLEAR_WIDTHS) * sec.w / cross2(rib.line.d, bearing).abs(),
                );
                let mut s = a + step;
                while s <= z - step {
                    self.piece(rib, neighbour, rib.line.xy(s), bearing)?;
                    s += step;
                }
            }
        }
        Ok(())
    }

    /// A built cross piece's parts, landed on the lobe's ribs and placed against the keep-outs and the pieces before.
    pub(crate) fn lay(&mut self, frames: &RibFrames) -> Result<(), RoofError> {
        let [clear, pad, land] = classes()?;
        let own = class(LATTICE)?;
        let both = Both(self.c.source, self.kept.as_slice());
        let landing = Landing {
            source: &both,
            classes: &land,
            landed: &self.landed,
        };
        let pads = PadRule {
            source: &both,
            classes: &pad,
            owner: self.c.owner,
            own: &own,
        };
        let reserve = Reserve {
            source: &both,
            classes: &clear,
            least: self.c.parts.rules.coplanar_set,
            tol: self.c.parts.joint.tol,
        };
        let got = rib_parts(&self.c.parts, frames, &landing, &pads, &reserve)?;
        self.out.counts = self.out.counts.plus(got.counts);
        let contact = keepout::Clearance::new(CONTACT, NO_CLEARANCE)?;
        for p in &got.parts {
            let solid = if p.kind.wedge() {
                p.shape.wedge_solid()?
            } else {
                p.shape.block_solid()?
            };
            self.kept.push(KeepOut::inflated(
                self.c.owner.clone(),
                own.clone(),
                &solid,
                contact.clone(),
            )?);
        }
        self.out.pieces.push((frames.rib.index, got.parts));
        Ok(())
    }
}
