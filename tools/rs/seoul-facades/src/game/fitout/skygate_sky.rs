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

use super::{FitoutInputs, Package, Stop};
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
    build,
};

/// The package's rows, lights and signs by element. It makes none yet.
fn build(_inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    Ok(GameOut::default())
}

/// Why the kiosk can't be made: its footprint stands on no walk surface of the tower's park.
const NO_FLOOR: &str = "the tea kiosk's footprint stands on no walk surface of the park";

/// The tea kiosk's rows and lights in the tea court's element (`Fitout-SkyFloor-3-0`), on the forecourt's paving of
/// the park `inputs.t` holds, placed by `inputs.place`, with the house values `v`.
pub fn kiosk_out(inputs: &FitoutInputs<'_>, v: &KioskValues) -> Result<GameOut> {
    let fp = kiosk::footprint();
    let source = PieceTag {
        builder: Builder::Gate,
        helper: Helper::Inline,
        site: KIOSK_SITE,
        call: 0,
    };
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
