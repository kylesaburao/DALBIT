//! A corridor's fixtures (`seoul_below_corridor.py:563` to 790): the plates over its openings and the blades at its
//! junctions (`_signs`), the hose cabinets and extinguishers on its left wall (`_fire`), and its interior zones
//! (`_zones`).

use crate::error::{Result, rule};
use crate::names::{fin, flags};
use crate::passage::Run;
use crate::passage::chord::{End, blocked, nearest_free};
use crate::passage::kit::sign;
use crate::passage::names::{Kind, Words};
use crate::passage::record::{Opening, Wall};
use crate::passage::section::{SIDES, opening_h};
use crate::passage::values::{
    BLADE_JAMB, BLADE_T, CAB_D, CAB_DOOR_T, CAB_FRAME, CAB_H, CAB_SKIN, CAB_W, CAB_Z, END_MARGIN, EXT_BESIDE, EXT_H,
    EXT_HEAD, EXT_R, EXT_STANDOFF, EXT_Z, EXTINGUISHER, FIRE_HOSE, HANDLE, HANDLE_L, OPENING_MARGIN, REEL_R, REEL_T,
    SERVICES_DEPTH, SIGN_OVER, role,
};
use crate::shell::ceiling::interior_zone;
use crate::shell::frame::{Look, Place};

/// A plate facing along the corridor's u at end A (its yaw in the frame), and at end B.
const END_FACE: [f64; 2] = [0.0, 180.0];
/// A side wall's plate faces across the corridor: its yaw is this times the side's sign.
const SIDE_FACE: f64 = -90.0;
/// A blade's two faces: (the side of its thickness, yaw).
const BLADE_FACES: [(f64, f64); 2] = [(-1.0, 180.0), (1.0, 0.0)];
/// The reel lies on its side in the cabinet.
const REEL_YAW: f64 = 90.0;

/// `_pair_h(d)`: a bilingual plate pair's height.
fn pair_h(r: &Run<'_>) -> f64 {
    2.0 * r.d.sign_ph
}

/// `_sign(r, u, v, zc, face_yaw, text, m)`: a plate pair standing `FIT_OFF` off the face.
fn plate(r: &mut Run<'_>, (u, v, zc): (f64, f64, f64), face_yaw: f64, text: &Words) -> Result<()> {
    let m = r.seg(u);
    let meta = r.meta.of(role::SIGN)?;
    sign(
        &mut r.sink,
        r.d,
        &r.f,
        (u, v, zc),
        face_yaw,
        (&text.0, &text.1),
        r.d.fit_off,
        (&m, meta),
    )
}

/// `_band(r, o)`: over an opening's head (and its casing), under the services.
fn band(r: &Run<'_>, o: &Opening) -> (f64, f64) {
    let casing = if r.names.kind(&o.to) == Kind::Room {
        r.d.casing_w
    } else {
        0.0
    };
    (r.ch.z + opening_h(r, o) + casing, r.ch.z + r.ch.h - SERVICES_DEPTH)
}

/// `_text(r, o)`: the record's words when it has them, else the layout's names'.
fn text(r: &Run<'_>, o: &Opening) -> Option<Words> {
    if !o.sign.0.is_empty() && !o.sign.1.is_empty() {
        return Some(o.sign.clone());
    }
    r.names.sign_for(&o.to, &r.ch.rec.name)
}

/// `_signs(r)`: a plate over every opening, a blade beside every junction.
pub fn signs(r: &mut Run<'_>) -> Result<()> {
    for (side, sgn) in SIDES {
        let ops: Vec<Opening> = r.ch.side_openings(side).cloned().collect();
        for o in &ops {
            let (words, kind) = (text(r, o), r.names.kind(&o.to));
            let bladed = kind.junction() && words.is_some();
            let (z0, z1) = band(r, o);
            if !(bladed && z1 <= z0) {
                opening_sign(r, o, (o.s, sgn * r.ch.w / 2.0), SIDE_FACE * sgn, words.as_ref(), kind)?;
            }
            if let Some(w) = words.as_ref().filter(|_| bladed) {
                blade(r, o.s - o.width / 2.0 - BLADE_JAMB - BLADE_T / 2.0, sgn, w)?;
            }
        }
    }
    for i in 0..2 {
        let Some(o) = r.ch.end_opening[i].clone() else {
            continue;
        };
        let (words, kind) = (text(r, &o), r.names.kind(&o.to));
        if r.ch.end[i] == End::Wall {
            let u = if i == 0 { r.d.t } else { r.ch.l - r.d.t };
            opening_sign(r, &o, (u, 0.0), END_FACE[i], words.as_ref(), kind)?;
        } else if let Some(w) = words {
            let u = if i == 0 {
                BLADE_JAMB + BLADE_T / 2.0
            } else {
                r.ch.l - BLADE_JAMB - BLADE_T / 2.0
            };
            blade(r, u, 1.0, &w)?;
        } else {
            let end = [Wall::A, Wall::B][i].name();
            r.warnings.push(format!(
                "{}: no destination found through end {end} (to {:?}); no sign there",
                r.ch.rec.name, o.to
            ));
        }
    }
    Ok(())
}

/// `_opening_sign(r, o, u, v, face_yaw, text, kind)`: the plate in an opening's band, if it fits.
fn opening_sign(
    r: &mut Run<'_>,
    o: &Opening,
    (u, v): (f64, f64),
    face_yaw: f64,
    words: Option<&Words>,
    kind: Kind,
) -> Result<()> {
    let (z0, z1) = band(r, o);
    let name = r.ch.rec.name.clone();
    if z1 - z0 < pair_h(r) {
        r.warnings
            .push(format!("{name}: no room over the opening to {:?} for its sign", o.to));
        return Ok(());
    }
    if kind == Kind::Stair {
        return Err(rule(format!(
            "{name}: the exit sign over a stair's opening isn't ported"
        )));
    }
    let Some(w) = words else {
        r.warnings.push(format!(
            "{name}: no destination for the opening to {:?}; no sign over it",
            o.to
        ));
        return Ok(());
    };
    plate(r, (u, v, (z0 + z1) / 2.0), face_yaw, w)
}

/// `_blade(r, u, sgn, text)`: a Hood fin from the wall on side sgn over a door's height, a plate on each face.
fn blade(r: &mut Run<'_>, u: f64, sgn: f64, w: &Words) -> Result<()> {
    let d = r.d;
    let half = r.ch.w / 2.0;
    let (z0, z1) = (r.ch.z + d.door_open_h + d.casing_w, r.ch.z + r.ch.h - SERVICES_DEPTH);
    let proj = d.sign_w + 2.0 * d.sign_margin;
    let (lo, hi) = r.ch.span(true, d);
    let name = r.ch.rec.name.clone();
    if u - BLADE_T / 2.0 < lo || u + BLADE_T / 2.0 > hi {
        r.warnings.push(format!(
            "{name}: a blade sign at u {u:.1} would stand past the corridor's end; none there"
        ));
        return Ok(());
    }
    let height = pair_h(r) + 2.0 * d.sign_margin;
    if z1 - z0 < height {
        r.warnings.push(format!("{name}: no room for a blade sign at u {u:.1}"));
        return Ok(());
    }
    let zc = (z0 + z1) / 2.0;
    let vc = sgn * (half - d.fit_off - proj / 2.0);
    let m = r.seg(u);
    let meta = r.meta.of(role::SIGN)?;
    let look = Look {
        finish: fin::HOOD,
        flags: flags::DECOR_LOCKED,
        meta,
        model: &m,
    };
    r.sink
        .bx(&r.f, Place::at(u, vc, zc - height / 2.0, BLADE_T, proj, height), &look)?;
    for (k, yaw) in BLADE_FACES {
        sign(
            &mut r.sink,
            d,
            &r.f,
            (u + k * BLADE_T / 2.0, vc, zc),
            yaw,
            (&w.0, &w.1),
            0.0,
            (&m, meta),
        )?;
    }
    Ok(())
}

/// `_fire(r)`: hose cabinets every `hose_every` on the left wall from half that, an extinguisher beside each and one
/// midway between.
pub fn fire(r: &mut Run<'_>) -> Result<()> {
    let d = r.d;
    let (lo, hi) = r.ch.span(true, d);
    let (lo, hi) = (lo + END_MARGIN, hi - END_MARGIN);
    let mut stop = blocked(&r.ch, Wall::L, OPENING_MARGIN);
    let name = r.ch.rec.name.clone();
    let mut s = d.hose_every / 2.0;
    while s < r.ch.l {
        match nearest_free(s, &stop, (lo, hi - CAB_W / 2.0 - EXT_BESIDE - EXT_R), CAB_W / 2.0) {
            None => r
                .warnings
                .push(format!("{name}: no free wall for a hose cabinet near u {s:.1}")),
            Some(x) => {
                hose_cabinet(r, x)?;
                extinguisher(r, x + CAB_W / 2.0 + EXT_BESIDE)?;
                stop.push((
                    x - CAB_W / 2.0 - OPENING_MARGIN,
                    x + CAB_W / 2.0 + EXT_BESIDE + EXT_R + OPENING_MARGIN,
                ));
            }
        }
        s += d.hose_every;
    }
    let mut s = d.hose_every;
    while s < r.ch.l {
        match nearest_free(s, &stop, (lo, hi), EXT_R) {
            None => r
                .warnings
                .push(format!("{name}: no free wall for an extinguisher near u {s:.1}")),
            Some(x) => {
                extinguisher(r, x)?;
                stop.push((x - EXT_R - OPENING_MARGIN, x + EXT_R + OPENING_MARGIN));
            }
        }
        s += d.hose_every;
    }
    Ok(())
}

/// `_hose_cabinet(r, u)`: a sheet-steel box on the left wall, the reel inside, a glazed door in a steel frame, a brass
/// handle, its sign over it.
fn hose_cabinet(r: &mut Run<'_>, u: f64) -> Result<()> {
    let d = r.d;
    let (m, meta) = (r.seg(u), r.meta.of(role::FIRE_HOSE)?);
    let back = r.ch.w / 2.0 - d.fit_off;
    let (z0, sk) = (r.ch.z + CAB_Z, CAB_SKIN);
    let inner = CAB_D - sk;
    let steel = Look {
        finish: fin::STEEL,
        flags: flags::STRUCT,
        meta,
        model: &m,
    };
    let f = r.f;
    r.sink
        .bx(&f, Place::at(u, back - sk / 2.0, z0, CAB_W, sk, CAB_H), &steel)?;
    for k in [-1.0, 1.0] {
        r.sink.bx(
            &f,
            Place::at(
                u + k * (CAB_W - sk) / 2.0,
                back - sk - inner / 2.0,
                z0,
                sk,
                inner,
                CAB_H,
            ),
            &steel,
        )?;
    }
    for zb in [z0, z0 + CAB_H - sk] {
        r.sink.bx(
            &f,
            Place::at(u, back - sk - inner / 2.0, zb, CAB_W - 2.0 * sk, inner, sk),
            &steel,
        )?;
    }
    let reel_v = back - sk - REEL_T / 2.0;
    let hood = Look {
        finish: fin::HOOD,
        ..steel.clone()
    };
    let reel = Place::at(u, reel_v, z0 + CAB_H / 2.0 - REEL_R, REEL_T, 2.0 * REEL_R, 2.0 * REEL_R).turned(REEL_YAW);
    r.sink.cyl(&f, reel, &hood)?;
    let vd = back - CAB_D - CAB_DOOR_T / 2.0;
    let fr = CAB_FRAME;
    let frame = Look {
        flags: flags::DECOR_LOCKED,
        ..steel.clone()
    };
    for (du, dz, su, sz) in [
        (0.0, 0.0, CAB_W, fr),
        (0.0, CAB_H - fr, CAB_W, fr),
        (-(CAB_W - fr) / 2.0, fr, fr, CAB_H - 2.0 * fr),
        ((CAB_W - fr) / 2.0, fr, fr, CAB_H - 2.0 * fr),
    ] {
        r.sink
            .bx(&f, Place::at(u + du, vd, z0 + dz, su, CAB_DOOR_T, sz), &frame)?;
    }
    let glass = Look {
        finish: fin::GLASS,
        flags: flags::TRIM_LOCKED,
        meta,
        model: &m,
    };
    r.sink.bx(
        &f,
        Place::at(u, vd, z0 + fr, CAB_W - 2.0 * fr, CAB_DOOR_T, CAB_H - 2.0 * fr),
        &glass,
    )?;
    let trim = Look {
        finish: fin::TRIM,
        flags: flags::DECOR_LOCKED,
        meta,
        model: &m,
    };
    let handle = Place::at(
        u + CAB_W / 2.0 - fr - HANDLE,
        vd - CAB_DOOR_T / 2.0 - HANDLE / 2.0,
        z0 + (CAB_H - HANDLE_L) / 2.0,
        HANDLE,
        HANDLE,
        HANDLE_L,
    );
    r.sink.bx(&f, handle, &trim)?;
    let words = (FIRE_HOSE.0.to_owned(), FIRE_HOSE.1.to_owned());
    plate(r, (u, r.ch.w / 2.0, z0 + CAB_H + SIGN_OVER), SIDE_FACE, &words)
}

/// `_extinguisher(r, u)`: a wall-bracket extinguisher on the left wall, its sign over it.
fn extinguisher(r: &mut Run<'_>, u: f64) -> Result<()> {
    let d = r.d;
    let (m, meta) = (r.seg(u), r.meta.of(role::EXTINGUISHER)?);
    let back = r.ch.w / 2.0 - d.fit_off;
    let z0 = r.ch.z + EXT_Z;
    let plate_t = EXT_STANDOFF / 2.0;
    let f = r.f;
    let steel = Look {
        finish: fin::STEEL,
        flags: flags::STRUCT,
        meta,
        model: &m,
    };
    r.sink.bx(
        &f,
        Place::at(u, back - plate_t / 2.0, z0, 2.0 * EXT_R, plate_t, EXT_H),
        &steel,
    )?;
    let arm = Place::at(
        u,
        back - plate_t - plate_t / 2.0,
        z0 + EXT_H / 2.0,
        HANDLE,
        plate_t,
        HANDLE,
    );
    r.sink.bx(&f, arm, &steel)?;
    let vc = back - EXT_STANDOFF - EXT_R;
    let body = EXT_H - EXT_HEAD;
    r.sink.vcyl(
        &f,
        (u, vc),
        (z0, z0 + body),
        2.0 * EXT_R,
        &Look {
            finish: fin::HOOD,
            ..steel.clone()
        },
    )?;
    r.sink.vcyl(&f, (u, vc), (z0 + body, z0 + EXT_H), EXT_R, &steel)?;
    let words = (EXTINGUISHER.0.to_owned(), EXTINGUISHER.1.to_owned());
    plate(r, (u, r.ch.w / 2.0, z0 + EXT_H + SIGN_OVER), SIDE_FACE, &words)
}

/// `_zones(r)`: an interior zone over each segment's clear span.
pub fn zones(r: &mut Run<'_>) -> Result<()> {
    let (lo, hi) = r.ch.span(true, r.d);
    let half = r.ch.w / 2.0;
    let meta = r.meta.of(role::ZONE)?;
    let z = (r.ch.z, r.ch.z + r.ch.h);
    for (u0, u1, m) in r.pieces(lo, hi) {
        r.given(meta, |r| {
            interior_zone(&mut r.sink, &r.f, (u0, -half, u1, half), z, (&m, &r.ch.rec.name))
        })?;
    }
    Ok(())
}
