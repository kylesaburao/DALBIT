//! A run's boards laid (`seoul_roof_deck_run._run`, design row C7): each fitted board numbered from the run's start, its
//! pieces lifted once off what they meet, the run's lifts evened, each board's top capped under the skin, then its
//! pieces as laid. A board that can't fit is recorded as lost at source ([`LostBoard`], `deck-board-lost`) and not laid;
//! a misfit is laid and listed ([`BoardFact::misfit`]; design row F4: named exceptions by board id).

use geom::{Solid, Vec2, Vec3};
use keepout::{KeepOutClass, KeepOutSource};
use serde::{Deserialize, Serialize};

use crate::deck::board::{BoardFrame, region};
use crate::deck::fit::{Fit, FitCtx, RunFit};
use crate::deck::joints::even;
use crate::deck::lift::{cap, lift, solid_of};
use crate::deck::pieces::{Piece, pieces, shape};
use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::names::rows::board_id;
use crate::rise::LIFT_THIN_MIN;

/// Why a board can't fit.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Lost {
    /// Its lifted region holds nothing.
    LiftEmpties,
    /// The skin over it would thin it under `LIFT_THIN_MIN` of its thickness.
    UnderSkin,
}

/// A board lost at source (`deck-board-lost`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LostBoard {
    /// Its sourceId.
    pub sid: String,
    /// Its plan centre.
    pub centre: Vec2,
    /// Its lift.
    pub lift: f64,
    /// Why.
    pub why: Lost,
}

/// A laid board's facts (`Board`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct BoardFact {
    /// Its sourceId.
    pub sid: String,
    /// Its plan centre.
    pub centre: Vec2,
    /// Its plan length along the run.
    pub length: f64,
    /// S's stray from its plane over its footprint.
    pub sag: f64,
    /// S's sharpest bend over it (per stud).
    pub bend: f64,
    /// Whether it strays past the share or lies over a crease (design row F4).
    pub misfit: bool,
    /// Its frame's normal.
    pub n: Vec3,
    /// Its lift off what it met.
    pub lift: f64,
    /// How far the skin's cap thinned it.
    pub capped: f64,
    /// Its thickness as laid.
    pub t: f64,
}

/// A laid board: its facts and its parts (each a shape and whether it is a wedge).
#[derive(Clone, Debug, PartialEq)]
pub struct LaidBoard {
    /// Its facts.
    pub fact: BoardFact,
    /// Its parts.
    pub parts: Vec<(Shape, bool)>,
}

/// What laying a run counted.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct LayCounts {
    /// Fits with no cover in their window.
    pub empty: u32,
    /// Slivers under `SLICE_MIN` left out.
    pub dropped: u32,
    /// Boards whose window fell back to the two-pass window.
    pub window_two_pass: u32,
}

/// What the lift reads: the keep-outs, the classes a board lifts off and the class it stays under.
pub struct LiftSource<'a, S: KeepOutSource + ?Sized> {
    /// The keep-outs.
    pub source: &'a S,
    /// `structure`, `lattice`, `node`.
    pub over: &'a [KeepOutClass],
    /// `skin-inner`.
    pub under: &'a [KeepOutClass],
}

/// A fitted board before its lift.
struct Placed<'a> {
    sid: String,
    k: usize,
    fit: &'a Fit,
    solids: Vec<Solid>,
}

/// The parts of `region`'s pieces on `fr`, `under` over its plane and `t` thick, and the slivers left out.
fn parts_of(
    fr: &BoardFrame,
    region: &[Vec2],
    under: f64,
    t: f64,
    ctx: &FitCtx<'_>,
) -> Result<(Vec<(Shape, bool)>, u32), RoofError> {
    let got = pieces(region, ctx.rules);
    let parts = got
        .pieces
        .iter()
        .map(|p: &Piece| shape(fr, p, under, t))
        .collect::<Result<Vec<_>, _>>()?;
    Ok((parts, got.dropped))
}

/// The run's boards laid (module doc), with their lost boards and counts.
pub fn lay_boards<S: KeepOutSource + ?Sized>(
    ctx: &FitCtx<'_>,
    run: &RunFit,
    lengths: &[f64],
    src: &LiftSource<'_, S>,
) -> Result<(Vec<LaidBoard>, Vec<LostBoard>, LayCounts), RoofError> {
    let (bay, rules, t) = (ctx.bay, ctx.rules, ctx.sz.t);
    let mut counts = LayCounts::default();
    let mut placed = Vec::new();
    let mut number = 0;
    for (k, f) in run.fits.iter().enumerate() {
        if !f.holds() {
            counts.empty += 1;
            continue;
        }
        number += 1;
        if !f.exact {
            counts.window_two_pass += 1;
        }
        let (parts, _) = parts_of(&f.fr, &f.region, f.under, t, ctx)?;
        let solids = parts
            .iter()
            .map(|(s, w)| solid_of(s, *w))
            .collect::<Result<Vec<_>, _>>()?;
        placed.push(Placed {
            sid: board_id(bay.lobe, bay.pass, bay.index, number),
            k,
            fit: f,
            solids,
        });
    }
    let raw = placed
        .iter()
        .map(|p| lift(&p.solids, p.fit.fr.n, src.source, src.over, rules.pen_tol))
        .collect::<Result<Vec<_>, _>>()?;
    let lifts = even(&raw, rules.joint_tol);
    let (mut laid, mut lost) = (Vec::new(), Vec::new());
    for (p, &up) in placed.iter().zip(&lifts) {
        let f = p.fit;
        let centre = f.fr.o.plan();
        let mut lose = |why| {
            lost.push(LostBoard {
                sid: p.sid.clone(),
                centre,
                lift: up,
                why,
            });
        };
        let (reg, under, thick) = if up > 0.0 {
            let thick = (t - up).max(t * LIFT_THIN_MIN);
            let hs = (f.under + up, f.under + up + thick);
            match region(&f.fr, bay, &run.ends[p.k], hs, f.even, rules) {
                Some((r, _)) => (r, hs.0, thick),
                None => {
                    lose(Lost::LiftEmpties);
                    continue;
                }
            }
        } else {
            (f.region.clone(), f.under, t)
        };
        let (parts, _) = parts_of(&f.fr, &reg, under, thick, ctx)?;
        let solids = parts
            .iter()
            .map(|(s, w)| solid_of(s, *w))
            .collect::<Result<Vec<_>, _>>()?;
        let over = cap(&solids, f.fr.n, src.source, src.under)?;
        if thick - over < t * LIFT_THIN_MIN {
            lose(Lost::UnderSkin);
            continue;
        }
        let (parts, dropped) = if over > 0.0 {
            parts_of(&f.fr, &reg, under, thick - over, ctx)?
        } else {
            parts_of(&f.fr, &reg, under, thick, ctx)?
        };
        counts.dropped += dropped;
        if parts.is_empty() {
            continue;
        }
        laid.push(LaidBoard {
            fact: BoardFact {
                sid: p.sid.clone(),
                centre,
                length: lengths[p.k],
                sag: f.sag,
                bend: f.bend,
                misfit: f.misfit(ctx.sz, rules),
                n: f.fr.n,
                lift: up,
                capped: over,
                t: thick - over,
            },
            parts,
        });
    }
    Ok((laid, lost, counts))
}
