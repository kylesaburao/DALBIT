//! The hall's lights (`docs/detail-notes/66/hall-park.md` section 8): every light of the table is a `Kit.Light` kind
//! ([`super::keys::LightKind`]) on the piece it sits on or in, its host, with no values of its own: its brightness,
//! range, colour and shadows are Kit's, as the junction's Soffit rows are (`game::junction::lights`), and its face the one
//! `game::light_face` aims on its turned host (a Soffit over the park built as a `ParkSoffit`, brief 79 item 15). The
//! kinds new to the crate are [`LIFT_CAR_KIND`], the house lift cabs' light, and the pond's ([`super::pond`]).
//!
//! A light's host is the one piece of its element that holds its place ([`host`], `frame::holds` within the coplanar
//! tolerance): a Soffit on a cross beam's underside, an uplight on its block's top, a step light under a landing or on
//! the pond's rim, a lantern's or bollard's light in its lamp, a cab's in its ceiling panel. A light takes its host's
//! status (`status`): it is made when its host is, its `part` the host's index in its element's rows. A light whose
//! element has no built row waits with them; one whose element is built but no piece, or two, holds it is an error
//! ([`NO_HOST`]).

use geom::Vec3;
use seoul_core::rows::names::LIGHT_KIT;

use super::frame::{holds, piece_local};
use super::keys::LightKind;
use super::status::{Status, status};
use super::table::{HallTable, TableLight};
use crate::game::GameLight;
use crate::{FacadeError, Result};

/// The lift cab's Kit.Light kind (`Kit.Light.LiftCar`, the house cabs' cool white).
pub const LIFT_CAR_KIND: &str = "LiftCar";
/// Why [`host`] fails: a light of a built element that no one piece holds.
pub const NO_HOST: &str = "a hall light that no one piece of its element holds";
/// A row's shadows. A kit row's light takes its Kit kind's Shadows at build (`SeoulRows.buildLight`), so this is not
/// read for these rows.
const SHADOWS: bool = true;

/// A light's host, as [`host`] finds it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Host {
    /// The host piece's row in the table, built now.
    Built(usize),
    /// The host, or its element, waits ([`Status::NotYet`]).
    NotYet,
    /// The host is built at run time by the lifts runtime ([`Status::RuntimeOwned`]), which makes the light too.
    RuntimeOwned,
}

/// The kind's light class, `kit:<kind>`.
#[must_use]
pub fn class(kind: LightKind) -> String {
    format!("{LIGHT_KIT}{kind}")
}

/// A `kind` light on the `face` of the row `part` of its element (an index into the element's rows), at `at` (plan
/// space), on at build; its values are Kit's.
#[must_use]
pub fn kit_light(kind: LightKind, part: usize, at: Vec3, face: String) -> GameLight {
    GameLight {
        class: class(kind),
        part,
        face,
        range: 0.0,
        angle: 0.0,
        brightness: 0.0,
        colour: String::new(),
        shadows: SHADOWS,
        enabled: true,
        at,
    }
}

/// The host of a light no piece holds, when its element has no built piece: [`Host::RuntimeOwned`] if every piece of
/// the key is runtime-owned, otherwise [`Host::NotYet`] (a mix of runtime-owned and waiting pieces waits); none if a
/// piece of the key is built or the junction's.
fn unbuilt_element(t: &HallTable, light: &TableLight) -> Option<Host> {
    let of_key = || {
        t.pieces
            .iter()
            .filter(|p| p.key == light.key)
            .map(|p| status(p.class, p.key))
    };
    if of_key().any(|s| !matches!(s, Status::NotYet | Status::RuntimeOwned)) {
        return None;
    }
    if of_key().next().is_some() && of_key().all(|s| s == Status::RuntimeOwned) {
        Some(Host::RuntimeOwned)
    } else {
        Some(Host::NotYet)
    }
}

/// The host of `light` in `t`, its place held within `tol` (module doc).
pub fn host(t: &HallTable, light: &TableLight, tol: f64) -> Result<Host> {
    let [x, y, z] = light.at;
    let at = Vec3::new(x, y, z);
    let mut hosts = t
        .pieces
        .iter()
        .enumerate()
        .filter(|(_, p)| p.key == light.key && holds(&piece_local(p), at, tol));
    match (hosts.next(), hosts.next()) {
        (Some((row, p)), None) => Ok(match status(p.class, p.key) {
            Status::Built(_) => Host::Built(row),
            Status::NotYet => Host::NotYet,
            Status::RuntimeOwned => Host::RuntimeOwned,
            Status::Junction => return Err(FacadeError::Junction(NO_HOST)),
        }),
        (None, _) => unbuilt_element(t, light).ok_or(FacadeError::Junction(NO_HOST)),
        _ => Err(FacadeError::Junction(NO_HOST)),
    }
}
