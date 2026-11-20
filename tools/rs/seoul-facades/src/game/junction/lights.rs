//! The junction's light kinds: `Kit.Light.Soffit` and, over the park with the hall built, `Kit.Light.ParkSoffit`
//! (SurfaceLights; their brightness, range, colour and shadows are Kit's), the hidden lights on the court ceiling's
//! beams (`docs/detail-notes/66/facade-detail.md` section 4, the table's 64 `lights`; brief 79 item 15). [`soffit`]
//! and [`park_soffit`] make one [`GameLight`] row on a part, which `SeoulRows` builds through `Kit.light` with the
//! face its caller gives, the one `game::light_face` aims on the turned beam. The Soffit's name is the one
//! `seoul_core` gives the roof's line lights ([`LINE_LIGHT_KIND`]), the same Kit entry.

use geom::Vec3;
use seoul_core::consts::kit_refs::LINE_LIGHT_KIND;
use seoul_core::rows::names::LIGHT_KIT;

use crate::game::GameLight;

/// The Kit.Light kind: `Soffit`.
pub const SOFFIT_KIND: &str = LINE_LIGHT_KIND;
/// The park's ceiling lights' Kit.Light kind (`Kit.Light.ParkSoffit`).
pub const PARK_SOFFIT_KIND: &str = "ParkSoffit";
/// A row's shadows. A kit row's light takes its Kit kind's Shadows at build (`SeoulRows.buildLight`), so this is not
/// read for these rows.
const SHADOWS: bool = true;

/// The light rows' class: `kit:Soffit`.
#[must_use]
pub fn soffit_class() -> String {
    format!("{LIGHT_KIT}{SOFFIT_KIND}")
}

/// The park's light rows' class: `kit:ParkSoffit`.
#[must_use]
pub fn park_soffit_class() -> String {
    format!("{LIGHT_KIT}{PARK_SOFFIT_KIND}")
}

/// A `kit:Soffit` light on the `face` of the row `part` of its element (an index into the element's rows), at `at`
/// (plan space), on at build. Its values are Kit's.
#[must_use]
pub fn soffit(part: usize, at: Vec3, face: String) -> GameLight {
    row(soffit_class(), part, at, face)
}

/// A `kit:ParkSoffit` light, as [`soffit`].
#[must_use]
pub fn park_soffit(part: usize, at: Vec3, face: String) -> GameLight {
    row(park_soffit_class(), part, at, face)
}

/// A light of class `class` on the `face` of the row `part`, at `at`, on at build.
fn row(class: String, part: usize, at: Vec3, face: String) -> GameLight {
    GameLight {
        class,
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
