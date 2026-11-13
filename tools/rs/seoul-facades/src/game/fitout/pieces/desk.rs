//! The desk with its props (the house's host desk: `init.luau` `Zones.Main.Hall`'s `Fitout.block` and
//! `Fitout.wordmark`, and `Hall.luau` `deskProps` on its top).

use std::f64::consts::TAU;

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_core::rows::names::LIGHT_KIT;

use super::planter::along;
use super::{DECOR, Frame, HALF, Layer, PROP, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::game::GameLight;
use crate::study::PieceTag;

/// The house values the desk reads, each `Kit.Detail.<name>` (the wash light's shadows aside).
const DETAIL: &str = "Detail";
/// `Kit.Light.WordmarkWash`: the wash's light kind.
const WASH_KIND: &str = "WordmarkWash";
/// `Kit.Light.WordmarkWash.Shadows`.
const WASH_SHADOWS: [&str; 3] = ["Light", WASH_KIND, "Shadows"];

/// The desk's `Kit.Detail` names, in [`DeskValues`]' order.
const NAMES: [&str; 30] = [
    "BRASS_LINE",
    "BRASS_LINE_D",
    "WORDMARK_W",
    "WORDMARK_H",
    "WORDMARK_T",
    "WORDMARK_DESK_Z",
    "WORDMARK_WASH_D",
    "CARRIER_T",
    "DESK_CELLS",
    "HOST_TABLET_STAND",
    "HOST_TABLET_STAND_H",
    "HOST_TABLET_W",
    "HOST_TABLET_D",
    "HOST_TABLET_T",
    "HOST_TABLET_TILT",
    "MAT_T",
    "SEAM_W",
    "PENPOT_R",
    "PENPOT_H",
    "PENS",
    "PEN_R",
    "PEN_L",
    "MINT_BOWL_R",
    "MINT_BOWL_H",
    "MINTS",
    "MINT_R",
    "MINT_H",
    "BELL_R",
    "BELL_H",
    "BELL_KNOB",
];
/// The rest of the desk's `Kit.Detail` names, in [`DeskValues`]' order after [`NAMES`].
const MENU_NAMES: [&str; 6] = [
    "MENU_HOLDER_W",
    "MENU_HOLDER_H",
    "MENU_L",
    "MENU_T",
    "MENU_W",
    "MENU_STAND",
];

/// The desk's values (`Kit.Detail`, and the wash's shadows from `Kit.Light`), studs, counts and degrees.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct DeskValues {
    /// `BRASS_LINE`: the brass line's height along the front's top edge.
    pub brass_line: f64,
    /// `BRASS_LINE_D`: its stand proud of the front.
    pub brass_line_d: f64,
    /// `WORDMARK_W`: the wordmark plate's width.
    pub wordmark_w: f64,
    /// `WORDMARK_H`: its height.
    pub wordmark_h: f64,
    /// `WORDMARK_T`: its thickness, proud of the front.
    pub wordmark_t: f64,
    /// `WORDMARK_DESK_Z`: its centre over the floor.
    pub wordmark_z: f64,
    /// `WORDMARK_WASH_D`: its wash light's carrier out from its face.
    pub wash_d: f64,
    /// `CARRIER_T`: the carrier's side.
    pub carrier_t: f64,
    /// `DESK_CELLS`: the top's cells (tablet, pen pot, mints, bell, menu holder).
    pub cells: f64,
    /// `HOST_TABLET_STAND`: the tablet stand's foot, square.
    pub stand: f64,
    /// `HOST_TABLET_STAND_H`: the stand's height to the tablet's middle.
    pub stand_h: f64,
    /// `HOST_TABLET_W`: the tablet's long side.
    pub tablet_w: f64,
    /// `HOST_TABLET_D`: its short side.
    pub tablet_d: f64,
    /// `HOST_TABLET_T`: its thickness.
    pub tablet_t: f64,
    /// `HOST_TABLET_TILT`: its lean back from flat toward the front, degrees.
    pub tablet_tilt: f64,
    /// `MAT_T`: the stand foot's thickness.
    pub mat_t: f64,
    /// `SEAM_W`: the stand's stem, square, and the menu holder's play round its menus.
    pub seam_w: f64,
    /// `PENPOT_R`: the pen pot's radius.
    pub penpot_r: f64,
    /// `PENPOT_H`: its height.
    pub penpot_h: f64,
    /// `PENS`: the pens in it.
    pub pens: f64,
    /// `PEN_R`: a pen's radius.
    pub pen_r: f64,
    /// `PEN_L`: a pen's top over the desk.
    pub pen_l: f64,
    /// `MINT_BOWL_R`: the mint bowl's radius.
    pub bowl_r: f64,
    /// `MINT_BOWL_H`: its height.
    pub bowl_h: f64,
    /// `MINTS`: the mints in it.
    pub mints: f64,
    /// `MINT_R`: a mint's radius.
    pub mint_r: f64,
    /// `MINT_H`: its height.
    pub mint_h: f64,
    /// `BELL_R`: the call bell's dome's radius.
    pub bell_r: f64,
    /// `BELL_H`: the dome's height.
    pub bell_h: f64,
    /// `BELL_KNOB`: the knob's radius and height, and the base's height.
    pub bell_knob: f64,
    /// `MENU_HOLDER_W`: the menu holder's length along the desk.
    pub holder_w: f64,
    /// `MENU_HOLDER_H`: its height.
    pub holder_h: f64,
    /// `MENU_L`: a menu's length (across the desk).
    pub menu_l: f64,
    /// `MENU_T`: a menu's thickness.
    pub menu_t: f64,
    /// `MENU_W`: a menu's width (its height, standing on edge).
    pub menu_w: f64,
    /// `MENU_STAND`: the menus in the holder.
    pub menus: f64,
    /// `Kit.Light.WordmarkWash.Shadows`: whether the wash casts shadows.
    pub wash_shadows: bool,
}

impl DeskValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        let mut n = [0.0; NAMES.len()];
        for (slot, name) in n.iter_mut().zip(NAMES) {
            print = print.fingerprint(&kit.fingerprint(&[DETAIL, name])?);
            *slot = kit.number(&[DETAIL, name])?;
        }
        let mut m = [0.0; MENU_NAMES.len()];
        for (slot, name) in m.iter_mut().zip(MENU_NAMES) {
            print = print.fingerprint(&kit.fingerprint(&[DETAIL, name])?);
            *slot = kit.number(&[DETAIL, name])?;
        }
        print = print.fingerprint(&kit.fingerprint(&WASH_SHADOWS)?);
        let [
            brass_line,
            brass_line_d,
            wordmark_w,
            wordmark_h,
            wordmark_t,
            wordmark_z,
            wash_d,
            carrier_t,
            cells,
            stand,
            stand_h,
            tablet_w,
            tablet_d,
            tablet_t,
            tablet_tilt,
            mat_t,
            seam_w,
            penpot_r,
            penpot_h,
            pens,
            pen_r,
            pen_l,
            bowl_r,
            bowl_h,
            mints,
            mint_r,
            mint_h,
            bell_r,
            bell_h,
            bell_knob,
        ] = n;
        let [holder_w, holder_h, menu_l, menu_t, menu_w, menus] = m;
        let values = Self {
            brass_line,
            brass_line_d,
            wordmark_w,
            wordmark_h,
            wordmark_t,
            wordmark_z,
            wash_d,
            carrier_t,
            cells,
            stand,
            stand_h,
            tablet_w,
            tablet_d,
            tablet_t,
            tablet_tilt,
            mat_t,
            seam_w,
            penpot_r,
            penpot_h,
            pens,
            pen_r,
            pen_l,
            bowl_r,
            bowl_h,
            mints,
            mint_r,
            mint_h,
            bell_r,
            bell_h,
            bell_knob,
            holder_w,
            holder_h,
            menu_l,
            menu_t,
            menu_w,
            menus,
            wash_shadows: kit.boolean(&WASH_SHADOWS)?,
        };
        Ok((values, print))
    }
}

/// The desk's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct DeskFinish {
    /// The desk and its kick (the house's `BlackStone`).
    pub body: FinishKey,
    /// The brass line, the tablet's stand, the call bell and every second pen (`Brass`).
    pub brass: FinishKey,
    /// The wordmark plate (`BlackStone`).
    pub plate: FinishKey,
    /// The wash light's hidden carrier (`Invisible`).
    pub carrier: FinishKey,
    /// The tablet (`Water`).
    pub tablet: FinishKey,
    /// The pen pot and the mint bowl (`BlackStone`).
    pub stone: FinishKey,
    /// The other pens (`Hood`).
    pub pen: FinishKey,
    /// The mints (`Ceramic`).
    pub mint: FinishKey,
    /// The menu holder (`Walnut`).
    pub holder: FinishKey,
    /// The menus (`Oak`).
    pub menu: FinishKey,
}

/// The props' cells, from the desk's left as its guests see it (`deskProps`' `xs[1]` to `xs[5]`): the tablet, the pen
/// pot, the mints, the bell and the menu holder.
const CELLS: [u32; 5] = [0, 1, 2, 3, 4];

/// The wordmark plate's row in a desk's rows (after the desk, its kick and the brass line): a caller hangs the
/// wordmark's sign on it.
pub const DESK_PLATE: usize = 3;

/// A desk with its props (the house's host desk), `length` along local x centred on the frame's origin and `depth`
/// along local y, its back (against a wall) at `-depth / 2` and its front, toward its guests, at `+depth / 2`, its
/// top at `height`:
/// - the desk (`Fitout.block`): a block on a kick [`PieceValues::kick_h`] high, set back [`PieceValues::kick_d`] at
///   the front and ends, with a brass line [`DeskValues::brass_line`] high along the front's top edge,
///   [`DeskValues::brass_line_d`] proud;
/// - the wordmark plate (`Fitout.wordmark`) [`DeskValues::wordmark_w`] by [`DeskValues::wordmark_h`], centred on the
///   front [`DeskValues::wordmark_z`] up and [`DeskValues::wordmark_t`] proud (row [`DESK_PLATE`]; its text is the
///   caller's sign), and its wash light's hidden carrier [`DeskValues::carrier_t`] square
///   [`DeskValues::wash_d`] out from the plate, with its `WordmarkWash` light;
/// - on the top (`deskProps`), in [`DeskValues::cells`] cells from the desk's left as its guests see it: the tablet on
///   its brass stand, its screen tipped [`DeskValues::tablet_tilt`] toward the front; the pen pot with its pens; the
///   stone bowl of mints; the brass call bell; the menu holder with its menus standing in it. The props are decor that
///   casts no shadow.
pub fn desk(
    frame: &Frame,
    length: f64,
    depth: f64,
    height: f64,
    finish: &DeskFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let d = &v.desk;
    let mut lay = Layer::new(frame, source, v);
    let (back, front) = (-depth * HALF, depth * HALF);
    let (left, right) = (-length * HALF, length * HALF);
    let k = v.kick_d;
    lay.add(
        Vec3::new(left, back, v.kick_h),
        Vec3::new(right, front, height),
        &finish.body,
        SOLID,
    )?;
    lay.add(
        Vec3::new(left + k, back, 0.0),
        Vec3::new(right - k, front - k, v.kick_h),
        &finish.body,
        SOLID,
    )?;
    lay.add(
        Vec3::new(left, front, height - d.brass_line),
        Vec3::new(right, front + d.brass_line_d, height),
        &finish.brass,
        DECOR,
    )?;
    let (w, h) = (d.wordmark_w * HALF, d.wordmark_h * HALF);
    let plate = lay.add(
        Vec3::new(-w, front, d.wordmark_z - h),
        Vec3::new(w, front + d.wordmark_t, d.wordmark_z + h),
        &finish.plate,
        DECOR,
    )?;
    debug_assert_eq!(plate, DESK_PLATE, "the plate's row");
    let wash = Vec3::new(0.0, front + d.wordmark_t + d.wash_d, d.wordmark_z);
    let t = Vec3::new(d.carrier_t, d.carrier_t, d.carrier_t) * HALF;
    let carrier = lay.add(wash - t, wash + t, &finish.carrier, PROP)?;
    let mut out = props(lay, [left, right], height, finish, v)?;
    let at = out.rows[carrier].part.centre;
    out.lights.push(GameLight {
        class: format!("{LIGHT_KIT}{WASH_KIND}"),
        part: carrier,
        face: String::new(),
        range: 0.0,
        angle: 0.0,
        brightness: 0.0,
        colour: String::new(),
        shadows: d.wash_shadows,
        enabled: true,
        at,
    });
    Ok(out)
}

/// The props on the top (`deskProps`) at `z`, over the desk from `span[0]` to `span[1]` along local x: the house lays
/// them west to east facing south, so with its front at local +y they run from local +x down.
fn props(mut lay: Layer<'_>, span: [f64; 2], z: f64, finish: &DeskFinish, v: &PieceValues) -> Result<PieceOut> {
    let d = &v.desk;
    let cell = (span[1] - span[0]) / d.cells;
    let [tablet, pot, mints, bell, menus] = CELLS.map(|i| span[1] - (f64::from(i) + HALF) * cell);
    let zf = block(
        &mut lay,
        Vec3::new(tablet, 0.0, z),
        [d.stand, d.stand, d.mat_t],
        &finish.brass,
    )?;
    block(
        &mut lay,
        Vec3::new(tablet, 0.0, zf),
        [d.seam_w, d.seam_w, d.stand_h],
        &finish.brass,
    )?;
    let (s, c) = d.tablet_tilt.to_radians().sin_cos();
    lay.solid(
        Shape::Box,
        Vec3::new(tablet, 0.0, zf + d.stand_h),
        [Vec3::X, Vec3::new(0.0, c, -s), Vec3::new(0.0, s, c)],
        [d.tablet_w, d.tablet_d, d.tablet_t],
        &finish.tablet,
        PROP,
    )?;
    let zp = disc(&mut lay, Vec3::new(pot, 0.0, z), d.penpot_r, d.penpot_h, &finish.stone)?;
    for k in 1..=d.pens as u32 {
        let o = round(f64::from(k), d.pens) * (d.penpot_r * HALF);
        let foot = Vec3::new(pot + o.x, o.y, zp - d.penpot_h * HALF);
        let top = Vec3::new(pot + 2.0 * o.x, 2.0 * o.y, z + d.pen_l);
        let pen = if k.is_multiple_of(2) {
            &finish.brass
        } else {
            &finish.pen
        };
        let along_pen = top - foot;
        lay.solid(
            Shape::Cyl,
            (foot + top) * HALF,
            along(along_pen.normalise().unwrap_or(Vec3::Z)),
            [along_pen.length(), 2.0 * d.pen_r, 2.0 * d.pen_r],
            pen,
            PROP,
        )?;
    }
    let zb = disc(&mut lay, Vec3::new(mints, 0.0, z), d.bowl_r, d.bowl_h, &finish.stone)?;
    for k in 1..=d.mints as u32 {
        let o = round(f64::from(k), d.mints) * (d.bowl_r * HALF);
        disc(
            &mut lay,
            Vec3::new(mints + o.x, o.y, zb),
            d.mint_r,
            d.mint_h,
            &finish.mint,
        )?;
    }
    let zl = disc(
        &mut lay,
        Vec3::new(bell, 0.0, z),
        d.bell_r + v.collar_d,
        d.bell_knob,
        &finish.brass,
    )?;
    let zd = disc(&mut lay, Vec3::new(bell, 0.0, zl), d.bell_r, d.bell_h, &finish.brass)?;
    disc(
        &mut lay,
        Vec3::new(bell, 0.0, zd),
        d.bell_knob,
        d.bell_knob,
        &finish.brass,
    )?;
    let holder = [d.holder_w, d.menu_l + 2.0 * d.seam_w, d.holder_h];
    let zh = block(&mut lay, Vec3::new(menus, 0.0, z), holder, &finish.holder)?;
    let step = d.holder_w / d.menus;
    for i in 0..d.menus as u32 {
        let x = menus + d.holder_w * HALF - (f64::from(i) + HALF) * step;
        block(
            &mut lay,
            Vec3::new(x, 0.0, zh - d.holder_h * HALF),
            [d.menu_t, d.menu_l, d.menu_w],
            &finish.menu,
        )?;
    }
    Ok(lay.finish())
}

/// The local direction of the `k`th of `n` turns round the compass (`deskProps`' `TURN * k / n`), its house plan angle
/// taken through the desk's half turn.
fn round(k: f64, n: f64) -> Vec3 {
    let (s, c) = (TAU * k / n).sin_cos();
    Vec3::new(-c, -s, 0.0)
}

/// A prop block (`Props.block`) standing on `foot` (its base's centre), `size` along local x, y and up; returns its
/// top.
fn block(lay: &mut Layer<'_>, foot: Vec3, size: [f64; 3], finish: &FinishKey) -> Result<f64> {
    let [sx, sy, sz] = size;
    let half = Vec3::new(sx * HALF, sy * HALF, 0.0);
    lay.add(foot - half, foot + half + Vec3::Z * sz, finish, PROP)?;
    Ok(foot.z + sz)
}

/// A prop disc (`Props.disc`): an upright cylinder `r` round and `h` high standing on `foot`; returns its top.
fn disc(lay: &mut Layer<'_>, foot: Vec3, r: f64, h: f64, finish: &FinishKey) -> Result<f64> {
    lay.solid(
        Shape::Cyl,
        foot + Vec3::Z * (h * HALF),
        [Vec3::Z, Vec3::X, Vec3::Y],
        [h, 2.0 * r, 2.0 * r],
        finish,
        PROP,
    )?;
    Ok(foot.z + h)
}
