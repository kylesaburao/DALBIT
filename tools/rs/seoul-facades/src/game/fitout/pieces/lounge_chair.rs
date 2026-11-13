//! The house lounge chair (`Fitout.luau` `loungeChair`, A13 rolled arms, A14 throws, A5 cushions), ported once for
//! the pieces built on it: the sofa ([`super::sofa`]) and the armchair ([`super::armchair`]). Its values are
//! [`LoungeValues`], read from Kit.
//!
//! A chair `width` along local x centred on the frame's origin and `depth` along local y, its back at `-depth / 2`
//! and its front, which its sitters face, at `+depth / 2`, from its floor up to `Kit.Plan.LOUNGE_SOFA_H`:
//! - four trim sabots under a toe [`PieceValues::kick_d`] in all round and [`PieceValues::kick_h`] high, the frame
//!   body over the whole rect up to the cushions, and the back [`LoungeValues::back_t`] deep;
//! - an arm on each side ([`Lounge::arm_w`] wide, its top at [`LoungeValues::arm_h`]): its body, a roll along its
//!   top, a front panel [`LoungeValues::door_t`] proud of the chair's front and a piping welt round the roll's seam,
//!   [`LoungeValues::welt_d`] proud of the arm;
//! - [`Lounge::seats`] seats side by side between the arms, each an A5 cushion (its body, its top panel the Seat, a
//!   welt at the seam and one at the foot), a back cushion [`LoungeValues::back_pad_t`] thick on a welt plate,
//!   tufted with [`Lounge::tuft`] and with a throw leaning on it with [`Lounge::throw`].
//!
//! So its footprint is the rect grown [`LoungeValues::welt_d`] at each side (the arm welts) and
//! [`LoungeValues::door_t`] at the front (the arm fronts).

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::{Kit, KitError};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::{DECOR, Frame, HALF, Layer, PieceOut, PieceValues, SEAT, SOLID};
use crate::Result;
use crate::study::PieceTag;

/// Two: the sides of a sabot round its leg's foot, and a radius's diameter.
const TWO: f64 = 2.0;

/// `Kit.Detail.CUSHION_T`.
const CUSHION_T: [&str; 2] = ["Detail", "CUSHION_T"];
/// `Kit.Detail.SOFA_BACK_T`.
const SOFA_BACK_T: [&str; 2] = ["Detail", "SOFA_BACK_T"];
/// `Kit.Detail.SOFA_ARM_W`.
const SOFA_ARM_W: [&str; 2] = ["Detail", "SOFA_ARM_W"];
/// `Kit.Detail.SOFA_ARM_H`.
const SOFA_ARM_H: [&str; 2] = ["Detail", "SOFA_ARM_H"];
/// `Kit.Detail.DOOR_T`.
const DOOR_T: [&str; 2] = ["Detail", "DOOR_T"];
/// `Kit.Detail.WELT_D`.
const WELT_D: [&str; 2] = ["Detail", "WELT_D"];
/// `Kit.Detail.WELT_H`.
const WELT_H: [&str; 2] = ["Detail", "WELT_H"];
/// `Kit.Detail.CUSHION_TOP_GAP`.
const CUSHION_TOP_GAP: [&str; 2] = ["Detail", "CUSHION_TOP_GAP"];
/// `Kit.Detail.BACK_PAD_T`.
const BACK_PAD_T: [&str; 2] = ["Detail", "BACK_PAD_T"];
/// `Kit.Detail.SEAM_W`.
const SEAM_W: [&str; 2] = ["Detail", "SEAM_W"];
/// `Kit.Detail.PANEL_T`.
const PANEL_T: [&str; 2] = ["Detail", "PANEL_T"];
/// `Kit.Detail.TUFT_PITCH`.
const TUFT_PITCH: [&str; 2] = ["Detail", "TUFT_PITCH"];
/// `Kit.Detail.TUFT_D`.
const TUFT_D: [&str; 2] = ["Detail", "TUFT_D"];
/// `Kit.Detail.TUFT_R`.
const TUFT_R: [&str; 2] = ["Detail", "TUFT_R"];
/// `Kit.Detail.THROW`.
const THROW: [&str; 2] = ["Detail", "THROW"];
/// `Kit.Detail.THROW_T`.
const THROW_T: [&str; 2] = ["Detail", "THROW_T"];
/// `Kit.Plan.LOUNGE_SOFA_H`.
const LOUNGE_SOFA_H: [&str; 2] = ["Plan", "LOUNGE_SOFA_H"];
/// `Kit.Detail.WAIT_ARMCHAIR_SEATS`.
const WAIT_ARMCHAIR_SEATS: [&str; 2] = ["Detail", "WAIT_ARMCHAIR_SEATS"];
/// `Kit.Detail.WAIT_ARM_W`.
const WAIT_ARM_W: [&str; 2] = ["Detail", "WAIT_ARM_W"];
/// Every path the values read, for their fingerprint.
const PATHS: [[&str; 2]; 19] = [
    CUSHION_T,
    SOFA_BACK_T,
    SOFA_ARM_W,
    SOFA_ARM_H,
    DOOR_T,
    WELT_D,
    WELT_H,
    CUSHION_TOP_GAP,
    BACK_PAD_T,
    SEAM_W,
    PANEL_T,
    TUFT_PITCH,
    TUFT_D,
    TUFT_R,
    THROW,
    THROW_T,
    LOUNGE_SOFA_H,
    WAIT_ARMCHAIR_SEATS,
    WAIT_ARM_W,
];

/// The lounge chair's values (`Kit.Detail`, `Kit.Plan`), studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LoungeValues {
    /// `CUSHION_T`: a seat cushion's thickness, its top at the seat.
    pub cushion_t: f64,
    /// `SOFA_BACK_T`: the back's depth.
    pub back_t: f64,
    /// `SOFA_ARM_W`: a sofa's arm width.
    pub arm_w: f64,
    /// `SOFA_ARM_H`: an arm's top over the floor.
    pub arm_h: f64,
    /// `DOOR_T`: an arm front's thickness, proud of the chair's front.
    pub door_t: f64,
    /// `WELT_D`: a welt's reach past what it rounds.
    pub welt_d: f64,
    /// `WELT_H`: a welt band's height.
    pub welt_h: f64,
    /// `CUSHION_TOP_GAP`: a back cushion's top under the back's.
    pub cushion_top_gap: f64,
    /// `BACK_PAD_T`: a back cushion's thickness.
    pub back_pad_t: f64,
    /// `SEAM_W`: the gap between two seats' cushions.
    pub seam_w: f64,
    /// `PANEL_T`: a cushion's top panel (the Seat) thickness.
    pub panel_t: f64,
    /// `TUFT_PITCH`: the tufting's target spacing.
    pub tuft_pitch: f64,
    /// `TUFT_D`: a tuft button's reach out of its cushion.
    pub tuft_d: f64,
    /// `TUFT_R`: a tuft button's radius.
    pub tuft_r: f64,
    /// `THROW`: a throw cushion's side.
    pub throw: f64,
    /// `THROW_T`: a throw cushion's thickness (it leans back by `atan(THROW_T / THROW)`).
    pub throw_t: f64,
    /// `Kit.Plan.LOUNGE_SOFA_H`: the back's top over the floor.
    pub back_z: f64,
    /// `WAIT_ARMCHAIR_SEATS`: an armchair's seats.
    pub armchair_seats: u32,
    /// `WAIT_ARM_W`: an armchair's arm width.
    pub armchair_arm_w: f64,
}

impl LoungeValues {
    /// Reads them from `kit`, adding their text's fingerprint to `print`.
    pub(super) fn read(
        kit: &Kit,
        print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), KitError> {
        let mut print = print;
        for path in &PATHS {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let values = Self {
            cushion_t: kit.number(&CUSHION_T)?,
            back_t: kit.number(&SOFA_BACK_T)?,
            arm_w: kit.number(&SOFA_ARM_W)?,
            arm_h: kit.number(&SOFA_ARM_H)?,
            door_t: kit.number(&DOOR_T)?,
            welt_d: kit.number(&WELT_D)?,
            welt_h: kit.number(&WELT_H)?,
            cushion_top_gap: kit.number(&CUSHION_TOP_GAP)?,
            back_pad_t: kit.number(&BACK_PAD_T)?,
            seam_w: kit.number(&SEAM_W)?,
            panel_t: kit.number(&PANEL_T)?,
            tuft_pitch: kit.number(&TUFT_PITCH)?,
            tuft_d: kit.number(&TUFT_D)?,
            tuft_r: kit.number(&TUFT_R)?,
            throw: kit.number(&THROW)?,
            throw_t: kit.number(&THROW_T)?,
            back_z: kit.number(&LOUNGE_SOFA_H)?,
            armchair_seats: kit.number(&WAIT_ARMCHAIR_SEATS)? as u32,
            armchair_arm_w: kit.number(&WAIT_ARM_W)?,
        };
        Ok((values, print))
    }
}

/// The lounge chair's finishes (the house waiting lounge's: oak frame, brass trim, the seat fabric, its piping).
#[derive(Clone, Debug, PartialEq)]
pub struct LoungeFinish {
    /// The toe and body.
    pub frame: FinishKey,
    /// The sabots.
    pub trim: FinishKey,
    /// The back, arms, cushions and the Seats.
    pub seat: FinishKey,
    /// The welts and tufts.
    pub piping: FinishKey,
    /// The throws.
    pub throw: FinishKey,
}

/// A lounge chair's options (`loungeChair`'s `opts`, as the sofa and armchair set them).
#[derive(Clone, Copy, Debug, PartialEq)]
pub(super) struct Lounge {
    /// The seats side by side between the arms.
    pub seats: u32,
    /// An arm's width.
    pub arm_w: f64,
    /// A throw on each back cushion.
    pub throw: bool,
    /// Tufts on each back cushion.
    pub tuft: bool,
}

/// A plan rect in the chair's frame.
#[derive(Clone, Copy, Debug)]
struct Rect {
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
}

impl Rect {
    /// `r` grown by `d` all round (`d` negative shrinks it).
    fn grown(self, d: f64) -> Self {
        Self {
            x0: self.x0 - d,
            y0: self.y0 - d,
            x1: self.x1 + d,
            y1: self.y1 + d,
        }
    }

    /// Its low corner at `z`.
    fn lo(self, z: f64) -> Vec3 {
        Vec3::new(self.x0, self.y0, z)
    }

    /// Its high corner at `z`.
    fn hi(self, z: f64) -> Vec3 {
        Vec3::new(self.x1, self.y1, z)
    }

    /// Its middle at `z`.
    fn mid(self, z: f64) -> Vec3 {
        Vec3::new((self.x0 + self.x1) * HALF, (self.y0 + self.y1) * HALF, z)
    }
}

/// A Cyl's axes with its axis along local y (a roll along an arm, a tuft out of a back cushion).
const ALONG_Y: [Vec3; 3] = [Vec3::Y, Vec3::new(-1.0, 0.0, 0.0), Vec3::Z];

/// A lounge chair (the module doc) `width` by `depth` in `frame`, with `opts`, `finish` and the house values `v`.
pub(super) fn lounge_chair(
    frame: &Frame,
    width: f64,
    depth: f64,
    opts: &Lounge,
    finish: &LoungeFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let l = &v.lounge;
    let mut lay = Layer::new(frame, source, v);
    let r = Rect {
        x0: -width * HALF,
        y0: -depth * HALF,
        x1: width * HALF,
        y1: depth * HALF,
    };
    let zc = v.seat_z - l.cushion_t;
    let zk = v.sabot_h + v.kick_h;
    let toe = r.grown(-v.kick_d);
    lay.add(toe.lo(v.sabot_h), toe.hi(zk), &finish.frame, SOLID)?;
    let sb = v.stool_leg_foot + TWO * v.collar_d;
    for x in [toe.x0, toe.x1 - sb] {
        for y in [toe.y0, toe.y1 - sb] {
            lay.add(
                Vec3::new(x, y, 0.0),
                Vec3::new(x + sb, y + sb, v.sabot_h),
                &finish.trim,
                SOLID,
            )?;
        }
    }
    lay.add(r.lo(zk), r.hi(zc), &finish.frame, SOLID)?;
    lay.add(
        r.lo(zc),
        Vec3::new(r.x1, r.y0 + l.back_t, l.back_z),
        &finish.seat,
        SOLID,
    )?;
    let front = Rect {
        y0: r.y0 + l.back_t,
        ..r
    };
    arms(&mut lay, front, opts.arm_w, [zk, zc], finish, v)?;
    let seat = Rect {
        x0: front.x0 + opts.arm_w,
        x1: front.x1 - opts.arm_w,
        ..front
    };
    for i in 0..opts.seats {
        let w = (seat.x1 - seat.x0) / f64::from(opts.seats);
        let (b0, b1) = (seat.x0 + f64::from(i) * w, seat.x0 + f64::from(i + 1) * w);
        sitting(&mut lay, seat, [b0, b1], zc, opts, finish, v)?;
    }
    Ok(lay.finish())
}

/// The two arms on `front` (the rect before the back), `aw` wide: each its body from `zc` to its roll's middle, the
/// roll, its front panel from `zk` to the arm's top and the welt round the roll's seam.
fn arms(
    lay: &mut Layer<'_>,
    front: Rect,
    aw: f64,
    [zk, zc]: [f64; 2],
    f: &LoungeFinish,
    v: &PieceValues,
) -> Result<()> {
    let l = &v.lounge;
    let z_arm = l.arm_h;
    let zr = z_arm - aw * HALF;
    for x0 in [front.x0, front.x1 - aw] {
        let q = Rect {
            x0,
            x1: x0 + aw,
            ..front
        };
        lay.add(q.lo(zc), q.hi(zr), &f.seat, SOLID)?;
        lay.solid(Shape::Cyl, q.mid(zr), ALONG_Y, [q.y1 - q.y0, aw, aw], &f.seat, SOLID)?;
        lay.add(
            Vec3::new(q.x0, q.y1, zk),
            Vec3::new(q.x1, q.y1 + l.door_t, z_arm),
            &f.seat,
            SOLID,
        )?;
        let welt = q.grown(l.welt_d);
        lay.add(
            welt.lo(zr - l.welt_h * HALF),
            welt.hi(zr + l.welt_h * HALF),
            &f.piping,
            DECOR,
        )?;
    }
    Ok(())
}

/// One seat between `b0` and `b1` along `seat` (the rect between the arms): its A5 cushion from `zc` to the seat
/// (`Furniture.cushion`), its back cushion and welt plate, its tufts and its throw.
fn sitting(
    lay: &mut Layer<'_>,
    seat: Rect,
    [b0, b1]: [f64; 2],
    zc: f64,
    opts: &Lounge,
    f: &LoungeFinish,
    v: &PieceValues,
) -> Result<()> {
    let l = &v.lounge;
    let h = l.seam_w * HALF;
    let z_seat = v.seat_z;
    let z_cush = l.back_z - l.cushion_top_gap;
    let q = Rect {
        x0: b0 + h,
        y0: seat.y0 + l.back_pad_t,
        x1: b1 - h,
        y1: seat.y1,
    };
    let zp = z_seat - l.panel_t;
    lay.add(q.lo(zc), q.hi(zp), &f.seat, SOLID)?;
    lay.add(q.lo(zp), q.hi(z_seat), &f.seat, SEAT)?;
    let welt = q.grown(l.welt_d);
    lay.add(
        welt.lo(zp - l.welt_h * HALF),
        welt.hi(zp + l.welt_h * HALF),
        &f.piping,
        DECOR,
    )?;
    let foot = zc + v.coplanar_set;
    lay.add(welt.lo(foot), welt.hi(foot + l.welt_h), &f.piping, DECOR)?;
    let bq = Rect {
        y0: seat.y0,
        y1: seat.y0 + l.back_pad_t,
        ..q
    };
    lay.add(bq.lo(z_seat), bq.hi(z_cush), &f.seat, SOLID)?;
    let w = l.welt_d;
    let plate = Rect {
        x0: bq.x0 - w,
        y0: bq.y0 + w,
        x1: bq.x1 + w,
        y1: bq.y1 - w,
    };
    lay.add(plate.lo(z_seat - w), plate.hi(z_cush + w), &f.piping, DECOR)?;
    if opts.tuft {
        tufts(lay, bq, [z_seat, z_cush], f, v)?;
    }
    if opts.throw {
        let tilt = l.throw_t.atan2(l.throw);
        let (s, c) = tilt.sin_cos();
        let axes = [Vec3::X, Vec3::new(0.0, c, s), Vec3::new(0.0, -s, c)];
        let centre = Vec3::new(
            (bq.x0 + bq.x1) * HALF,
            bq.y1 + l.throw_t * HALF,
            z_seat + l.throw * HALF,
        );
        lay.solid(Shape::Box, centre, axes, [l.throw, l.throw_t, l.throw], &f.throw, DECOR)?;
    }
    Ok(())
}

/// Tuft buttons on the front of back cushion `bq` from `z0` to `z1` (`Fitout.tufts`): as many columns and rows as are
/// nearest [`LoungeValues::tuft_pitch`] apart (at least one each), evenly over the face.
fn tufts(lay: &mut Layer<'_>, bq: Rect, [z0, z1]: [f64; 2], f: &LoungeFinish, v: &PieceValues) -> Result<()> {
    let l = &v.lounge;
    let cols = ((bq.x1 - bq.x0) / l.tuft_pitch).round().max(1.0) as u32;
    let rows = ((z1 - z0) / l.tuft_pitch).round().max(1.0) as u32;
    let y = bq.y1 + l.tuft_d * HALF;
    let d = TWO * l.tuft_r;
    for i in 0..cols {
        let x = bq.x0 + (f64::from(i) + HALF) * (bq.x1 - bq.x0) / f64::from(cols);
        for j in 0..rows {
            let z = z0 + (f64::from(j) + HALF) * (z1 - z0) / f64::from(rows);
            lay.solid(
                Shape::Cyl,
                Vec3::new(x, y, z),
                ALONG_Y,
                [l.tuft_d, d, d],
                &f.piping,
                DECOR,
            )?;
        }
    }
    Ok(())
}
