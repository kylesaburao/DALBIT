//! The fit-out of NEEDLE's sky floor (`docs/detail-notes/64/fitout/needle-sky/plan.md`):
//! one package of [`super`], in this file and its folder. It makes no row yet.

use seoul_core::facts::tower_key::TowerKey;

use super::{FitoutInputs, Package, Stop};
use crate::Result;
use crate::game::GameOut;

/// The package's registration.
pub const PACKAGE: Package = Package {
    name: "needle_sky",
    tower: TowerKey::Needle,
    stops: &[Stop::SkyFloor],
    hall_via: &[],
    read: super::no_values,
    build,
};

/// The package's rows, lights and signs by element. It makes none yet.
fn build(_inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    Ok(GameOut::default())
}
