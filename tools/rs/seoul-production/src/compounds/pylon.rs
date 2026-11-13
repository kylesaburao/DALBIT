//! The pylon (`seoul_production_compounds.py:734-882`): the columns with base plates, bolts and collars, the
//! horizontals and diagonals, the cap cut round the climbing line with brass lines, the cable tray with clamps, the
//! array hanger and suspension with the shackle, the landings (cut round the climbing line, grating and kick plates)
//! and their guards (the top rail, posts clear of the ladder's opening and mid rails).

use std::collections::BTreeSet;

use geom::Vec2;
use geom::Vec3;
use geom::pymath::dist_312;
use geom::pymath::{degrees, pyround};
use seoul_core::facts::peers::{RigBar, RigBox};
use seoul_core::rows::{Ref, Shape};

use crate::compounds::detail::{
    BASE_PLATE, BOLT, CAP_BRASS, COLLAR, EPS, GRATING, GUARD_MID_AT, GUARD_POST, KICK, Mat, QUARTER, SHACKLE_D,
    TRAY_CLAMP, part,
};
use crate::compounds::ladder::{Climb, ladder_hole};
use crate::compounds::pieces::{EdgeLine, edge_lines, pieces};
use crate::compounds::plan::{Rect, Turn, bottom, frame, split, stations, top};
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{Local, Look, Writer};
use crate::error::{ProductionError, Result};

/// The places `_column` rounds a horizontal's end height to, to find a column's nodes.
const NODE_DIGITS: i32 = 6;
/// The signs of a bolt grid's corners.
const PAIR: [f64; 2] = [-1.0, 1.0];

/// `_column`: the column, its base plate with four bolts, a collar at each horizontal's node.
fn column(w: &mut Writer, c: &CompoundParts, col: &RigBar, floor: f64, model: &Ref) -> Result<()> {
    w.beam(col, None, Mat::Structural, model, c.yaw)?;
    let (x, y) = (col.a.x, col.a.y);
    let f = Turn::new(x, y, c.yaw);
    let [plate_share, plate_t] = BASE_PLATE;
    let side = col.w * plate_share;
    let at = Local::at(f, 0.0, 0.0, floor + plate_t / 2.0);
    let plate = Look::detail(&col.id, part::PLATE, Mat::Structural, false);
    w.local(plate, model, Shape::Box, at, Vec3::new(side, side, plate_t))?;
    let [bolt_d, bolt_h, inset] = BOLT;
    let off = side / 2.0 - inset;
    for su in PAIR {
        for sv in PAIR {
            let at = Local::at(f, su * off, sv * off, floor + plate_t + bolt_h / 2.0).pitched(QUARTER);
            let bolt = Look::detail(&col.id, part::BOLT, Mat::Steel, true);
            w.local(bolt, model, Shape::Cyl, at, Vec3::new(bolt_h, bolt_d, bolt_d))?;
        }
    }
    let at_col = Vec2::new(x, y);
    let mut nodes: BTreeSet<i64> = BTreeSet::new();
    let mut heights: Vec<f64> = Vec::new();
    for m in &c.pylon.horizontals {
        for e in [m.a, m.b] {
            if dist_312(Vec2::new(e.x, e.y), at_col) <= col.w / 2.0 {
                let z = pyround(e.z, NODE_DIGITS);
                if nodes.insert(z.to_bits() as i64) {
                    heights.push(z);
                }
            }
        }
    }
    heights.sort_by(f64::total_cmp);
    let [proud, collar_h] = COLLAR;
    let sleeve = col.w + 2.0 * proud;
    for z in heights {
        let at = Local::at(f, 0.0, 0.0, z.max(floor + collar_h / 2.0));
        let collar = Look::detail(&col.id, part::COLLAR, Mat::Structural, true);
        w.local(collar, model, Shape::Box, at, Vec3::new(sleeve, sleeve, collar_h))?;
    }
    Ok(())
}

/// `_tray`: the cable tray with clamps at most `TRAY_CLAMP`'s pitch apart.
fn tray(w: &mut Writer, t: &RigBox, model: &Ref) -> Result<()> {
    w.part(
        Look::of(&t.id, Mat::Technical),
        model,
        Shape::Box,
        t.c,
        t.s,
        [t.yaw, 0.0],
    )?;
    let [proud, clamp_h, most] = TRAY_CLAMP;
    let (lo, hi) = (bottom(t) + clamp_h / 2.0, top(t) - clamp_h / 2.0);
    for z in stations(lo, hi, most) {
        let size = Vec3::new(t.s.x + 2.0 * proud, t.s.y + 2.0 * proud, clamp_h);
        let clamp = Look::detail(&t.id, part::CLAMP, Mat::Structural, true);
        w.local(clamp, model, Shape::Box, Local::at(frame(t), 0.0, 0.0, z), size)?;
    }
    Ok(())
}

/// `_landing`: the deck cut round the ladder's opening, grating bars and kick plates.
fn landing(w: &mut Writer, deck: &RigBox, hole: Option<Rect>, model: &Ref) -> Result<()> {
    pieces(w, deck, hole, Mat::Steel, model)?;
    let (f, deck_top) = (frame(deck), top(deck));
    let [bar_w, pitch, proud] = GRATING;
    for [cu, cv, su, sv] in split(deck, hole) {
        for v in stations(cv - sv / 2.0 + pitch / 2.0, cv + sv / 2.0 - pitch / 2.0, pitch) {
            let at = Local::at(f, cu, v, deck_top + proud / 2.0);
            let bar = Look::detail(&deck.id, part::GRATING, Mat::Fence, true);
            w.local(bar, model, Shape::Box, at, Vec3::new(su, bar_w, proud))?;
        }
    }
    let kick = EdgeLine {
        id: &deck.id,
        detail: part::KICK,
        mat: Mat::Steel,
        size: KICK,
        z_base: deck_top,
    };
    edge_lines(w, deck, hole, kick, model)
}

/// `_guard_deck`: the landing a guard stands on, the highest whose top is at or below the rail.
fn guard_deck(platforms: &[RigBox], g: &RigBar) -> Option<usize> {
    let mut best: Option<usize> = None;
    for (i, d) in platforms.iter().enumerate() {
        if top(d) <= g.a.z + EPS && best.is_none_or(|b| top(d) > top(&platforms[b])) {
            best = Some(i);
        }
    }
    best
}

/// `_in_opening`: whether a square post (half side `half`) at deck-local (u, v) stands in the hole, or past the deck's
/// edge in front of it where the hole meets that edge.
fn in_opening(deck: &RigBox, hole: Option<Rect>, u: f64, v: f64, half: f64) -> bool {
    let Some([h0, h1, h2, h3]) = hole else {
        return false;
    };
    let (hu, hv) = (deck.s.x / 2.0, deck.s.y / 2.0);
    let u0 = if h0 <= -hu + EPS { f64::NEG_INFINITY } else { h0 };
    let u1 = if h1 >= hu - EPS { f64::INFINITY } else { h1 };
    let v0 = if h2 <= -hv + EPS { f64::NEG_INFINITY } else { h2 };
    let v1 = if h3 >= hv - EPS { f64::INFINITY } else { h3 };
    u0 < u + half && u - half < u1 && v0 < v + half && v - half < v1
}

/// `_guard`: the archive's top rail, posts where the deck is under them and clear of the ladder's opening, and a mid
/// rail between neighbouring posts.
fn guard(w: &mut Writer, g: &RigBar, deck: &RigBox, hole: Option<Rect>, model: &Ref) -> Result<()> {
    let deck_top = top(deck);
    w.member(Look::of(&g.id, Mat::Fence), model, Shape::Box, g.a, g.b, g.w, g.h)?;
    let length = dist_312(Vec2::new(g.a.x, g.a.y), Vec2::new(g.b.x, g.b.y));
    let f = Turn::new(g.a.x, g.a.y, degrees((g.b.y - g.a.y).atan2(g.b.x - g.a.x)));
    let [post_w, pitch] = GUARD_POST;
    let rail = g.a.z - g.h / 2.0;
    let mut posts = Vec::new();
    for s in stations(post_w / 2.0, length - post_w / 2.0, pitch) {
        let (u, v) = frame(deck).to_local(f.to_plan(s, 0.0));
        if in_opening(deck, hole, u, v, post_w / 2.0) {
            continue;
        }
        posts.push(s);
        let at = Local::at(f, s, 0.0, (deck_top + rail) / 2.0);
        let post = Look::detail(&g.id, part::POST, Mat::Fence, false);
        w.local(post, model, Shape::Box, at, Vec3::new(post_w, post_w, rail - deck_top))?;
    }
    let mid_z = deck_top + (rail - deck_top) * GUARD_MID_AT;
    for pair in posts.windows(2) {
        let (a, b) = (pair[0], pair[1]);
        if b - a > pitch + EPS {
            continue;
        }
        let (pa, pb) = (f.to_plan(a, 0.0), f.to_plan(b, 0.0));
        let look = Look::detail(&g.id, part::RAIL, Mat::Fence, false);
        let (ea, eb) = (Vec3::new(pa.0, pa.1, mid_z), Vec3::new(pb.0, pb.1, mid_z));
        w.member(look, model, Shape::Box, ea, eb, g.w, g.h)?;
    }
    Ok(())
}

/// `_pylon`: every member and its detail, in the Python's order.
pub fn pylon(w: &mut Writer, c: &CompoundParts, climb: &Climb, model: &Ref) -> Result<()> {
    let p = &c.pylon;
    let floor = top(&c.plinth);
    for col in &p.columns {
        column(w, c, col, floor, model)?;
    }
    for m in p.horizontals.iter().chain(&p.diagonals) {
        w.member(Look::of(&m.id, Mat::Structural), model, Shape::Box, m.a, m.b, m.w, m.h)?;
    }
    let cap_hole = ladder_hole(climb, &p.cap);
    pieces(w, &p.cap, cap_hole, Mat::Steel, model)?;
    let brass = EdgeLine {
        id: &p.cap.id,
        detail: part::BRASS,
        mat: Mat::Bronze,
        size: CAP_BRASS,
        z_base: top(&p.cap),
    };
    edge_lines(w, &p.cap, cap_hole, brass, model)?;
    tray(w, &p.tray, model)?;
    let array = &p.array;
    w.beam(&array.hanger, None, Mat::Structural, model, c.yaw)?;
    w.beam(&array.suspension, None, Mat::Steel, model, c.yaw)?;
    let s = &array.suspension;
    let shackle_at = if s.b.z > s.a.z { s.b } else { s.a };
    let shackle = Look::detail(&s.id, part::SHACKLE, Mat::Steel, true);
    let d = Vec3::new(SHACKLE_D, SHACKLE_D, SHACKLE_D);
    w.part(shackle, model, Shape::Box, shackle_at, d, [0.0, 0.0])?;
    let holes: Vec<Option<Rect>> = p.platforms.iter().map(|deck| ladder_hole(climb, deck)).collect();
    for (deck, hole) in p.platforms.iter().zip(&holes) {
        landing(w, deck, *hole, model)?;
    }
    for g in &p.guards {
        let i = guard_deck(&p.platforms, g).ok_or_else(|| {
            ProductionError::Name(format!(
                "seoul_production_compounds: guard {} stands over no landing",
                g.id
            ))
        })?;
        guard(w, g, &p.platforms[i], holes[i], model)?;
    }
    Ok(())
}
