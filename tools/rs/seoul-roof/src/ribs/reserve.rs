//! A lattice part placed against what was reserved before it (design row B1, decision 8's reservation order: the
//! members' `structure`, the `hub`, the `node` plates, then the `lattice` parts of the ribs before it), by construction
//! and once, never fitted in rounds:
//!
//! - a piece or a cap is cut along its run (`keepout::clear_linear`): of the stretches left it keeps the one holding
//!   its station end (its low end, else its high end), else the longest; one under `COPLANAR_SET` is not laid;
//! - a fill wedge (an end fill, a mitre or a pad) that meets a keep-out keeps its right angle and its leg across, its
//!   along leg (local Z, `seoul_roof_ribs_resolve.fill_length`'s) cut at its first contact: the first stretch the
//!   wedge's box along that leg loses to a keep-out, from its full face (`clear_linear` on the box, so the fill kept
//!   lies inside a box that clears); one left under `COPLANAR_SET` is not laid.
//!
//! Contact within Kit.Detail's `JOINT_TOL` is touching, not a clash (the `CONTACT` rows of `names::keepout`).

use geom::solid::Block;
use geom::{Frame, Mat3, Solid, Vec3};
use keepout::{KeepOutClass, KeepOutSource, clear_linear, first_clear};
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::ribs::pieces::LatticePart;
use crate::ribs::reads::geom_err;

/// What placing a part against the keep-outs did.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Placed {
    /// It meets none: laid whole.
    Whole(LatticePart),
    /// It was cut: laid shorter.
    Cut(LatticePart),
    /// Nothing of it at least `COPLANAR_SET` long clears: not laid.
    Out,
}

/// What placing a run's parts counted.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PlaceCounts {
    /// Pieces and caps cut shorter.
    pub cut_pieces: u32,
    /// Pieces and caps not laid.
    pub out_pieces: u32,
    /// Pieces whose cut left more than one stretch.
    pub split: u32,
    /// Pieces whose cut took a station end.
    pub station_cut: u32,
    /// Fills cut shorter.
    pub cut_fills: u32,
    /// Fills not laid.
    pub out_fills: u32,
}

impl PlaceCounts {
    /// The sums of two counts.
    #[must_use]
    pub fn plus(self, o: Self) -> Self {
        Self {
            cut_pieces: self.cut_pieces + o.cut_pieces,
            out_pieces: self.out_pieces + o.out_pieces,
            split: self.split + o.split,
            station_cut: self.station_cut + o.station_cut,
            cut_fills: self.cut_fills + o.cut_fills,
            out_fills: self.out_fills + o.out_fills,
        }
    }
}

/// What a part must clear: the keep-outs of `classes` in `source`, the least length kept and the touching tolerance.
pub struct Reserve<'a, S: KeepOutSource + ?Sized> {
    /// The keep-outs reserved before the part.
    pub source: &'a S,
    /// The classes it clears.
    pub classes: &'a [KeepOutClass],
    /// Kit.Detail's `COPLANAR_SET`: the least length laid.
    pub least: f64,
    /// Kit.Detail's `JOINT_TOL`: contact within it touches.
    pub tol: f64,
}

/// The block a box shape lies in.
fn block(s: &Shape) -> Result<Block, RoofError> {
    match s.block_solid()? {
        Solid::Block(b) => Ok(b),
        _ => Err(RoofError::Rib("a box part that isn't a block")),
    }
}

impl<S: KeepOutSource + ?Sized> Reserve<'_, S> {
    /// The part placed (module doc), its counts added to `n`.
    pub fn place(&self, part: &LatticePart, n: &mut PlaceCounts) -> Result<Placed, RoofError> {
        if part.kind.wedge() {
            self.place_fill(part, n)
        } else {
            self.place_box(part, n)
        }
    }

    fn place_box(&self, part: &LatticePart, n: &mut PlaceCounts) -> Result<Placed, RoofError> {
        let b = block(&part.shape)?;
        let got = clear_linear(&b, self.source, self.classes, self.least, self.tol)?;
        if got.cut.removed.is_empty() {
            return Ok(Placed::Whole(*part));
        }
        let half = b.size().x / 2.0;
        let kept = &got.cut.kept;
        if kept.len() > 1 {
            n.split += 1;
        }
        let [low, high] = part.piece.map_or([false, false], |(_, s)| s);
        let holds_low = |p: &&geom::cut::Piece| p.from <= -half;
        let holds_high = |p: &&geom::cut::Piece| p.to >= half;
        if (low && !kept.iter().any(|p| holds_low(&p))) || (high && !kept.iter().any(|p| holds_high(&p))) {
            n.station_cut += 1;
        }
        let pick = if low { kept.iter().find(holds_low) } else { None }
            .or_else(|| if high { kept.iter().find(holds_high) } else { None })
            .or_else(|| {
                kept.iter().fold(None, |best: Option<&geom::cut::Piece>, p| match best {
                    Some(q) if q.to - q.from >= p.to - p.from => Some(q),
                    _ => Some(p),
                })
            });
        let Some(pick) = pick else {
            n.out_pieces += 1;
            return Ok(Placed::Out);
        };
        n.cut_pieces += 1;
        let s = pick.block.size();
        Ok(Placed::Cut(LatticePart {
            shape: Shape {
                c: pick.block.frame().position,
                size: [s.x, s.y, s.z],
                ..part.shape
            },
            ..*part
        }))
    }

    fn place_fill(&self, part: &LatticePart, n: &mut PlaceCounts) -> Result<Placed, RoofError> {
        let s = part.shape;
        if first_clear(&[s.wedge_solid()?], self.source, self.classes, self.tol)?.is_some() {
            return Ok(Placed::Whole(*part));
        }
        let ez = s.ex.cross(s.ey);
        let [thick, along, leg] = s.size;
        let u = ez * -1.0;
        let leg_box = Block::new(
            Frame {
                position: s.c,
                rotation: Mat3::from_columns(u, s.ey.cross(u), s.ey),
            },
            Vec3::new(along, thick, leg),
        )
        .map_err(geom_err)?;
        let got = clear_linear(&leg_box, self.source, self.classes, self.least, self.tol)?;
        let first = got.cut.removed.first().map_or(along, |r| r.0 + along / 2.0);
        let length = if first < along { first } else { along };
        if length < self.least {
            n.out_fills += 1;
            return Ok(Placed::Out);
        }
        n.cut_fills += 1;
        Ok(Placed::Cut(LatticePart {
            shape: Shape {
                c: s.c + ez * ((along - length) / 2.0),
                size: [thick, length, leg],
                ..s
            },
            ..*part
        }))
    }
}
