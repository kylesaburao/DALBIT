//! `lift_fit` (`seoul_below_slots.py:144-232`) in the plan frame: the service lift's B1 lobby in front of its shaft's
//! door, deepened from [`LOBBY`] a [`STEP`] at a time until it is clear, and the shortest straight passage from it to
//! its gallery's wall (`_passage_from` out of the far side or a long side at its far end, else `_passage_beside`
//! back along a long side past the shaft). The Python worked in the archive's frame; a plan angle is the archive's
//! plus [`PLAN_FROM_ARCHIVE`], so its lobby's yaw 0 is the Room record's -90 and its `door_yaw` 90 x door_x is the
//! plan's door direction.

use geom::Milli;
use seoul_core::frames::PLAN_FROM_ARCHIVE;

use crate::error::{Result, rule};
use crate::geo::{Blocker, P, add, at, clear, dirv, grow, mid, project, rect_poly};
use crate::keep::{Gallery, Walls};
use crate::place::{At, LiftFit, Lobby, Passage};
use crate::rule::LOBBY;
use crate::shell::record::Side;

/// `BOH`: a back-of-house branch's clear width (`seoul_below_base.py:140`).
pub const BOH: f64 = 8.0;
/// `STEP`: the placement searches' step (`seoul_below_base.py:224`).
pub const STEP: f64 = 1.0;
/// `SEARCH_RUN`: the most a lift lobby deepens, and the longest passage it takes (`seoul_below_slots.py:51`).
pub const SEARCH_RUN: f64 = 120.0;
/// `FIT_TOL` (`seoul_below_slots.py:53`).
pub const FIT_TOL: f64 = 1e-3;
/// `MIN_RATE`: a passage meets the gallery's wall at most 60 degrees off square (`seoul_below_slots.py:54`).
pub const MIN_RATE: f64 = 0.5;
/// `_passage_from`'s slack on `MIN_RATE`.
const RATE_SLACK: f64 = 1e-9;
/// A quarter turn, degrees (`door_yaw = 90 * door_x`, a side's yaw).
const QUARTER: f64 = 90.0;
/// A half turn, degrees.
const HALF_TURN: f64 = 180.0;

/// `_shaft_size(rwt)`: the shaft's outer size across its door face and deep, with its walls.
#[must_use]
pub fn shaft_size(svc_shaft: (f64, f64), walls: &Walls) -> (f64, f64) {
    (svc_shaft.0 + 2.0 * walls.rwt, svc_shaft.1 + 2.0 * walls.rwt)
}

/// A Room-shaped rect in the plan frame: centre, yaw, w along u, d along v.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Frame {
    /// The centre.
    pub c: P,
    /// The yaw.
    pub yaw: f64,
    /// Along u.
    pub w: f64,
    /// Along v.
    pub d: f64,
}

/// `side_point(r, side, s)`.
#[must_use]
pub fn side_point(r: &Frame, side: Side, s: f64) -> P {
    let (u, v) = match side {
        Side::UMinus => (-r.w / 2.0, s),
        Side::UPlus => (r.w / 2.0, s),
        Side::VMinus => (s, -r.d / 2.0),
        Side::VPlus => (s, r.d / 2.0),
    };
    at(r.c, r.yaw, u, v)
}

/// `side_yaw(r, side)`.
#[must_use]
pub fn side_yaw(r: &Frame, side: Side) -> f64 {
    r.yaw
        + match side {
            Side::UMinus => HALF_TURN,
            Side::UPlus => 0.0,
            Side::VMinus => -QUARTER,
            Side::VPlus => QUARTER,
        }
}

/// A passage in floats, with its walled outline.
#[derive(Clone, Debug, PartialEq)]
pub struct PassageF {
    /// The lobby side.
    pub side: Side,
    /// s.
    pub s: f64,
    /// Start.
    pub start: P,
    /// End.
    pub end: P,
    /// Cosine to the gallery's normal.
    pub rate: f64,
    /// Length.
    pub length: f64,
    /// The outline with its walls.
    pub poly: Vec<P>,
    /// Beside.
    pub beside: bool,
}

/// `lift_fit`'s result in floats.
#[derive(Clone, Debug, PartialEq)]
pub struct Fitted {
    /// The shaft's centre.
    pub c: P,
    /// The shaft's outline (`rect_poly(c, 0, oa, od)`).
    pub shaft: Vec<P>,
    /// The landing in front of its door (`want`).
    pub landing: Vec<P>,
    /// Its size across the door and deep.
    pub oa: f64,
    /// Deep.
    pub od: f64,
    /// The lobby.
    pub lobby: Frame,
    /// Its side on the shaft.
    pub near: Side,
    /// Its far side.
    pub far: Side,
    /// The passage.
    pub passage: PassageF,
}

/// A float on the page lattice.
fn lat(v: f64) -> Result<Milli> {
    Milli::from_f64(v).map_err(|e| rule(format!("{v} off the lattice: {e}")))
}

/// A point on the page lattice.
fn lat_at(p: P) -> Result<At> {
    Ok(At {
        x: lat(p.0)?,
        y: lat(p.1)?,
    })
}

/// A re-placed lift's fit at its place and at its committed place: the published figures are the committed records'
/// moved by the difference, so a figure the place doesn't change keeps its committed bits (the Python fitted from
/// unrounded floats, the port from the page's rounded ones).
#[derive(Clone, Debug, PartialEq)]
pub struct Fits {
    /// The fit at the place.
    pub at: Fitted,
    /// The fit at the committed place.
    pub was: Fitted,
}

/// The committed records a fit's figures move from.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Records {
    /// The lobby's centre.
    pub lobby_c: P,
    /// Its depth.
    pub lobby_d: f64,
    /// The passage's start.
    pub start: P,
    /// Its end.
    pub end: P,
}

impl Fits {
    /// The fit on the page lattice (struct doc).
    pub fn lattice(&self, rec: &Records) -> Result<LiftFit> {
        let (a, b) = (&self.at, &self.was);
        let moved = |c: P, now: P, then: P| lat_at((c.0 + (now.0 - then.0), c.1 + (now.1 - then.1)));
        let (pa, pb) = (&a.passage, &b.passage);
        let start = moved(rec.start, pa.start, pb.start)?;
        let end = moved(rec.end, pa.end, pb.end)?;
        Ok(LiftFit {
            lobby: Lobby {
                c: moved(rec.lobby_c, a.lobby.c, b.lobby.c)?,
                yaw: lat(a.lobby.yaw)?,
                w: lat(a.lobby.w)?,
                d: lat(rec.lobby_d + (a.lobby.d - b.lobby.d))?,
                near: a.near,
                far: a.far,
            },
            passage: Passage {
                side: pa.side,
                s: lat(pa.s)?,
                start,
                end,
                length: lat(crate::geo::distance(
                    (start.x.to_f64(), start.y.to_f64()),
                    (end.x.to_f64(), end.y.to_f64()),
                ))?,
                rate: pa.rate,
                beside: pa.beside,
            },
        })
    }
}

impl Fitted {
    /// The result on the page lattice, as the fit gives it.
    pub fn lattice(&self) -> Result<LiftFit> {
        let p = &self.passage;
        Ok(LiftFit {
            lobby: Lobby {
                c: lat_at(self.lobby.c)?,
                yaw: lat(self.lobby.yaw)?,
                w: lat(self.lobby.w)?,
                d: lat(self.lobby.d)?,
                near: self.near,
                far: self.far,
            },
            passage: Passage {
                side: p.side,
                s: lat(p.s)?,
                start: lat_at(p.start)?,
                end: lat_at(p.end)?,
                length: lat(p.length)?,
                rate: p.rate,
                beside: p.beside,
            },
        })
    }
}

/// The gallery's figures a passage reads: its wall's outer face's t, and the unit direction across its axis toward
/// it from the lobby.
fn toward(g: &Gallery, lob: &Frame) -> P {
    let t_c = project(lob.c, g.o, g.yaw).1;
    dirv(if t_c > 0.0 { g.yaw - QUARTER } else { g.yaw + QUARTER })
}

/// `_passage_from`: a passage square out of the lobby's wall `side` at s to the gallery's wall's outer face.
fn passage_from(
    g: &Gallery,
    lob: &Frame,
    side: Side,
    s: f64,
    wall_g: f64,
    walls: &Walls,
    keep: &[Blocker],
) -> Option<PassageF> {
    let yaw = side_yaw(lob, side);
    let start = at(side_point(lob, side, s), yaw, walls.rwt, 0.0);
    let n = dirv(yaw);
    let tw = toward(g, lob);
    let rate = n.0 * tw.0 + n.1 * tw.1;
    if rate < MIN_RATE - RATE_SLACK {
        return None;
    }
    let length = (project(start, g.o, g.yaw).1.abs() - wall_g) / rate;
    if length <= FIT_TOL || length > SEARCH_RUN {
        return None;
    }
    let end = add(start, n, length);
    let poly = grow(&rect_poly(mid(start, end), yaw, length, BOH), walls.wt);
    clear(&poly, keep).is_empty().then_some(PassageF {
        side,
        s,
        start,
        end,
        rate,
        length,
        poly,
        beside: false,
    })
}

/// `_passage_beside`: a passage along the lobby's side `side` from its far end back past the shaft to the gallery's
/// wall's outer face.
fn passage_beside(
    g: &Gallery,
    lob: &Frame,
    side: Side,
    far: Side,
    wall_g: f64,
    walls: &Walls,
    keep: &[Blocker],
) -> Option<PassageF> {
    let hd = if far == Side::VPlus { lob.d / 2.0 } else { -lob.d / 2.0 };
    let start = at(
        side_point(lob, side, hd),
        side_yaw(lob, side),
        walls.wt + BOH / 2.0,
        0.0,
    );
    let yaw = side_yaw(lob, far) + HALF_TURN;
    let n = dirv(yaw);
    let tw = toward(g, lob);
    let rate = n.0 * tw.0 + n.1 * tw.1;
    if rate < MIN_RATE - RATE_SLACK {
        return None;
    }
    let length = (project(start, g.o, g.yaw).1.abs() - wall_g) / rate;
    if length <= lob.d || length > SEARCH_RUN {
        return None;
    }
    let end = add(start, n, length);
    let poly = grow(&rect_poly(mid(start, end), yaw, length, BOH), walls.wt);
    clear(&poly, keep).is_empty().then_some(PassageF {
        side,
        s: 0.0,
        start,
        end,
        rate,
        length,
        poly,
        beside: true,
    })
}

/// `lift_fit` (module doc) for a shaft centred at `c` (plan) whose door faces plan `door_x` (+1 or -1), its walled
/// size `size` (across the door, deep: `_shaft_size`), keeping clear of `keep`; `Err` with the Python's reason when
/// nothing fits.
pub fn lift_fit(
    g: &Gallery,
    c: P,
    door_x: i64,
    size: (f64, f64),
    walls: &Walls,
    keep: &[Blocker],
) -> std::result::Result<Fitted, String> {
    let (oa, od) = size;
    let door_local = QUARTER * if door_x > 0 { 1.0 } else { -1.0 };
    let door_yaw = door_local + PLAN_FROM_ARCHIVE;
    let lob_yaw = PLAN_FROM_ARCHIVE;
    let wall_g = g.width / 2.0 + walls.wt;
    let (near, far) = if door_local > 0.0 {
        (Side::VMinus, Side::VPlus)
    } else {
        (Side::VPlus, Side::VMinus)
    };
    let sign = if door_local > 0.0 { 1.0 } else { -1.0 };
    let shaft = rect_poly(c, lob_yaw, oa, od);
    let mut keep_pas = keep.to_vec();
    keep_pas.push(Blocker {
        name: "its shaft".to_owned(),
        poly: grow(&shaft, -FIT_TOL),
    });
    let mut why = "no passage from its lobby reaches the gallery".to_owned();
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let steps = (SEARCH_RUN / STEP) as u32;
    for i in 0..=steps {
        let d = LOBBY + f64::from(i) * STEP;
        let lob = Frame {
            c: at(c, door_yaw, od / 2.0 + d / 2.0, 0.0),
            yaw: lob_yaw,
            w: oa,
            d,
        };
        let hit = clear(&grow(&rect_poly(lob.c, lob_yaw, oa, d), walls.rwt), keep);
        if !hit.is_empty() {
            let mut names = hit;
            names.sort();
            names.dedup();
            why = format!("its lobby {d} deep meets {names:?}");
            continue;
        }
        let door_s = sign * (d / 2.0 - BOH / 2.0 - walls.rwt);
        let mut found: Vec<PassageF> = [
            passage_from(g, &lob, far, 0.0, wall_g, walls, &keep_pas),
            passage_from(g, &lob, Side::UMinus, door_s, wall_g, walls, &keep_pas),
            passage_from(g, &lob, Side::UPlus, door_s, wall_g, walls, &keep_pas),
        ]
        .into_iter()
        .flatten()
        .collect();
        if found.is_empty() {
            found = [Side::UMinus, Side::UPlus]
                .into_iter()
                .filter_map(|sd| passage_beside(g, &lob, sd, far, wall_g, walls, &keep_pas))
                .collect();
        }
        let best = found.into_iter().reduce(|a, b| if b.length < a.length { b } else { a });
        if let Some(passage) = best {
            return Ok(Fitted {
                c,
                landing: rect_poly(at(c, door_yaw, od / 2.0 + LOBBY / 2.0, 0.0), lob_yaw, oa, LOBBY),
                shaft,
                oa,
                od,
                lobby: lob,
                near,
                far,
                passage,
            });
        }
    }
    Err(why)
}
