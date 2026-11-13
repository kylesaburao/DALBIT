//! The ladder and its climbing line (`seoul_production_compounds.py:789-931`): [`climb`] (the archive ladder's line,
//! its climbing side into the pylon and its house rungs at the archive's pitch up to the cap's top), the openings it
//! cuts in the cap and the landings ([`ladder_hole`]), and the ladder's rows: the archive's stiles and rungs one for one
//! (`ladder_rows`), then house stiles to the handhold and house rungs, each with its own house id.

use geom::Vec3;
use geom::pymath::hypot_312;
use seoul_core::facts::peers::{RigBar, RigBox};
use seoul_core::rows::{Ref, Shape};
use serde::{Deserialize, Serialize};

use crate::compounds::detail::{CLIMB_ROOM_SHARE, EPS, LADDER_CLEAR, LADDER_HANDHOLD_SHARE, LADDER_RUNG_D, Mat};
use crate::compounds::plan::{Rect, hole_in, top};
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{Look, Writer};
use crate::error::{ProductionError, Result};

/// The house values the compounds read from Plan (`context_plan.P`): a standing avatar's height and the house's guard
/// height.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct HouseValues {
    /// `AVATAR_H`.
    pub avatar_h: f64,
    /// `BALUSTRADE_H` (`WELL_GUARD_H`).
    pub balustrade_h: f64,
}

/// The Plan keys of [`HouseValues`].
pub const AVATAR_H: &str = "AVATAR_H";
/// `BALUSTRADE_H`.
pub const BALUSTRADE_H: &str = "BALUSTRADE_H";

impl HouseValues {
    /// `CLIMB_ROOM`: the climbing line's depth inward from the ladder's inner face.
    #[must_use]
    pub fn climb_room(self) -> f64 {
        self.avatar_h * CLIMB_ROOM_SHARE
    }

    /// `LADDER_HANDHOLD`: the stiles' reach above the top surface.
    #[must_use]
    pub fn handhold(self) -> f64 {
        self.avatar_h * LADDER_HANDHOLD_SHARE
    }
}

/// The climbing line in plan (`Climb`): `mid` the ladder's centre-line point between its stiles, `across` its unit
/// width (stile 0 to 1), `inward` its unit normal into the pylon; `half` to each stile's outer face, `face` to its inner
/// and back faces; `z0` the plinth top, `top` the cap's top, `reach` the stiles' top; `pitch` the archive's rung pitch;
/// `rungs` the house rungs' ends above the archive's top rung; `room` the climbing line's depth.
#[derive(Clone, Debug, PartialEq)]
pub struct Climb {
    /// The centre-line point.
    pub mid: (f64, f64),
    /// The unit width.
    pub across: (f64, f64),
    /// The unit normal inward.
    pub inward: (f64, f64),
    /// To each stile's outer face.
    pub half: f64,
    /// To the inner and back faces.
    pub face: f64,
    /// The plinth top.
    pub z0: f64,
    /// The cap's top.
    pub top: f64,
    /// The stiles' top.
    pub reach: f64,
    /// The rung pitch.
    pub pitch: f64,
    /// The house rungs' ends.
    pub rungs: Vec<(Vec3, Vec3)>,
    /// `CLIMB_ROOM`.
    pub room: f64,
}

/// `_climb`.
pub fn climb(c: &CompoundParts, house: HouseValues) -> Result<Climb> {
    let p = &c.pylon;
    let (stiles, rungs) = (&p.ladder.stiles, &p.ladder.rungs);
    let [a, b] = stiles.as_slice() else {
        return Err(ladder_error(c, stiles.len(), rungs.len()));
    };
    if rungs.len() < 2 {
        return Err(ladder_error(c, stiles.len(), rungs.len()));
    }
    let (wx, wy) = (b.a.x - a.a.x, b.a.y - a.a.y);
    let wl = hypot_312(wx, wy);
    let (wx, wy) = (wx / wl, wy / wl);
    let mid = ((a.a.x + b.a.x) / 2.0, (a.a.y + b.a.y) / 2.0);
    let (mut nx, mut ny) = (-wy, wx);
    if nx * (p.cap.c.x - mid.0) + ny * (p.cap.c.y - mid.1) < 0.0 {
        (nx, ny) = (-nx, -ny);
    }
    let mut sorted: Vec<&RigBar> = rungs.iter().collect();
    sorted.sort_by(|x, y| x.a.z.total_cmp(&y.a.z));
    let (first, last) = (sorted[0], sorted[sorted.len() - 1]);
    // At least two rungs, so the count is positive and small.
    #[allow(clippy::cast_precision_loss)]
    let pitch = (last.a.z - first.a.z) / (sorted.len() - 1) as f64;
    let cap_top = top(&p.cap);
    let count = ((cap_top - last.a.z) / pitch + EPS).floor();
    // A rung count up a pylon: small and non-negative.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let extra = (1..=count.max(0.0) as u32)
        .map(|k| {
            let up = f64::from(k) * pitch;
            (
                Vec3::new(last.a.x, last.a.y, last.a.z + up),
                Vec3::new(last.b.x, last.b.y, last.b.z + up),
            )
        })
        .collect();
    Ok(Climb {
        mid,
        across: (wx, wy),
        inward: (nx, ny),
        half: wl / 2.0 + a.w.max(b.w) / 2.0,
        face: (a.h / 2.0).max(b.h / 2.0).max(first.w / 2.0),
        z0: top(&c.plinth),
        top: cap_top,
        reach: cap_top + house.handhold(),
        pitch,
        rungs: extra,
        room: house.climb_room(),
    })
}

/// The ladder's raise.
fn ladder_error(c: &CompoundParts, stiles: usize, rungs: usize) -> ProductionError {
    ProductionError::Name(format!(
        "seoul_production_compounds: compound {}'s ladder needs 2 stiles and 2 rungs, has {stiles} and {rungs}",
        c.index
    ))
}

/// `_ladder_hole`: the deck's local opening round the climbing line; `None` when the ladder misses the deck.
#[must_use]
pub fn ladder_hole(climb: &Climb, deck: &RigBox) -> Option<Rect> {
    if !(climb.z0 < deck.c.z && deck.c.z < climb.reach) {
        return None;
    }
    let ((wx, wy), (nx, ny)) = (climb.across, climb.inward);
    let side = climb.half + LADDER_CLEAR;
    let mut pts = Vec::with_capacity(4);
    for s in [-side, side] {
        for n in [-(climb.face + LADDER_CLEAR), climb.face + climb.room + LADDER_CLEAR] {
            pts.push((climb.mid.0 + wx * s + nx * n, climb.mid.1 + wy * s + ny * n));
        }
    }
    hole_in(deck, &pts)
}

/// A stile: its ends' centre-line points and its section, `w` along the ladder's width.
struct Stile {
    a: Vec3,
    b: Vec3,
    w: f64,
    h: f64,
}

/// `ladder_rows`: two stiles (a plumb one a box turned across the ladder) and one cylinder rung per rung pair, each
/// under its id.
fn ladder_rows(
    w: &mut Writer,
    stiles: [(&str, Stile); 2],
    rungs: &[(&str, Vec3, Vec3)],
    rung_d: f64,
    model: &Ref,
) -> Result<()> {
    let (sa, sb) = (&stiles[0].1, &stiles[1].1);
    let across = geom::pymath::degrees((sb.a.y - sa.a.y).atan2(sb.a.x - sa.a.x));
    for (id, s) in &stiles {
        let look = Look::of(id, Mat::Steel);
        if hypot_312(s.b.x - s.a.x, s.b.y - s.a.y) <= EPS {
            let c = Vec3::new((s.a.x + s.b.x) / 2.0, (s.a.y + s.b.y) / 2.0, (s.a.z + s.b.z) / 2.0);
            let size = Vec3::new(s.w, s.h, (s.b.z - s.a.z).abs());
            w.part(look, model, Shape::Box, c, size, [across, 0.0])?;
        } else {
            w.member(look, model, Shape::Box, s.a, s.b, s.w, s.h)?;
        }
    }
    for (id, a, b) in rungs {
        w.member(Look::of(id, Mat::Steel), model, Shape::Cyl, *a, *b, rung_d, rung_d)?;
    }
    Ok(())
}

/// `_ladder`: the archive's ladder one for one, then its extension: house stiles from each archive stile's top to
/// the reach and house rungs at the climb's, each with its own house id in its parent's group and role.
pub fn ladder(w: &mut Writer, c: &CompoundParts, climb: &Climb, model: &Ref) -> Result<()> {
    let p = &c.pylon;
    let rung_d = p.ladder.rungs.first().map_or(LADDER_RUNG_D, |r| r.w);
    let [a, b] = p.ladder.stiles.as_slice() else {
        return Err(ladder_error(c, p.ladder.stiles.len(), p.ladder.rungs.len()));
    };
    let stile = |s: &RigBar| Stile {
        a: s.a,
        b: s.b,
        w: s.w,
        h: s.h,
    };
    let rungs: Vec<(&str, Vec3, Vec3)> = p.ladder.rungs.iter().map(|r| (r.id.as_str(), r.a, r.b)).collect();
    ladder_rows(w, [(&a.id, stile(a)), (&b.id, stile(b))], &rungs, rung_d, model)?;
    let tops: Vec<Vec3> = [a, b].iter().map(|s| if s.b.z > s.a.z { s.b } else { s.a }).collect();
    if tops.iter().any(|q| q.z >= climb.reach - EPS) {
        return Err(ProductionError::Name(format!(
            "seoul_production_compounds: compound {}'s stiles already stand past their reach {:.3}: the extension \
             expects them short of the cap's top",
            c.index, climb.reach
        )));
    }
    let ids_a = w.house_id(&a.id)?;
    let ids_b = w.house_id(&b.id)?;
    let rung_parent = &p.ladder.rungs[0].id;
    let mut rung_ids = Vec::with_capacity(climb.rungs.len());
    for _ in &climb.rungs {
        rung_ids.push(w.house_id(rung_parent)?);
    }
    let ext = |q: Vec3, s: &RigBar| Stile {
        a: q,
        b: Vec3::new(q.x, q.y, climb.reach),
        w: s.w,
        h: s.h,
    };
    let house_rungs: Vec<(&str, Vec3, Vec3)> = rung_ids
        .iter()
        .zip(&climb.rungs)
        .map(|(id, (ra, rb))| (id.as_str(), *ra, *rb))
        .collect();
    ladder_rows(
        w,
        [(&ids_a, ext(tops[0], a)), (&ids_b, ext(tops[1], b))],
        &house_rungs,
        rung_d,
        model,
    )
}
