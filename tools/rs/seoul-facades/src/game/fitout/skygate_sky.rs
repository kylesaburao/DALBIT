//! The fit-out of SKY GATE's sky floors: the park's SkyFloor, the legs' park doors and the six leg terraces
//! (`docs/detail-notes/64/fitout/skygate-sky/plan.md`): one package of [`super`], in this file and its folder. It
//! makes no row yet.

use seoul_core::facts::tower_key::TowerKey;

use super::{FitoutInputs, Package, Stop};
use crate::Result;
use crate::game::GameOut;

/// The package's registration.
pub const PACKAGE: Package = Package {
    name: "skygate_sky",
    tower: TowerKey::SkyGate,
    stops: &[
        Stop::SkyFloor,
        Stop::LegPark1,
        Stop::LegPark2,
        Stop::LegTerrace1,
        Stop::LegTerrace2,
        Stop::LegTerrace3,
        Stop::LegTerrace4,
        Stop::LegTerrace5,
        Stop::LegTerrace6,
    ],
    hall_via: &[],
    read: super::no_values,
    build,
};

/// The package's rows, lights and signs by element. It makes none yet.
fn build(_inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    Ok(GameOut::default())
}
