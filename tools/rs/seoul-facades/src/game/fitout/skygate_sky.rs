//! The fit-out of SKY GATE's sky floors: the park's SkyFloor, the legs' park doors and the six leg terraces
//! (`docs/detail-notes/64/fitout/skygate-sky/plan.md`): one package of [`super`], in this file and its folder. It
//! makes no row yet: the tea kiosk ([`kiosk`]) is built and tested here, and joins [`PACKAGE`]'s build once the
//! package's own Kit values reach it through the fit-out registry (b6's).
//!
//! It also fills the SKY GATE park's runtime page (`page::park_plan`, brief 67): [`park_plan`] (pure) and
//! [`park_plan_at`] (loading its inputs under the repo's root), both made before the `towers` run from the study,
//! the tower's placement and Kit alone.
//!
//! - [`layout`]: the placement tables (plan section 4) and the park's own frame;
//! - [`site`]: the study's park read in that frame; [`pavilion`]: the jeongja's furniture and the route's points on
//!   it; [`route`]: the tea attendant's route; [`plan`]: the page's content;
//! - [`kiosk`]: the tea kiosk, the attendant's post.

pub mod kiosk;
pub mod layout;
pub mod pavilion;
pub mod plan;
pub mod route;
pub mod site;

use seoul_core::facts::tower_key::TowerKey;

use super::{FitoutInputs, Package, PackageValues, Stop};
use crate::Result;
use crate::game::GameOut;
use crate::game::park::park_boxes;
use crate::lower::LowerError;
use crate::names::{Builder, Helper};
use crate::study::PieceTag;
use kiosk::values::KioskValues;
use layout::{KIOSK_ELEMENT, KIOSK_SITE, zone};
pub use plan::{ParkInputs, park_plan, park_plan_at};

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
    values: Some(read_values),
    build,
};

/// Why the package can't build: the run gave it no values of its own.
const NO_VALUES: &str = "skygate_sky's own Kit values didn't reach its build";

/// The package's own values: the tea kiosk's house values.
fn read_values(kit: &kit::Kit) -> std::result::Result<(PackageValues, cache::Fingerprint), kit::KitError> {
    KioskValues::read(kit).map(|(v, print)| (PackageValues::SkyGateSky(v), print))
}

/// The package's rows, lights and signs by element: the tea kiosk.
fn build(inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    match inputs.values {
        Some(PackageValues::SkyGateSky(v)) => kiosk_out(inputs, v),
        None => Err(LowerError::Unmapped {
            tag: kiosk_source(),
            why: NO_VALUES,
        }
        .into()),
    }
}

/// The kiosk's rows' first source tag.
fn kiosk_source() -> PieceTag {
    PieceTag {
        builder: Builder::Gate,
        helper: Helper::Inline,
        site: KIOSK_SITE,
        call: 0,
    }
}

/// Why the kiosk can't be made: its footprint stands on no walk surface of the tower's park.
const NO_FLOOR: &str = "the tea kiosk's footprint stands on no walk surface of the park";

/// The tea kiosk's rows and lights in the tea court's element (`Fitout-SkyFloor-3-0`), on the forecourt's paving of
/// the park `inputs.t` holds, placed by `inputs.place`, with the house values `v`.
pub fn kiosk_out(inputs: &FitoutInputs<'_>, v: &KioskValues) -> Result<GameOut> {
    let fp = kiosk::footprint();
    let source = kiosk_source();
    let floor = site::level(&park_boxes(inputs.t), (fp[0] + fp[2]) / 2.0, (fp[1] + fp[3]) / 2.0).ok_or(
        LowerError::Unmapped {
            tag: source,
            why: NO_FLOOR,
        },
    )?;
    let l = kiosk::layout(v, floor);
    let (rows, lights) = kiosk::kiosk(inputs.place, &l, v, &kiosk::Finishes::plan()?, source)?;
    let id = Stop::SkyFloor.element(PACKAGE.tower, zone::FORECOURT_B_SOUTH, KIOSK_ELEMENT);
    let mut out = GameOut::default();
    out.rows.insert(id, rows);
    out.lights.insert(id, lights);
    Ok(out)
}
