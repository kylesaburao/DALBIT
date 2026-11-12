//! A service head's top (`seoul_landscape.py:860`, `head_top`): the roof with brass lines along its south and north
//! edges, overhanging its eaves by a wall's thickness; the door (one bronze leaf hinged at the gap's low end, swinging
//! out; any player opens it); the lit sign over the door (서비스 출입구 over SERVICE ENTRANCE: dark letters on glowing
//! plates); and a glowing ceiling panel with its light over the opening. The roof and the sign's plates are cut clear
//! of the other owners by a joint; a plate that can't be is a recorded give-up.

use geom::{Vec2, Vec3};
use poly::Rect;
use poly::fit::clip_all;
use seoul_core::rows::names::SIGN_PLATE;
use seoul_core::rows::{GateSpec, LightSpec, Ref};

use crate::consts::base::{D_ROOF, D_SIGN_GAP, D_SIGN_H, D_SIGN_T, D_WALL};
use crate::consts::geom::MIN_PIECE;
use crate::consts::landscape::HEAD_SIGNS;
use crate::error::SiteError;
use crate::facts::{Face, Lost, PlanRect};
use crate::fills::out::{Course, Out};
use crate::fills::service_head::walls::Door;
use crate::names::rows::family;
use crate::names::rows::finish::{
    DOOR_SOUND, F_BRASS, F_BRONZE, F_DARK, F_GLOW, F_INK, FACE_BACK, FACE_FRONT, FACE_LEFT, FACE_RIGHT, FLAG_D, FLAG_N,
    FLAG_S, LOCKED_NO_SHADOW, PAVILION_LIGHT, SIGN_FONT,
};

/// `FACE_NORMAL[face]` (`seoul_landscape.py:822`): a yaw-0 plate's face toward the door's face.
#[must_use]
pub fn face_normal(face: Face) -> &'static str {
    match face {
        Face::W => FACE_LEFT,
        Face::S => FACE_BACK,
        Face::E => FACE_RIGHT,
        Face::N => FACE_FRONT,
    }
}

/// What a head's top reads.
#[derive(Clone, Copy, Debug)]
pub struct Top<'a> {
    /// The head's name (its door's gate model is it and `Door`).
    pub name: &'a str,
    /// The head's box.
    pub rect: PlanRect,
    /// The opening.
    pub opening: PlanRect,
    /// The door its walls left.
    pub door: Door,
    /// The walls' height.
    pub h: f64,
    /// The sides the roof overhangs.
    pub eaves: &'a [u8],
    /// The house joint.
    pub joint: f64,
    /// Kit.Detail's `BRASS_LINE`.
    pub brass_w: f64,
    /// Plan's `DOOR_H`.
    pub door_h: f64,
    /// The Meta row.
    pub meta: u32,
}

/// A yaw-0 rect.
fn rect(x: f64, y: f64, hu: f64, hv: f64) -> Rect {
    Rect::new(Vec2::new(x, y), hu, hv, 0.0)
}

/// The roof and its brass lines.
fn roof(o: &mut Out, t: &Top<'_>, owners: &[&[Vec2]]) -> Result<(), SiteError> {
    let [x0, y0, x1, y1] = t.rect;
    let (h, roof, bw) = (t.h, D_ROOF, t.brass_w);
    let over: Vec<f64> = (0..4)
        .map(|k| if t.eaves.contains(&k) { D_WALL } else { 0.0 })
        .collect();
    let (rx0, ry0, rx1, ry1) = (x0 - over[0], y0 - over[1], x1 + over[2], y1 + over[3]);
    let planned = rect(
        (rx0 + rx1) / 2.0,
        (ry0 + ry1) / 2.0,
        (rx1 - rx0) / 2.0,
        (ry1 - ry0) / 2.0,
    );
    let top = clip_all(&planned, owners, t.joint, MIN_PIECE)
        .ok_or_else(|| SiteError::Name(format!("{}'s roof: another owner's outline covers it", t.name)))?;
    let fam = family::SERVICE;
    o.part(&top, &Course::new(h, h + roof, F_DARK, fam, t.meta))?;
    let (cy, hv) = (top.centre.y, top.hv);
    for (side, y, edge) in [(1, cy - hv - bw / 2.0, ry0), (3, cy + hv + bw / 2.0, ry1)] {
        // not where the roof was cut short
        if t.eaves.contains(&side) && ((y - edge).abs() - bw / 2.0).abs() < t.joint {
            let line = Course::new(h + (roof - bw) / 2.0, h + (roof + bw) / 2.0, F_BRASS, fam, t.meta);
            o.part(&rect(top.centre.x, y, top.hu, bw / 2.0), &line.flags(LOCKED_NO_SHADOW))?;
        }
    }
    Ok(())
}

/// The door's leaf in its gate model and its gate.
fn leaf(o: &mut Out, t: &Top<'_>) -> Result<(), SiteError> {
    let Door { face, edge, g0, g1 } = t.door;
    let (width, mid) = (g1 - g0, (g0 + g1) / 2.0);
    let along_x = matches!(face, Face::S | Face::N);
    let out = if matches!(face, Face::E | Face::N) { 1.0 } else { -1.0 };
    let inner = edge - out * D_WALL / 2.0;
    let model = format!("{}{}", t.name, family::DOOR);
    let lt = 2.0 * D_SIGN_T;
    let (dh, j) = (t.door_h, t.joint);
    let (centre, size, hinge, at, open) = if along_x {
        let c = Vec3::new(mid, inner, dh / 2.0);
        (
            c,
            Vec3::new(width - j, lt, dh - j),
            Vec3::new(g0, inner, 0.0),
            (mid, inner),
            90.0 * out,
        )
    } else {
        let c = Vec3::new(inner, mid, dh / 2.0);
        (
            c,
            Vec3::new(lt, width - j, dh - j),
            Vec3::new(inner, g0, 0.0),
            (inner, mid),
            -90.0 * out,
        )
    };
    let carrier = o.leaf(&model, centre, size, F_BRONZE, t.meta)?;
    let model = o.model(&model)?;
    o.writer().gate(&GateSpec {
        model,
        hinge,
        width,
        centre: at,
        open_yaw: open,
        carrier: Ref::Local(carrier),
        sound: DOOR_SOUND,
    })?;
    Ok(())
}

/// The top into `o`, cut clear of `owners`: the sign plates it couldn't lay.
pub fn head_top(o: &mut Out, t: &Top<'_>, owners: &[&[Vec2]]) -> Result<Vec<Lost>, SiteError> {
    let [x0, y0, x1, y1] = t.rect;
    let op = t.opening;
    let (ox0, oy0, ox1, oy1) = (op[0].max(x0), op[1].max(y0), op[2].min(x1), op[3].min(y1));
    roof(o, t, owners)?;
    leaf(o, t)?;
    let Door { face, edge, .. } = t.door;
    let along_x = matches!(face, Face::S | Face::N);
    let out = if matches!(face, Face::E | Face::N) { 1.0 } else { -1.0 };
    let (sh, gap, st, w) = (D_SIGN_H, D_SIGN_GAP, D_SIGN_T, D_WALL);
    let glow = |z0, z1| Course::new(z0, z1, F_GLOW, family::SERVICE, t.meta).flags(LOCKED_NO_SHADOW);
    let mut lost = Vec::new();
    let mut z = t.h - gap;
    for text in HEAD_SIGNS {
        let r = if along_x {
            rect((x0 + x1) / 2.0, edge + out * st / 2.0, (x1 - x0) / 2.0 - w, st / 2.0)
        } else {
            rect(edge + out * st / 2.0, (y0 + y1) / 2.0, st / 2.0, (y1 - y0) / 2.0 - w)
        };
        match clip_all(&r, owners, t.joint, MIN_PIECE) {
            None => lost.push(Lost {
                name: format!("{}'s {text} sign", t.name),
                why: "another owner's outline lies across it".to_owned(),
            }),
            Some(q) => {
                let plate = o.part(&q, &glow(z - sh, z))?;
                o.writer()
                    .sign(Ref::Local(plate), face_normal(face), text, SIGN_FONT, F_INK, SIGN_PLATE)?;
            }
        }
        z -= sh + gap;
    }
    let flags = format!("{FLAG_D}{FLAG_N}{FLAG_S}");
    let panel = rect(
        (ox0 + ox1) / 2.0,
        (oy0 + oy1) / 2.0,
        (ox1 - ox0) / 2.0,
        (oy1 - oy0) / 2.0,
    );
    let light = o.part(&panel, &glow(t.h - st, t.h).flags(&flags))?;
    o.writer().light(
        Ref::Local(light),
        &LightSpec {
            class: PAVILION_LIGHT,
            face: "",
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: "",
            shadows: false,
            enabled: true,
        },
    )?;
    Ok(lost)
}
