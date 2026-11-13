//! The fit-out of SKY GATE's sky floors: the park's SkyFloor, the legs' park doors and the six leg terraces
//! (`docs/detail-notes/64/fitout/skygate-sky/plan.md`): one package of [`super`], in this file and its folder. Its
//! build is the tea kiosk ([`kiosk`]), from the package's own Kit values the fit-out registry passes it, made only when
//! the run has the park's plan ([`FitoutInputs::park`], given with the switch `page::park_plan::PARK_RUNTIME` on), and
//! checked against that plan's POST (in the kiosk) and PICKUP (outside it); without the plan the package makes no row.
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
use crate::page::park_plan::ParkPlan;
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

/// Why the kiosk and the park's plan disagree: the plan's attendant isn't at the kiosk.
const NO_ATTENDANT: &str = "the park plan's POST stands outside the tea kiosk or its PICKUP inside it";

/// The package's rows, lights and signs by element: the tea kiosk with the park's plan, else nothing.
fn build(inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    let Some(park) = inputs.park else {
        return Ok(GameOut::default());
    };
    let Some(PackageValues::SkyGateSky(v)) = inputs.values else {
        return Err(LowerError::Unmapped {
            tag: kiosk_source(),
            why: NO_VALUES,
        }
        .into());
    };
    attendant_at_kiosk(park)?;
    kiosk_out(inputs, v)
}

/// Checks the park's plan against the kiosk: its POST inside the kiosk's footprint, its PICKUP outside.
fn attendant_at_kiosk(park: &ParkPlan) -> Result<()> {
    let fp = kiosk::footprint();
    let (post, pickup) = (&park.post.at, &park.pickup);
    if site::contains(&fp, post.x, post.y) && !site::contains(&fp, pickup.x, pickup.y) {
        Ok(())
    } else {
        Err(LowerError::Unmapped {
            tag: kiosk_source(),
            why: NO_ATTENDANT,
        }
        .into())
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
