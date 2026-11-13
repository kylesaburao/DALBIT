//! The park's lights (the plan's section 6 item 7): the study's bollards (html line 1218: a dark post under a `line`
//! cap) and uplights (line 1219: a `line` block at a feature tree's foot) stand in for today's Sky Garden lights, so each
//! gets its Kit.Light kind (`Kit.Light.GardenBollard`, a point light, and `Kit.Light.GardenUplight`, a spot on its top
//! face), the kinds `Kit.SkyArt.GardenLights` names, which DayNight switches at dusk and the ceiling's glow dims. A light
//! hangs on a carrier of the package's own: an invisible, non-colliding cube of the crate's thinnest part, in the
//! middle of a bollard's cap and on the top face of an uplight's block. The study's caps and blocks keep their place
//! and size. The forecourts' bollards (html line 1176, [`site::FORECOURT_BOLLARDS`]) carry no light: they are lowered as
//! drawn, a post and a `line` cap each.

use geom::Vec3;
use seoul_core::rows::names::LIGHT_KIT;

use super::pieces::{ParkBox, box_row, tag};
use crate::Result;
use crate::game::ceiling::finish;
use crate::game::{GameLight, GameRow, RowFlags};
use crate::lower::Placement;
use crate::lower::limits::MIN_THICKNESS;
use crate::names::Mat;
use crate::study::park::site;

/// The bollards' Kit.Light kind.
pub const BOLLARD_KIND: &str = "GardenBollard";
/// The uplights' Kit.Light kind.
pub const UPLIGHT_KIND: &str = "GardenUplight";
/// The uplight's face (`Kit.Light.GardenUplight.Face`, Top): it shines up into its tree.
pub const UPLIGHT_FACE: &str = "Top";
/// The carriers' finish (`Kit.Palette.Invisible`).
pub const CARRIER_FINISH: &str = "P:Invisible";
/// A carrier's side: the crate's thinnest part.
pub const CARRIER: f64 = MIN_THICKNESS;
/// The lit pieces' material (html lines 1218 and 1219).
const LAMP: Mat = Mat::Line;
/// A carrier: no collision, no shadow.
pub const CARRIER_FLAGS: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: false,
};

/// One light to place: the study site of its lamp, its kind and face, and whether it sits on its lamp's top.
struct Kind {
    site: u32,
    kind: &'static str,
    face: &'static str,
    on_top: bool,
}

/// The study's lamps that carry a light (the plan's 15 bollards and 4 uplights).
const KINDS: [Kind; 2] = [
    Kind {
        site: site::BOLLARDS,
        kind: BOLLARD_KIND,
        face: "",
        on_top: false,
    },
    Kind {
        site: site::UPLIGHTS,
        kind: UPLIGHT_KIND,
        face: UPLIGHT_FACE,
        on_top: true,
    },
];

/// The carriers and their lights, the lights' `part` an index into the carriers starting at `first` (the carriers'
/// first index in their element's rows).
pub fn lights(place: &Placement, boxes: &[ParkBox], first: usize) -> Result<(Vec<GameRow>, Vec<GameLight>)> {
    let fin = finish(CARRIER_FINISH)?;
    let (mut rows, mut lights) = (Vec::new(), Vec::new());
    for k in &KINDS {
        for b in boxes.iter().filter(|b| b.site() == k.site && b.mat == LAMP) {
            let mid = b.centre();
            let y = if k.on_top { b.top() + CARRIER / 2.0 } else { mid[1] };
            let h = CARRIER / 2.0;
            let lo = [mid[0] - h, y - h, mid[2] - h];
            let hi = [mid[0] + h, y + h, mid[2] + h];
            let part = box_row(place, lo, hi, fin.clone(), tag(k.site, rows.len()));
            let at: Vec3 = part.centre;
            lights.push(GameLight {
                class: format!("{LIGHT_KIT}{}", k.kind),
                part: first + rows.len(),
                face: k.face.to_owned(),
                range: 0.0,
                angle: 0.0,
                brightness: 0.0,
                colour: String::new(),
                shadows: false,
                enabled: true,
                at,
            });
            rows.push(GameRow {
                part,
                flags: CARRIER_FLAGS,
                name: None,
            });
        }
    }
    Ok((rows, lights))
}
