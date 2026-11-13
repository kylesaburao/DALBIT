//! The lit pieces' lights: each a `Kit.Light` kind on the part that glows, as the house's `Kit.light(part, kind)`
//! hangs it. The row carries the kind (`kit:<kind>`, [`LIGHT_KIT`]) and no face, so the kind's own values (its class,
//! range, brightness, colour and face) stand; the one value the rows reader writes over the kind's is its shadows
//! (`SeoulRows.buildLight`), so [`KitLight`] reads them from the kind as `Kit.light` would set them. Also the upright
//! square box ([`square`]) the lit pieces stack on one axis, as the house's `square` helpers do.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::{Kit, KitError};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::names::LIGHT_KIT;

use super::{HALF, Layer};
use crate::Result;
use crate::game::{GameLight, RowFlags};

/// The `Kit.Light` table.
const LIGHT: &str = "Light";
/// A kind's shadows key.
const SHADOWS: &str = "Shadows";
/// `Kit.light`'s shadows for a kind that names none (its `l.Shadows = true` before the kind's values).
const KIT_LIGHT_SHADOWS: bool = true;

/// A `Kit.Light` kind and the shadows `Kit.light` gives it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct KitLight {
    /// The kind's name in `Kit.Light`.
    pub kind: &'static str,
    /// Its `Shadows`, else `Kit.light`'s.
    pub shadows: bool,
}

impl KitLight {
    /// Reads `Kit.Light.<kind>` from `kit`, adding its text's fingerprint to `print`.
    pub(super) fn read(
        kit: &Kit,
        kind: &'static str,
        print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), KitError> {
        let print = print.fingerprint(&kit.fingerprint(&[LIGHT, kind])?);
        let shadows = match kit.boolean(&[LIGHT, kind, SHADOWS]) {
            Ok(b) => b,
            Err(KitError::NotFound { .. }) => KIT_LIGHT_SHADOWS,
            Err(e) => return Err(e),
        };
        Ok((Self { kind, shadows }, print))
    }
}

/// Hangs `light` on `lay`'s row `part`, at that row's centre.
pub(super) fn hang(lay: &mut Layer<'_>, light: &KitLight, part: usize) {
    let at = lay.out.rows[part].part.centre;
    lay.out.lights.push(GameLight {
        class: format!("{LIGHT_KIT}{}", light.kind),
        part,
        face: String::new(),
        range: 0.0,
        angle: 0.0,
        brightness: 0.0,
        colour: String::new(),
        shadows: light.shadows,
        enabled: true,
        at,
    });
}

/// Lays a box `side` square on the frame's upright axis from local `z0` to `z1`; returns its row.
pub(super) fn square(
    lay: &mut Layer<'_>,
    side: f64,
    z0: f64,
    z1: f64,
    finish: &FinishKey,
    flags: RowFlags,
) -> Result<usize> {
    let h = side * HALF;
    lay.add(Vec3::new(-h, -h, z0), Vec3::new(h, h, z1), finish, flags)
}
