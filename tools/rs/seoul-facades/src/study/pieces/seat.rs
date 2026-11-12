//! Ports `collarSeat` (html lines 539 to 732; brief 64 items 30.1 and 34), the junction seat each builder draws last:
//! between the jamb piers the junction bay closes in front of its glass from the street to the head band, a stone seat
//! round today's joint block, the roof's seat stones and the rig's portal columns, each column housed in a stone casing
//! a set-back off it. The passage runs through it from b5's closure (the drum seam) on a floor at 0, between jambs under
//! the joint span's head, to a framed glass door in the bay's glass square behind each of the Stadium's entrances; the
//! column casings are the outer doors' jambs.
//!
//! - [`face`]: the face frame (u along the drum face, d out) and the helpers (`ud`, `sp`, `wind`, `onSeam`, `boxUD`,
//!   `cut`, `clip`, `hull`);
//! - [`shaft`]: Below's shafts crossing the bay: the floor fanned over each one's corner and its stone casing;
//! - [`casing`]: the column casings and the outer doors' jambs;
//! - [`jamb`]: the passage's jambs fitted to the drum's real face.
//!
//! The seat records what the game reads ([`CollarSeat`], the study's `T.collarSeat`). The game's fit
//! ([`crate::study::site::SeatFit`]) stops each column's keep-out and casing at its real top; with none, the study is
//! drawn as written.

mod casing;
pub mod face;
mod jamb;
mod shaft;

use std::collections::BTreeMap;

use crate::names::{Helper, Mat, StudyTower};
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::poly::{Poly, Pt, edges};
use crate::study::prism::PrismOpt;
use crate::study::rng::Lcg;
use crate::study::site::{SiteData, SiteEnv, StadiumBay};
use crate::{FacadeError, Result};
use face::{Face, FaceBox, centre_size, cut, dist, lerp, on_seam, sign};

/// The relief's projection off the seat's face (html line 540, `RP = 1.5`).
pub const RP: f64 = 1.5;
/// The slab course's foot (html line 541, `SLAB = 88`).
pub const SLAB: f64 = 88.0;
/// The seat's head, under the head band (html line 541, `HEAD = 110`).
pub const HEAD: f64 = 110.0;
/// The plinth course's top (html line 541, `PLINTH = 12`).
pub const PLINTH: f64 = 12.0;
/// The giwa coping's height over the head (html line 541, `COPE = 1.3`).
pub const COPE: f64 = 1.3;
/// The halving divisor (`/ 2`).
const HALF: f64 = 2.0;
/// The light line under the slab course: half its height and its depth (html line 601, `SLAB -+ 0.6`, `dF + 0.15`).
const SLAB_LINE: [f64; 2] = [0.6, 0.15];
/// The coping's reach past the seat's face (html line 602, `dF + 0.5`).
const COPE_OUT: f64 = 0.5;
/// The light lines down the joint's two edges: width and depth (html line 603, `u + 3`, `dF + 1.2`).
const EDGE_LINE: [f64; 2] = [3.0, 1.2];
/// The floor's arc from seam point to seam point, in this many steps (html line 610, `i < 12`).
const ARC_STEPS: u32 = 12;
/// A door leaf's glass: its depth out of the bay glass's line, its width short of half the door, its thickness (html
/// line 726).
pub const LEAF: [f64; 3] = [0.4, 0.2, 0.4];
/// A pull: its offset either side of the door's middle, depth, width, height, thickness (html line 727).
const PULL: [f64; 5] = [1.2, 0.9, 0.4, 5.0, 0.4];
/// The door leaves' sides about the door's middle (html lines 722 and 725, `k = -1; k <= 1; k += 2`).
const SIDES: [f64; 2] = [-1.0, 1.0];
/// The outer doors, by index among the three (html line 716, `[0, 2]`).
const OUTER_DOORS: [usize; 2] = [0, 2];
/// No turn: `fbox`'s yaw, lean and pitch.
const NO_TURN: f64 = 0.0;
/// The tables `collarSeat` reads by the tower's key.
const JOINTS_TABLE: &str = "STADIUM.joints";
const COLUMNS_TABLE: &str = "STADIUM.columns";
const ENTRANCES_TABLE: &str = "STADIUM.entrances";
const FIT_TABLE: &str = "SeatFit.column_tops";
/// A joint block's corners.
const JOINT_CORNERS: usize = 4;

/// A housed column's casing as the seat records it (`casings`).
#[derive(Clone, Copy, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct Casing {
    /// The column: plan x0, x1, y0, y1, the study's top and the housing pilaster's top (0: none).
    pub column: [f64; 6],
    /// The casing's reach off the column.
    pub reach: f64,
    /// Its set-back off the column.
    pub set: f64,
    /// The top its keep-out and casing stop at: the study's top, or the real top the game's fit gives.
    pub top: f64,
}

/// The junction seat, passage and doors (`T.collarSeat`), in studs on the drum face (u along it, d out from it).
#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
pub struct CollarSeat {
    /// The passage's two jambs' outlines on the plan, each from the street to the span's head, as the game's fit keeps
    /// it clear of the drum's wall ([`jamb`]; the port's own record, besides the study's fields).
    pub jambs: Vec<Vec<Pt>>,
    /// Each of the two jambs' inner faces, the passage's sides: face points from the seat's face to the drum seam (the
    /// port's own record).
    pub inner: Vec<[Pt; 2]>,
    /// The seat's face depth (`face`).
    pub face: f64,
    /// The passage between its jambs at the face (`passage`).
    pub passage: [f64; 2],
    /// A jamb's width (`jamb`).
    pub jamb: f64,
    /// The drum seam's radius: the closure's outer face (`seam`).
    pub seam: f64,
    /// The bay glass's depth (`glass`).
    pub glass: f64,
    /// The three doors' centres along the face (`doors`).
    pub doors: Vec<f64>,
    /// A door's clear width, frame, transom and head (`door`).
    pub door: [f64; 4],
    /// The drum's centre on the face (`root`).
    pub root: Pt,
    /// The doors' centres on the bay glass, on the plan (`doorsPlan`).
    pub doors_plan: Vec<Pt>,
    /// The column casings (`casings`).
    pub casings: Vec<Casing>,
}

/// One portal column on the face: its set-back outline and casing outline (face points), the set-back's extent
/// `[u0, u1, d0, d1]`, its middle along the face, the top its casing stops at and whether that is the fit's real top.
#[derive(Clone, Debug)]
struct Column {
    c: [f64; 6],
    sb: [Pt; 4],
    or: [Pt; 4],
    bb: [f64; 4],
    u: f64,
    top: f64,
    fitted: bool,
}

/// What the seat's steps share: the face, the recess, the seat's face depth, the passage's head and the door's sizes.
struct Seat<'a> {
    face: Face<'a>,
    rec: f64,
    d_f: f64,
    head: f64,
    /// The shaft casing's top: the span's head as drawn; the seat's coping where the fit keeps the seat out of the
    /// shaft over its whole height.
    case_top: f64,
}

impl Seat<'_> {
    /// `put(mat, bx)`: a face box less the keep-outs, each piece drawn.
    fn put(&self, t: &mut Tower, mat: Mat, bx: FaceBox, keeps: &[FaceBox]) -> Result<()> {
        for b in cut(bx, keeps) {
            let (c, s) = centre_size(&b);
            fbox(
                t,
                mat,
                self.face.f,
                c[0],
                c[1],
                c[2],
                s[0],
                s[1],
                s[2],
                NO_TURN,
                NO_TURN,
                NO_TURN,
            )?;
        }
        Ok(())
    }

    /// `T.prism('stone', P, P, y0, y1)` on face points, wound as the collar.
    fn prism(&self, t: &mut Tower, rng: &mut Lcg, p: &[Pt], y0: f64, y1: f64) -> Result<()> {
        let q = self.face.wound(p);
        t.prism(rng, Mat::Stone, &q, &q, y0, y1, PrismOpt::default())
    }

    /// `slab(P, y0, y1)`: a stone prism on face points when it has height and area.
    fn slab(&self, t: &mut Tower, rng: &mut Lcg, p: &[Pt], y0: f64, y1: f64) -> Result<()> {
        if y1 - y0 > face::MIN_SIDE && p.len() > 2 {
            self.prism(t, rng, p, y0, y1)?;
        }
        Ok(())
    }
}

/// `collarSeat(T, poly, key, rec)`: the junction seat on `key`'s collar outline `poly` at its bay `bay`, with the
/// tower's recess `rec`, on the site `data`.
pub fn collar_seat(
    t: &mut Tower,
    rng: &mut Lcg,
    data: &SiteData,
    poly: &Poly,
    key: StudyTower,
    rec: f64,
    bay: &StadiumBay,
) -> Result<CollarSeat> {
    t.within(Helper::CollarSeat, |t| draw(t, rng, data, poly, key, rec, bay))
}

/// A tower's row of a per-tower table, or none (`G.seats[key] || []`).
fn row<T: Clone>(table: &BTreeMap<String, Vec<T>>, key: StudyTower) -> Vec<T> {
    table.get(key.as_str()).cloned().unwrap_or_default()
}

/// A tower's row of a per-tower table it must have.
fn must<'a, T>(table: &'a BTreeMap<String, Vec<T>>, name: &'static str, key: StudyTower) -> Result<&'a [T]> {
    table
        .get(key.as_str())
        .map(Vec::as_slice)
        .ok_or_else(|| FacadeError::UnknownKey {
            table: name,
            key: key.as_str().to_owned(),
        })
}

/// The body of [`collar_seat`], inside its helper scope.
fn draw(
    t: &mut Tower,
    rng: &mut Lcg,
    data: &SiteData,
    poly: &Poly,
    key: StudyTower,
    rec: f64,
    bay: &StadiumBay,
) -> Result<CollarSeat> {
    let g = &data.stadium;
    let fs = edges(poly);
    let env = SiteEnv::new(data, key)?;
    let face = Face::new(&fs[bay.i], env, poly);
    let (r, s) = (face.ud(g.root), g.closure.r + g.closure.t / HALF);
    let mut j: Vec<Pt> = must(&g.joints, JOINTS_TABLE, key)?
        .iter()
        .map(|p| face.ud(*p))
        .collect();
    if j.len() != JOINT_CORNERS {
        return Err(FacadeError::UnknownKey {
            table: JOINTS_TABLE,
            key: format!("{}: {} corners", key.as_str(), j.len()),
        });
    }
    j.sort_by(|a, b| sign(a[1] - b[1]));
    let lo = |a: Pt, b: Pt| if a[0] < b[0] { a } else { b };
    let hi = |a: Pt, b: Pt| if a[0] < b[0] { b } else { a };
    let (t0, t1, c0, c1) = (lo(j[0], j[1]), hi(j[0], j[1]), lo(j[2], j[3]), hi(j[2], j[3]));
    let d_f = 0.0_f64.min(t0[1]).min(t1[1]);
    let o0 = lerp(c0, t0, (d_f - c0[1]) / (t0[1] - c0[1]));
    let o1 = lerp(c1, t1, (d_f - c1[1]) / (t1[1] - c1[1]));
    let cw = dist(c0, c1);
    let wj = (cw - g.span_clear) / HALF;
    let (e0, e1) = (lerp(c0, c1, wj / cw), lerp(c1, c0, wj / cw));
    let (pl, pr) = (o0[0] + wj, o1[0] - wj);
    let (i0, i1) = ([pl, d_f], [pr, d_f]);
    let seat = Seat {
        face,
        rec,
        d_f,
        head: g.joint_head,
        case_top: if data.seat_fit.heads.contains_key(key.as_str()) {
            HEAD + COPE
        } else {
            g.joint_head
        },
    };

    let cols = columns(&seat, data, key)?;
    let mut keeps: Vec<FaceBox> = cols
        .iter()
        .map(|cl| [cl.bb[0], cl.bb[1], f64::NEG_INFINITY, keep_top(cl), cl.bb[2], cl.bb[3]])
        .collect();
    let today: Vec<FaceBox> = row(&g.seats, key)
        .iter()
        .chain(row(&g.keeps, key).iter())
        .map(|s| {
            let b = seat.face.box_ud(s[0], s[1], s[2], s[3], s[4]);
            [b[0], b[1], s[5], s[6], b[2], b[3]]
        })
        .collect();
    keeps.extend(today.iter().copied());
    let mut head_boxes: Vec<[f64; 4]> = Vec::new();
    if let Some(h) = data.seat_fit.heads.get(key.as_str()) {
        for outline in [&h.stair, &h.shaft] {
            if let Some(b) = face_extent(&seat, outline) {
                let set = g.coplanar_set;
                head_boxes.push([b[0] - set, b[1] + set, b[2] - set, b[3] + set]);
                keeps.push([
                    b[0] - set,
                    b[1] + set,
                    f64::NEG_INFINITY,
                    f64::INFINITY,
                    b[2] - set,
                    b[3] + set,
                ]);
            }
        }
    }
    for cl in cols.iter().filter(|cl| cl.fitted) {
        if let Some(band) = casing::roof_band(&seat, data, cl)? {
            keeps.push(band);
        }
    }

    let ph = g.joint_head;
    seat.put(t, Mat::Stone, [bay.r0, pl, 0.0, HEAD, -rec, d_f], &keeps)?;
    seat.put(t, Mat::Stone, [pr, bay.r1, 0.0, HEAD, -rec, d_f], &keeps)?;
    seat.put(t, Mat::Stone, [pl, pr, ph, HEAD, -rec, d_f], &keeps)?;
    seat.put(t, Mat::Stone, [bay.r0, o0[0], 0.0, PLINTH, d_f, d_f + RP], &keeps)?;
    seat.put(t, Mat::Stone, [o1[0], bay.r1, 0.0, PLINTH, d_f, d_f + RP], &keeps)?;
    let [half_line, line_d] = SLAB_LINE;
    let slab_line = [bay.r0, bay.r1, SLAB - half_line, SLAB + half_line, d_f, d_f + line_d];
    seat.put(t, Mat::Line, slab_line, &keeps)?;
    let coping = [bay.r0, bay.r1, HEAD, HEAD + COPE, -rec + RP, d_f + COPE_OUT];
    seat.put(t, Mat::Giwa, coping, &keeps)?;
    let [edge_w, edge_d] = EDGE_LINE;
    for u in [o0[0] - edge_w, o1[0]] {
        seat.put(t, Mat::Line, [u, u + edge_w, PLINTH, SLAB, d_f, d_f + edge_d], &keeps)?;
    }
    let mut jambs = Vec::new();
    let mut inner = Vec::new();
    for w in [[c0, o0, e0, i0], [c1, o1, e1, i1]] {
        let p = [on_seam(r, s, w[0], w[1]), w[1], w[3], on_seam(r, s, w[2], w[3])];
        inner.push([p[2], p[3]]);
        let fitted = jamb::fitted(&seat, data, key.as_str(), &p);
        seat.prism(t, rng, &fitted, 0.0, ph)?;
        jambs.push(
            fitted
                .iter()
                .map(|q| {
                    let st = seat.face.sp(*q);
                    seat.face.env.plan(st[0], st[1])
                })
                .collect(),
        );
    }
    let (cs0, cs1) = (on_seam(r, s, c0, o0), on_seam(r, s, c1, o1));
    let (a0, a1) = (
        (cs0[1] - r[1]).atan2(cs0[0] - r[0]),
        (cs1[1] - r[1]).atan2(cs1[0] - r[0]),
    );
    let mut neck = vec![[(o0[0] + o1[0]) / HALF, d_f], o0, cs0];
    for i in 1..ARC_STEPS {
        let a = a0 + (a1 - a0) * f64::from(i) / f64::from(ARC_STEPS);
        neck.push([r[0] + s * a.cos(), r[1] + s * a.sin()]);
    }
    neck.extend([cs1, o1]);
    seat.prism(t, rng, &neck, g.lid_top, 0.0)?;

    let heads = data.seat_fit.heads.get(key.as_str());
    let shafts = heads.map_or_else(|| row(&g.shafts, key), |h| vec![bounds(&h.shaft)]);
    let runs = shaft::floor_and_casings(&seat, t, rng, &shafts, [pl, pr], g.lid_top)?;
    let d_b = shaft::floor_edge(rec);
    // The shaft's corner is floored round as drawn (its fan); the stair's opening stops the floor's edge.
    let outlines: Vec<Vec<Pt>> = heads.map_or_else(Vec::new, |h| vec![h.stair.clone()]);
    for (run, d_in) in clear_of(&seat, runs, d_b, &outlines, g.coplanar_set) {
        let (u, w) = ((run[0] + run[1]) / HALF, run[1] - run[0]);
        let (y, h) = (g.lid_top / HALF, -g.lid_top);
        let (d, th) = ((d_f + d_in) / HALF, d_f - d_in);
        fbox(t, Mat::Stone, seat.face.f, u, y, d, w, h, th, NO_TURN, NO_TURN, NO_TURN)?;
    }

    let dw = g.doors;
    let doors: Vec<f64> = must(&g.entrances, ENTRANCES_TABLE, key)?
        .iter()
        .map(|p| seat.face.ud(*p)[0])
        .collect();
    for cl in &cols {
        casing::casing(&seat, t, rng, data, cl, &today)?;
    }
    for i in OUTER_DOORS {
        let Some(&uc) = doors.get(i) else { continue };
        if let Some(cl) = nearest(&cols, uc) {
            casing::jamb(&seat, t, rng, cl, uc, dw.w, dw.frame, &head_boxes)?;
        }
    }
    for &uc in &doors {
        door(&seat, t, uc, dw.w, dw.frame, dw.transom)?;
    }
    let doors_plan = doors
        .iter()
        .map(|u| {
            let q = seat.face.sp([*u, -rec]);
            seat.face.env.plan(q[0], q[1])
        })
        .collect();
    Ok(CollarSeat {
        jambs,
        inner,
        face: d_f,
        passage: [pl, pr],
        jamb: wj,
        seam: s,
        glass: -rec,
        doors,
        door: [dw.w, dw.frame, dw.transom, ph],
        root: r,
        doors_plan,
        casings: cols
            .iter()
            .map(|cl| Casing {
                column: cl.c,
                reach: g.housing,
                set: g.coplanar_set,
                top: cl.top,
            })
            .collect(),
    })
}

/// The top a column's keep-out stops at: the real top the fit gives, else none (the study's keep-out runs the whole
/// height).
fn keep_top(cl: &Column) -> f64 {
    if cl.fitted { cl.top } else { f64::INFINITY }
}

/// `cols`: each of `key`'s portal columns on the face, its top the fit's real top where the fit gives one.
fn columns(seat: &Seat<'_>, data: &SiteData, key: StudyTower) -> Result<Vec<Column>> {
    let g = &data.stadium;
    let list = must(&g.columns, COLUMNS_TABLE, key)?;
    let tops = data.seat_fit.column_tops.get(key.as_str());
    if let Some(tops) = tops.filter(|tops| tops.len() != list.len()) {
        return Err(FacadeError::UnknownKey {
            table: FIT_TABLE,
            key: format!("{}: {} tops for {} columns", key.as_str(), tops.len(), list.len()),
        });
    }
    let rect = |c: &[f64; 6], s: f64| {
        [
            [c[0] - s, c[2] - s],
            [c[1] + s, c[2] - s],
            [c[1] + s, c[3] + s],
            [c[0] - s, c[3] + s],
        ]
        .map(|p| seat.face.ud(p))
    };
    Ok(list
        .iter()
        .enumerate()
        .map(|(i, c)| {
            let (sb, or) = (rect(c, g.coplanar_set), rect(c, g.housing));
            let fold = |pick: fn(f64, f64) -> f64, ax: usize, from: f64| sb.iter().fold(from, |b, q| pick(b, q[ax]));
            let bb = [
                fold(f64::min, 0, f64::INFINITY),
                fold(f64::max, 0, f64::NEG_INFINITY),
                fold(f64::min, 1, f64::INFINITY),
                fold(f64::max, 1, f64::NEG_INFINITY),
            ];
            let fit = tops.and_then(|tops| tops.get(i)).copied();
            Column {
                c: *c,
                sb,
                or,
                bb,
                u: (bb[0] + bb[1]) / HALF,
                top: fit.unwrap_or(c[4]),
                fitted: fit.is_some(),
            }
        })
        .collect())
}

/// A plan outline's extent on the face, `[u0, u1, d0, d1]`, or none for an empty outline.
fn face_extent(seat: &Seat<'_>, outline: &[Pt]) -> Option<[f64; 4]> {
    let pts: Vec<Pt> = outline.iter().map(|p| seat.face.ud(*p)).collect();
    let first = pts.first()?;
    Some(pts.iter().fold([first[0], first[0], first[1], first[1]], |b, q| {
        [b[0].min(q[0]), b[1].max(q[0]), b[2].min(q[1]), b[3].max(q[1])]
    }))
}

/// A plan outline's bounds as `STADIUM.shafts` writes a shaft: x0, x1, y0, y1.
fn bounds(outline: &[Pt]) -> [f64; 4] {
    outline.iter().fold(
        [f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY],
        |b, p| [b[0].min(p[0]), b[1].max(p[0]), b[2].min(p[1]), b[3].max(p[1])],
    )
}

/// The floor's runs (along the face) with their inner edges: at the floor's edge `d_b`, else, across an outline of
/// `heads` that reaches past it, a set (`set`) short of the outline's reach (the game's fit to Below's heads).
fn clear_of(seat: &Seat<'_>, runs: Vec<[f64; 2]>, d_b: f64, heads: &[Vec<Pt>], set: f64) -> Vec<([f64; 2], f64)> {
    let mut out: Vec<([f64; 2], f64)> = runs.into_iter().map(|r| (r, d_b)).collect();
    for outline in heads {
        let Some([u0, u1, _, d1]) = face_extent(seat, outline) else {
            continue;
        };
        if d1 + set <= d_b {
            continue;
        }
        out = out
            .into_iter()
            .flat_map(|(r, d)| {
                if u1 <= r[0] || u0 >= r[1] {
                    return vec![(r, d)];
                }
                let mut parts = Vec::new();
                if u0 > r[0] {
                    parts.push(([r[0], u0], d));
                }
                parts.push(([u0.max(r[0]), u1.min(r[1])], d.max(d1 + set)));
                if u1 < r[1] {
                    parts.push(([u1, r[1]], d));
                }
                parts
            })
            .filter(|(r, d)| r[1] - r[0] > face::MIN_SIDE && seat.d_f - d > face::MIN_SIDE)
            .collect();
    }
    out
}

/// The column nearest the door at `uc` along the face, the first of equals (`cols.reduce`).
fn nearest(cols: &[Column], uc: f64) -> Option<&Column> {
    let first = cols.first()?;
    Some(
        cols.iter()
            .skip(1)
            .fold(first, |b, x| if (x.u - uc).abs() < (b.u - uc).abs() { x } else { b }),
    )
}

/// A door square at `uc` on the bay's glass (html lines 720 to 729): the portal's posts, head and transom, then two
/// glass leaves and their pulls.
fn door(seat: &Seat<'_>, t: &mut Tower, uc: f64, dw: f64, fr: f64, tr: f64) -> Result<()> {
    let (f, rec, ph) = (seat.face.f, seat.rec, seat.head);
    let dz = -rec + fr / HALF;
    let bronze = |t: &mut Tower, u: f64, y: f64, w: f64, h: f64| {
        fbox(t, Mat::SigBronze, f, u, y, dz, w, h, fr, NO_TURN, NO_TURN, NO_TURN)
    };
    for k in SIDES {
        bronze(t, uc + k * (dw + fr) / HALF, ph / HALF, fr, ph)?;
    }
    bronze(t, uc, ph - fr / HALF, dw, fr)?;
    bronze(t, uc, tr + fr / HALF, dw, fr)?;
    let [leaf_d, leaf_short, leaf_t] = LEAF;
    let [pull_u, pull_d, pull_w, pull_h, pull_t] = PULL;
    for k in SIDES {
        let leaf_u = uc + k * dw / (HALF * HALF);
        fbox(
            t,
            Mat::GlassBox,
            f,
            leaf_u,
            tr / HALF,
            -rec + leaf_d,
            dw / HALF - leaf_short,
            tr,
            leaf_t,
            NO_TURN,
            NO_TURN,
            NO_TURN,
        )?;
        let pull = uc + k * pull_u;
        fbox(
            t,
            Mat::Rail,
            f,
            pull,
            tr / HALF,
            -rec + pull_d,
            pull_w,
            pull_h,
            pull_t,
            NO_TURN,
            NO_TURN,
            NO_TURN,
        )?;
    }
    Ok(())
}
