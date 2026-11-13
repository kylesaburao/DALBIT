//! The console with its moon jar (`Circulation.luau` `hallConsole` and `moonJar`): the lift lobby's slatted console
//! against a wall, a stone top over it, and the moon jar standing on the top.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::{DECOR, Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::game::RowFlags;
use crate::study::PieceTag;

/// `Kit.LiftHall.SLAT_W`.
const SLAT_W: [&str; 2] = ["LiftHall", "SLAT_W"];
/// `Kit.LiftHall.SLAT_D`.
const SLAT_D: [&str; 2] = ["LiftHall", "SLAT_D"];
/// `Kit.LiftHall.SLAT_PITCH`.
const SLAT_PITCH: [&str; 2] = ["LiftHall", "SLAT_PITCH"];
/// `Kit.LiftHall.CLAD_D`.
const CLAD_D: [&str; 2] = ["LiftHall", "CLAD_D"];
/// `Kit.LiftHall.JAR_D`.
const JAR_D: [&str; 2] = ["LiftHall", "JAR_D"];
/// `Kit.LiftHall.JAR_FOOT`.
const JAR_FOOT: [&str; 2] = ["LiftHall", "JAR_FOOT"];
/// `Kit.LiftHall.JAR_FOOT_H`.
const JAR_FOOT_H: [&str; 2] = ["LiftHall", "JAR_FOOT_H"];
/// `Kit.LiftHall.JAR_MOUTH`.
const JAR_MOUTH: [&str; 2] = ["LiftHall", "JAR_MOUTH"];
/// `Kit.LiftHall.JAR_NECK_H`.
const JAR_NECK_H: [&str; 2] = ["LiftHall", "JAR_NECK_H"];
/// `Kit.LiftHall.JAR_LIP`.
const JAR_LIP: [&str; 2] = ["LiftHall", "JAR_LIP"];
/// `Kit.LiftHall.JAR_LIP_H`.
const JAR_LIP_H: [&str; 2] = ["LiftHall", "JAR_LIP_H"];

/// The console's and its jar's values (`Kit.LiftHall`), studs and fractions.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ConsoleValues {
    /// `SLAT_W`: a slat's width.
    pub slat_w: f64,
    /// `SLAT_D`: a slat's depth, and an end panel's thickness.
    pub slat_d: f64,
    /// `SLAT_PITCH`: the slats' pitch, about.
    pub slat_pitch: f64,
    /// `CLAD_D`: the wall cladding's depth; the jar stands half of it toward the front of the top's middle.
    pub clad_d: f64,
    /// `JAR_D`: the jar's body across.
    pub jar_d: f64,
    /// `JAR_FOOT`: the foot ring across, over the body's.
    pub jar_foot: f64,
    /// `JAR_FOOT_H`: the foot ring's height.
    pub jar_foot_h: f64,
    /// `JAR_MOUTH`: the neck across, over the body's.
    pub jar_mouth: f64,
    /// `JAR_NECK_H`: the neck's rise from the body to the lip's top.
    pub jar_neck_h: f64,
    /// `JAR_LIP`: the lip's roll proud of the neck.
    pub jar_lip: f64,
    /// `JAR_LIP_H`: the lip's height.
    pub jar_lip_h: f64,
}

impl ConsoleValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        let paths = [
            SLAT_W, SLAT_D, SLAT_PITCH, CLAD_D, JAR_D, JAR_FOOT, JAR_FOOT_H, JAR_MOUTH, JAR_NECK_H, JAR_LIP, JAR_LIP_H,
        ];
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let values = Self {
            slat_w: kit.number(&SLAT_W)?,
            slat_d: kit.number(&SLAT_D)?,
            slat_pitch: kit.number(&SLAT_PITCH)?,
            clad_d: kit.number(&CLAD_D)?,
            jar_d: kit.number(&JAR_D)?,
            jar_foot: kit.number(&JAR_FOOT)?,
            jar_foot_h: kit.number(&JAR_FOOT_H)?,
            jar_mouth: kit.number(&JAR_MOUTH)?,
            jar_neck_h: kit.number(&JAR_NECK_H)?,
            jar_lip: kit.number(&JAR_LIP)?,
            jar_lip_h: kit.number(&JAR_LIP_H)?,
        };
        Ok((values, print))
    }
}

/// The console's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct ConsoleFinish {
    /// The kick (the house's `LiftHallStone`).
    pub kick: FinishKey,
    /// The end panels and the slats (`LiftHallWalnut`).
    pub timber: FinishKey,
    /// The body behind the slats (`LiftHallBacking`).
    pub backing: FinishKey,
    /// The top (`LiftHallFloor`).
    pub top: FinishKey,
    /// The jar: its foot, body, neck and lip (`LiftHallJar`).
    pub jar: FinishKey,
    /// The jar's mouth, its dark inside (`LiftHallJarMouth`).
    pub mouth: FinishKey,
}

/// A console with its moon jar (`Circulation.luau` `hallConsole`, then `moonJar` on its top), `length` along local x
/// centred on the frame's origin and `depth` along local y, its back (against a wall) at `-depth / 2` and its front at
/// `+depth / 2`, its top at `height`:
/// - a top [`PieceValues::ledge_t`] thick over the whole footprint; under it, set back [`PieceValues::recess`] at the
///   front and ends so the top casts a shadow line, an end panel [`ConsoleValues::slat_d`] thick at each end and
///   between them slats [`ConsoleValues::slat_w`] wide and [`ConsoleValues::slat_d`] deep at about
///   [`ConsoleValues::slat_pitch`] (at least one) on a backing body; all on a kick [`PieceValues::kick_h`] high, set
///   back [`PieceValues::kick_d`] at the front and ends;
/// - on the top, at its middle along local x and [`ConsoleValues::clad_d`] / 2 in front of its middle across (clear of
///   the wall's hanji panel frame), the jar: a ball [`ConsoleValues::jar_d`] across on a foot ring
///   [`ConsoleValues::jar_foot`] of it across and [`ConsoleValues::jar_foot_h`] high, sunk so its surface meets the
///   ring's rim; a neck [`ConsoleValues::jar_mouth`] of it across rising [`ConsoleValues::jar_neck_h`] from where it
///   meets the ball, a lip [`ConsoleValues::jar_lip`] proud round its top and the mouth's dark inside
///   [`PieceValues::coplanar_set`] over the lip, inside the roll. The jar is decor.
pub fn console(
    frame: &Frame,
    length: f64,
    depth: f64,
    height: f64,
    finish: &ConsoleFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let c = &v.console;
    let mut lay = Layer::new(frame, source, v);
    let (back, front) = (-depth * HALF, depth * HALF);
    // The house builds from its west end; a half turn brings its south front to local +y, so its west end is local +x.
    let (east, west) = (-length * HALF, length * HALF);
    let (z_kick, z_body) = (v.kick_h, height - v.ledge_t);
    let k = v.kick_d;
    lay.add(
        Vec3::new(east + k, back, 0.0),
        Vec3::new(west - k, front - k, z_kick),
        &finish.kick,
        SOLID,
    )?;
    let (x0, x1, yf) = (west - v.recess, east + v.recess, front - v.recess);
    for (e0, e1) in [(x0 - c.slat_d, x0), (x1, x1 + c.slat_d)] {
        lay.add(
            Vec3::new(e0, back, z_kick),
            Vec3::new(e1, yf, z_body),
            &finish.timber,
            SOLID,
        )?;
    }
    let (a0, a1) = (x0 - c.slat_d, x1 + c.slat_d);
    lay.add(
        Vec3::new(a1, back, z_kick),
        Vec3::new(a0, yf - c.slat_d, z_body),
        &finish.backing,
        SOLID,
    )?;
    let n = slat_count(a0 - a1, c.slat_pitch);
    let (pitch, h) = ((a0 - a1) / f64::from(n), c.slat_w * HALF);
    for i in 0..n {
        let a = a0 - (f64::from(i) + HALF) * pitch;
        lay.add(
            Vec3::new(a - h, yf - c.slat_d, z_kick),
            Vec3::new(a + h, yf, z_body),
            &finish.timber,
            SOLID,
        )?;
    }
    lay.add(
        Vec3::new(east, back, z_body),
        Vec3::new(west, front, height),
        &finish.top,
        SOLID,
    )?;
    jar(&mut lay, Vec3::new(0.0, c.clad_d * HALF, height), finish, v)?;
    Ok(lay.finish())
}

/// The slats about `pitch` apart across `span` (`hallConsole`'s rule: the nearest whole number), at least one.
fn slat_count(span: f64, pitch: f64) -> u32 {
    (span / pitch).round().max(1.0) as u32
}

/// The moon jar (`moonJar`) standing at local `at` (its foot's centre on the surface under it).
fn jar(lay: &mut Layer<'_>, at: Vec3, finish: &ConsoleFinish, v: &PieceValues) -> Result<()> {
    let c = &v.console;
    let rb = c.jar_d * HALF;
    let (rf, rm) = (rb * c.jar_foot, rb * c.jar_mouth);
    let z_foot = at.z + c.jar_foot_h;
    disc(lay, at, rf, c.jar_foot_h, &finish.jar, DECOR)?;
    let zc = z_foot - (rb - (rb * rb - rf * rf).sqrt()) + rb;
    lay.solid(
        Shape::Ball,
        Vec3::new(at.x, at.y, zc),
        [Vec3::X, Vec3::Y, Vec3::Z],
        [c.jar_d; 3],
        &finish.jar,
        DECOR,
    )?;
    let z_neck = zc + (rb * rb - rm * rm).sqrt();
    let z_lip = z_neck + c.jar_neck_h;
    let on = |z: f64| Vec3::new(at.x, at.y, z);
    disc(lay, on(z_neck), rm, c.jar_neck_h - c.jar_lip_h, &finish.jar, DECOR)?;
    disc(
        lay,
        on(z_lip - c.jar_lip_h),
        rm + c.jar_lip,
        c.jar_lip_h,
        &finish.jar,
        DECOR,
    )?;
    disc(lay, on(z_lip), rm - c.jar_lip, v.coplanar_set, &finish.mouth, DECOR)?;
    Ok(())
}

/// An upright cylinder (`Kit.cylinder`, `Props.disc`) `r` round and `h` high standing on local `foot`, with `finish`
/// and `flags`; sized by its height, so a part exactly at the floor stays at it. Returns its top.
pub(super) fn disc(
    lay: &mut Layer<'_>,
    foot: Vec3,
    r: f64,
    h: f64,
    finish: &FinishKey,
    flags: RowFlags,
) -> Result<f64> {
    lay.solid(
        Shape::Cyl,
        foot + Vec3::Z * (h * HALF),
        [Vec3::Z, Vec3::X, Vec3::Y],
        [h, 2.0 * r, 2.0 * r],
        finish,
        flags,
    )?;
    Ok(foot.z + h)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_slat_count_is_the_nearest_whole_and_at_least_one() {
        assert_eq!(slat_count(7.9, 0.8), 10);
        assert_eq!(slat_count(0.2, 0.8), 1);
        assert_eq!(slat_count(1.3, 0.8), 2);
    }
}
