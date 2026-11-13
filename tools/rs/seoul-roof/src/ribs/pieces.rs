//! A rib run's parts (package P14; `Builder.run` from its pieces' ends on, `Builder.fill` and `Builder.emit` in
//! `seoul_roof_ribs_layout.py`, `seoul_roof_ribs_wedge.caps` and `mitre`), over a run's frames:
//!
//! - the pieces: each frame's chord less its stations' draw-backs ([`backed`]), its ends cut where the run's faces
//!   stop them ([`cut_ends`], `ribs::lay::cut_end` on the solids the caller gives: decision 7's real members), an end
//!   drawn back for its fill only when that fill is laid, so an end whose fill the keep-outs leave out stays at its
//!   stop, touching what it landed on;
//! - each end's fill wedge, turned tip down by the turn whose draw-back cut its piece ([`fill_part`]);
//! - the stations' caps, laid in a fixed [`CAP_PASSES`] passes on the pieces as written (design row B4: never a loop
//!   until none is added);
//! - each station's mitre wedge and pads, each pad's way the first `joint::clear::PadClear` finds clear of the
//!   keep-outs and the turn's own parts (row B5).
//!
//! The parts come in `emit`'s order ([`lay_parts`]): the pieces, then the end fills (start, end), the caps by station
//! and the mitres by station. A piece left under `COPLANAR_SET` is not laid, and counted.

use graph::NodeId;
use keepout::{KeepOutClass, KeepOutSource};
use seoul_roofshell::ShellData;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::joint::JointRules;
use crate::joint::bar::Bar;
use crate::joint::clear::PadClear;
use crate::joint::mitre::Shape;
use crate::joint::wedge::{Piece, RunFrame, fill_wedge, live, mitre, piece_shape, station_caps, written};
use crate::names::rows::component;
use crate::ribs::face::Face;
use crate::ribs::lay::{EndStop, NearFn, cut_end, fill_back, fill_turn};
use crate::ribs::reserve::{PlaceCounts, Placed, Reserve};
use crate::ribs::rib::RibRules;
use crate::ribs::stop::Stop;

/// Cap passes over a run's stations (design row B4): the caps laid once per station on the pieces as written, then
/// once more on the capped pieces as written, since rounding a capped piece's centre can move its far end.
pub const CAP_PASSES: usize = 2;

/// What a lattice part is: its Meta component.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
pub enum PartKind {
    /// A rib piece (`C_RIB`), a box.
    Piece,
    /// An end fill, a mitre wedge or a pad (`C_FILL`), a wedge.
    Fill,
    /// A cap (`C_CAP`), a box.
    Cap,
}

impl PartKind {
    /// Its Meta component.
    #[must_use]
    pub const fn component(self) -> &'static str {
        match self {
            Self::Piece => component::RIB,
            Self::Fill => component::RIB_FILL,
            Self::Cap => component::RIB_CAP,
        }
    }

    /// Whether it is laid as a wedge.
    #[must_use]
    pub const fn wedge(self) -> bool {
        matches!(self, Self::Fill)
    }
}

/// One part of a run.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct LatticePart {
    /// What it is.
    pub kind: PartKind,
    /// Its shape (centre, local X and Y, size along X, Z and Y).
    pub shape: Shape,
    /// For a piece, its place in its run, and whether each of its ends (low, high) meets another piece at a station.
    pub piece: Option<(usize, [bool; 2])>,
}

/// What laying a run's parts counted.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct PartCounts {
    /// Pieces left under `COPLANAR_SET` (`N_SHORT`).
    pub short: u32,
    /// Caps laid (`N_CAPS`).
    pub caps: u32,
    /// Poking ends with no room for a cap (`N_NO_CAP`).
    pub no_cap: u32,
    /// Mitre wedges and pads laid (`N_MITRES`).
    pub mitres: u32,
}

impl PartCounts {
    /// The sums of two counts.
    #[must_use]
    pub fn plus(self, o: Self) -> Self {
        Self {
            short: self.short + o.short,
            caps: self.caps + o.caps,
            no_cap: self.no_cap + o.no_cap,
            mitres: self.mitres + o.mitres,
        }
    }
}

/// A run's parts and what they counted.
#[derive(Clone, Debug, PartialEq)]
pub struct RunParts {
    /// The pieces as laid, after their caps (`None` for one left out).
    pub pieces: Vec<Option<Piece>>,
    /// The parts in `emit`'s order.
    pub parts: Vec<LatticePart>,
    /// The counts.
    pub counts: PartCounts,
}

/// What laying parts reads: the shell, the rib's rules and the joints' rules.
#[derive(Clone, Copy)]
pub struct PartCtx<'a> {
    /// The shell.
    pub sh: &'a ShellData,
    /// The rib's rules.
    pub rules: &'a RibRules,
    /// The joints' rules (Kit.Detail's).
    pub joint: &'a JointRules,
}

/// Where a turn's pads must stand clear: the keep-outs of `classes` in `source`, the turn's own parts owned by `owner`
/// as `own`.
pub struct PadRule<'a, S: KeepOutSource + ?Sized> {
    /// The keep-outs placed before this element.
    pub source: &'a S,
    /// The classes a pad clears there.
    pub classes: &'a [KeepOutClass],
    /// The element.
    pub owner: &'a NodeId,
    /// The class of the element's own parts.
    pub own: &'a KeepOutClass,
}

/// Each frame's piece less its stations' draw-backs (`Builder.run`'s pieces before their ends).
#[must_use]
pub fn backed(frames: &[RunFrame], backs: &[(f64, f64)]) -> Vec<Option<Piece>> {
    let mut pieces: Vec<Option<Piece>> = frames
        .iter()
        .map(|f| {
            Some(Piece {
                f: *f,
                lo: 0.0,
                hi: f.length,
            })
        })
        .collect();
    for (k, &(b0, b1)) in backs.iter().enumerate() {
        if let Some(p) = pieces.get_mut(k).and_then(Option::as_mut) {
            p.hi -= b0;
        }
        if let Some(p) = pieces.get_mut(k + 1).and_then(Option::as_mut) {
            p.lo = b1;
        }
    }
    pieces
}

/// The run's ends cut at its faces (start, then end), each on its face and the solids `near` gives
/// (`ribs::lay::cut_end`), drawn back for its fill only when `reserve` lays that fill ([`laid_back`]); each end's
/// stop and whether it is the high end.
pub fn cut_ends<S: KeepOutSource + ?Sized>(
    c: &PartCtx<'_>,
    pieces: &mut [Option<Piece>],
    faces: &[Option<Face>; 2],
    near: &NearFn<'_>,
    reserve: &Reserve<'_, S>,
) -> Result<Vec<(EndStop, bool)>, RoofError> {
    let back = |f: &RunFrame, stop: &Stop, high: bool| laid_back(c, reserve, f, stop, high);
    let mut out = Vec::new();
    for (face, high) in faces.iter().zip([false, true]) {
        if let Some(face) = face
            && let Some(stop) = cut_end(c.rules, &back, pieces, face, high, near)?
        {
            out.push((stop, high));
        }
    }
    Ok(out)
}

/// The draw-back of the fill at `stop` on frame `f` ([`fill_back`]) when `reserve` lays that fill ([`fill_part`],
/// placed whole or cut), else 0: the fill's fate is decided before its piece's end is cut, and placing it again in
/// `emit`'s order gives the same fate (`reserve` holds nothing of this run).
pub fn laid_back<S: KeepOutSource + ?Sized>(
    c: &PartCtx<'_>,
    reserve: &Reserve<'_, S>,
    f: &RunFrame,
    stop: &Stop,
    high: bool,
) -> Result<f64, RoofError> {
    let part = fill(fill_part(c, f, stop, high)?);
    if reserve.place(&part, &mut PlaceCounts::default())? == Placed::Out {
        return Ok(0.0);
    }
    fill_back(c.sh, c.rules, f, stop, high)
}

/// The fill wedge at an end's stop on frame `f` (`Builder.fill`): `seoul_roof_ribs_wedge.wedge`, turned tip down by
/// [`fill_turn`], the turn whose draw-back cut the piece.
pub fn fill_part(c: &PartCtx<'_>, f: &RunFrame, stop: &Stop, high: bool) -> Result<Shape, RoofError> {
    let part = fill_wedge(f, c.rules.sec, &stop.fill_stop(), high);
    let Some(turn) = fill_turn(c.sh, c.rules, f, stop, high)? else {
        return Ok(part);
    };
    let ey = if stop.across {
        part.ey
    } else {
        turn.up2() * if stop.far > 0.0 { 1.0 } else { -1.0 }
    };
    Ok(Shape {
        c: turn.centre(stop.fill),
        ex: ey.cross(turn.along2() * -1.0),
        ey,
        size: part.size,
    })
}

/// The bar a shape is written as.
fn as_written(s: &Shape) -> crate::joint::Result<Bar> {
    written(s)
}

/// A run's parts from its frames, its pieces after their ends were cut (`full`) and the ends' stops (module doc), each
/// pad's way chosen by `pads`. An end's fill stands on its piece's frame even where the other end then left that piece
/// out.
pub fn lay_parts<S: KeepOutSource + ?Sized>(
    c: &PartCtx<'_>,
    frames: &[RunFrame],
    full: &[Option<Piece>],
    ends: &[(EndStop, bool)],
    pads: &PadRule<'_, S>,
) -> Result<RunParts, RoofError> {
    let sec = c.rules.sec;
    let mut extras = Vec::new();
    for (end, high) in ends {
        if end.stop.fill > c.rules.coplanar_set {
            let f = frames.get(end.piece).ok_or(RoofError::Rib("an end stop on no piece"))?;
            extras.push(fill(fill_part(c, f, &end.stop, *high)?));
        }
    }
    let mut pieces = full.to_vec();
    let stations = pieces.len().saturating_sub(1);
    let mut held: Vec<Vec<Shape>> = vec![Vec::new(); stations];
    let mut no_room = vec![0usize; stations];
    for _ in 0..CAP_PASSES {
        for k in 0..stations {
            let turn = station_caps(pieces[k], pieces[k + 1], sec, c.joint, as_written)?;
            (pieces[k], pieces[k + 1]) = turn.pieces;
            held[k].extend(turn.caps);
            no_room[k] = turn.no_room;
        }
    }
    let mut counts = PartCounts::default();
    for caps in &held {
        for cap in caps {
            extras.push(LatticePart {
                kind: PartKind::Cap,
                shape: *cap,
                piece: None,
            });
            counts.caps += 1;
        }
    }
    counts.no_cap = u32::try_from(no_room.iter().sum::<usize>()).unwrap_or(u32::MAX);
    for k in 0..stations {
        let laid = turn_closers(c, (full[k], full[k + 1]), (pieces[k], pieces[k + 1]), &held[k], pads)?;
        counts.mitres += u32::try_from(laid.len()).unwrap_or(u32::MAX);
        extras.extend(laid.into_iter().map(fill));
    }
    let mut parts = Vec::with_capacity(pieces.len() + extras.len());
    for (k, pc) in pieces.iter().enumerate() {
        let Some(pc) = pc else { continue };
        if pc.hi - pc.lo < c.rules.coplanar_set {
            counts.short += 1;
            continue;
        }
        let least = c.rules.coplanar_set;
        let station = |j: Option<usize>| {
            j.and_then(|j| pieces.get(j))
                .is_some_and(|p| p.is_some_and(|p| p.hi - p.lo >= least))
        };
        parts.push(LatticePart {
            kind: PartKind::Piece,
            shape: piece_shape(pc, sec),
            piece: Some((k, [station(k.checked_sub(1)), station(Some(k + 1))])),
        });
    }
    parts.extend(extras);
    Ok(RunParts { pieces, parts, counts })
}

/// A fill wedge as a part.
fn fill(shape: Shape) -> LatticePart {
    LatticePart {
        kind: PartKind::Fill,
        shape,
        piece: None,
    }
}

/// One station's mitre wedge and pads (`seoul_roof_ribs_wedge.mitre`): shaped on the `full` pieces, the gate's points
/// found on the `built` ones with the turn's caps, each pad's way the first clear of `pads` and the turn's own parts.
fn turn_closers<S: KeepOutSource + ?Sized>(
    c: &PartCtx<'_>,
    full: (Option<Piece>, Option<Piece>),
    built: (Option<Piece>, Option<Piece>),
    held: &[Shape],
    pads: &PadRule<'_, S>,
) -> Result<Vec<Shape>, RoofError> {
    let sec = c.rules.sec;
    if !live(full.0.as_ref(), full.1.as_ref(), c.joint) || !live(built.0.as_ref(), built.1.as_ref(), c.joint) {
        return Ok(Vec::new());
    }
    let mut own = Vec::with_capacity(2 + held.len());
    for p in [built.0, built.1].into_iter().flatten() {
        own.push(written(&piece_shape(&p, sec))?);
    }
    for cap in held {
        own.push(written(cap)?);
    }
    let chooser = PadClear::new(
        pads.source,
        pads.classes,
        c.joint.tol,
        pads.owner.clone(),
        pads.own.clone(),
        &own,
    )?;
    Ok(mitre(full, built, held, sec, c.joint, as_written, |cands, laid| {
        chooser.choose(cands, laid)
    })?)
}
