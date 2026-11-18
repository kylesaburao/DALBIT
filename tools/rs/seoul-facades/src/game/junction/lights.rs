//! The junction's light kind: `Kit.Light.Soffit` (a SurfaceLight; its brightness, range and colour are Kit's), the
//! hidden light on the court ceiling's beams (`docs/detail-notes/66/facade-detail.md` section 4, the table's 64
//! `lights`). [`soffit`] makes one [`GameLight`] row on a part, which `SeoulRows` builds through `Kit.light` with the
//! face its caller gives, the one `game::light_face` aims on the turned beam. The kind's name is the one `seoul_core`
//! gives the roof's line lights ([`LINE_LIGHT_KIND`]), the same Kit entry.

use geom::Vec3;
use seoul_core::consts::kit_refs::LINE_LIGHT_KIND;
use seoul_core::rows::names::LIGHT_KIT;

use crate::game::GameLight;

/// The Kit.Light kind: `Soffit`.
pub const SOFFIT_KIND: &str = LINE_LIGHT_KIND;
/// A row's shadows: `Kit.light`'s default, which `Kit.Light.Soffit` leaves as it is (the restaurant's soffit lights,
/// `Build.Raft.soffitLights`, cast them too).
const SHADOWS: bool = true;

/// The light rows' class: `kit:Soffit`.
#[must_use]
pub fn soffit_class() -> String {
    format!("{LIGHT_KIT}{SOFFIT_KIND}")
}

/// A `kit:Soffit` light on the `face` of the row `part` of its element (an index into the element's rows), at `at`
/// (plan space), on at build. Its brightness, range and colour are Kit's.
#[must_use]
pub fn soffit(part: usize, at: Vec3, face: String) -> GameLight {
    GameLight {
        class: soffit_class(),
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
