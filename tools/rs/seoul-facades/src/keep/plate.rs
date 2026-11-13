//! The building's plate as GUST's junction keep-out under the move (brief 66; `docs/detail-notes/66/move-plan.md`
//! sections 3 and 4): MOONLIGHT's Building stands in the junction storey, so the storey's keep-out is the plate's
//! volume, not the whole prism ([`super::Junction::of_block`]'s). Behind `game::junction::GLAZING`.
//!
//! Every value is read through Kit, never copied ([`PlateValues::read`], with the fingerprint of the text it reads):
//!
//! | Value | Kit path |
//! |---|---|
//! | the building frame (`studio/build/BuildingFrame.luau`'s `Frame`) | `Kit.Building.plateX`, `plateY`, `siteX`, `siteY`, `yaw`, `y0` |
//! | the plate's side | `Kit.Plan.PLATE` |
//! | the decks' bottom and top (README section 3) | `Kit.Plan.Z_DECK_BOT`, `Kit.Plan.Z_DECK_TOP` |
//! | the sitting steps outside the plate's west and north edges (`docs/detail-notes/66/gust-room-design.md` section 3), each a plate box `{ x0, y0, z0, x1, y1, z1 }` | `Kit.Room.KeepOut.StepsW`, `Kit.Room.KeepOut.StepsN` |
//!
//! The upper deck's edge band (`Build/init.luau` `Systems.Structure`, `Build/Structure.luau` `edgeBand`) runs from
//! the plate's edge inward by `Kit.Detail.RECESS`, its brass line centred on the band's back face
//! (`Kit.Detail.BRASS_LINE_D` deep, under twice `RECESS`): it stands flush with the plate's outline, never proud of
//! it, so the keep-out's outline is the plate's own square.
//!
//! [`PlateValues::keep_out`] carries the square onto the site by the frame (`BuildingFrame.plateToWorld`'s plan
//! mapping, whose site plan is the towers' plan: x east, y north) and stands it from the lower deck's bottom to the
//! upper deck's top, in the towers' heights (studs above the street): a plate height `z` stands at world `y0 + z`, and
//! the street at world [`datum::GROUND_Z`]. The steps stand outside the plate, so the keep-out grows by each step box
//! carried the same way ([`Junction::growth`]).

use cache::{Fingerprint, FingerprintBuilder};
use geom::Vec2;
use kit::Kit;

use crate::keep::{Growth, Junction, KeepError, Result};

/// Kit's building frame table (`Kit.Building`).
const BUILDING: &str = "Building";
/// Kit's Plan table (`Kit.Plan = Plan`).
const PLAN: &str = "Plan";
/// The frame's fields, as `BuildingFrame.Frame` names them.
const PLATE_X: &str = "plateX";
const PLATE_Y: &str = "plateY";
const SITE_X: &str = "siteX";
const SITE_Y: &str = "siteY";
const YAW: &str = "yaw";
const Y0: &str = "y0";
/// The plate's side (`Plan.PLATE`).
const PLATE: &str = "PLATE";
/// The lower deck's bottom (`Plan.Z_DECK_BOT`).
const DECK_BOT: &str = "Z_DECK_BOT";
/// The upper deck's top (`Plan.Z_DECK_TOP`).
const DECK_TOP: &str = "Z_DECK_TOP";
/// Kit's room table (`Kit.Room`).
const ROOM: &str = "Room";
/// The room's keep-outs (`Kit.Room.KeepOut`).
const KEEP_OUT: &str = "KeepOut";
/// The sitting steps' boxes, west and north (`Kit.Room.KeepOut.StepsW`, `StepsN`).
const STEPS: [&str; 2] = ["StepsW", "StepsN"];
/// What a step box is, for its read error.
const STEP_BOX: &str = "a Kit.Room.KeepOut step box";
/// The fingerprint domain of the values read.
const DOMAIN: &str = "seoul-facades.keep.plate";

/// The building frame: where the plate stands on the site (`BuildingFrame.Frame`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct BuildingFrame {
    /// The plate point (plan x, y) that stands on the site point.
    pub plate: [f64; 2],
    /// That site point, in the towers' plan.
    pub site: [f64; 2],
    /// The turn, degrees counter-clockwise from plan +x toward plan +y.
    pub yaw_deg: f64,
    /// The world height of plate z = 0.
    pub y0: f64,
}

impl BuildingFrame {
    /// A plate point (plan x, y) on the site (`BuildingFrame.plateToWorld`'s plan mapping).
    #[must_use]
    pub fn site_point(&self, x: f64, y: f64) -> Vec2 {
        let (s, c) = self.yaw_deg.to_radians().sin_cos();
        let (dx, dy) = (x - self.plate[0], y - self.plate[1]);
        Vec2::new(self.site[0] + c * dx - s * dy, self.site[1] + s * dx + c * dy)
    }

    /// A plate height in the towers' heights (studs above the street).
    #[must_use]
    pub fn towers_z(&self, z: f64) -> f64 {
        self.y0 + z - datum::GROUND_Z
    }
}

/// A plate box (`Kit.Room.KeepOut`'s `{ x0, y0, z0, x1, y1, z1 }`), in plate terms: x east, y north, z on the datum.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlateBox {
    /// The low corner: x0, y0, z0.
    pub min: [f64; 3],
    /// The high corner: x1, y1, z1.
    pub max: [f64; 3],
}

impl PlateBox {
    /// The box from Kit's six-number list, low corner first.
    fn of_list(list: &[kit::Value]) -> Result<Self> {
        let n = list
            .iter()
            .map(|v| match v {
                kit::Value::Number(n) => Ok(*n),
                other => Err(KeepError::Input {
                    what: STEP_BOX,
                    reason: format!("a {} where a number stands", other.type_name()),
                }),
            })
            .collect::<Result<Vec<f64>>>()?;
        let [x0, y0, z0, x1, y1, z1] = n[..] else {
            return Err(KeepError::Input {
                what: STEP_BOX,
                reason: format!("{} numbers, not x0, y0, z0, x1, y1, z1", n.len()),
            });
        };
        if x0 >= x1 || y0 >= y1 || z0 >= z1 {
            return Err(KeepError::Input {
                what: STEP_BOX,
                reason: format!("empty: {n:?}"),
            });
        }
        Ok(Self {
            min: [x0, y0, z0],
            max: [x1, y1, z1],
        })
    }
}

/// The plate and its frame, as Kit holds them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlateValues {
    /// The building frame.
    pub frame: BuildingFrame,
    /// The plate's side.
    pub side: f64,
    /// The lower deck's bottom, plate z.
    pub deck_bot: f64,
    /// The upper deck's top, plate z.
    pub deck_top: f64,
    /// The sitting steps' boxes outside the plate, west then north.
    pub steps: [PlateBox; 2],
}

impl PlateValues {
    /// Reads them from `kit` (the module doc's table), with the fingerprint of the text they come from.
    pub fn read(kit: &Kit) -> Result<(Self, Fingerprint)> {
        let mut print = FingerprintBuilder::new(DOMAIN);
        let mut seen = |path: &[&str]| -> Result<()> {
            print = std::mem::replace(&mut print, FingerprintBuilder::new(DOMAIN)).fingerprint(&kit.fingerprint(path)?);
            Ok(())
        };
        let mut number = |path: [&str; 2]| -> Result<f64> {
            seen(&path)?;
            Ok(kit.number(&path)?)
        };
        let frame = BuildingFrame {
            plate: [number([BUILDING, PLATE_X])?, number([BUILDING, PLATE_Y])?],
            site: [number([BUILDING, SITE_X])?, number([BUILDING, SITE_Y])?],
            yaw_deg: number([BUILDING, YAW])?,
            y0: number([BUILDING, Y0])?,
        };
        let values = Self {
            frame,
            side: number([PLAN, PLATE])?,
            deck_bot: number([PLAN, DECK_BOT])?,
            deck_top: number([PLAN, DECK_TOP])?,
            steps: [step(kit, &mut seen, STEPS[0])?, step(kit, &mut seen, STEPS[1])?],
        };
        Ok((values, print.finish()))
    }

    /// The plate's corners on the site, counter-clockwise (the frame only turns, so the plate's own counter-clockwise
    /// order holds).
    #[must_use]
    pub fn outline(&self) -> Vec<Vec2> {
        let s = self.side;
        [[0.0, 0.0], [s, 0.0], [s, s], [0.0, s]]
            .iter()
            .map(|[x, y]| self.frame.site_point(*x, *y))
            .collect()
    }

    /// A plate box on the site: its corners counter-clockwise, from its bottom to its top in the towers' heights.
    #[must_use]
    pub fn site_box(&self, b: &PlateBox) -> Growth {
        let ([x0, y0, z0], [x1, y1, z1]) = (b.min, b.max);
        Growth {
            outline: [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]
                .iter()
                .map(|[x, y]| self.frame.site_point(*x, *y))
                .collect(),
            z0: self.frame.towers_z(z0),
            z1: self.frame.towers_z(z1),
        }
    }

    /// The junction keep-out under the move: the plate's outline from the lower deck's bottom to the upper deck's top,
    /// grown by the sitting steps' boxes.
    #[must_use]
    pub fn keep_out(&self) -> Junction {
        Junction {
            outline: self.outline(),
            z0: self.frame.towers_z(self.deck_bot),
            z1: self.frame.towers_z(self.deck_top),
            growth: self.steps.iter().map(|b| self.site_box(b)).collect(),
        }
    }
}

/// The step box `Kit.Room.KeepOut.<name>`, its table's text fingerprinted through `seen`.
fn step(kit: &Kit, seen: &mut impl FnMut(&[&str]) -> Result<()>, name: &str) -> Result<PlateBox> {
    let path = [ROOM, KEEP_OUT, name];
    seen(&path)?;
    PlateBox::of_list(&kit.list(&path)?)
}
