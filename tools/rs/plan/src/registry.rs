//! The clearance registries (render_plan.py's `OBST`, `SECTORS` and `TARGETS`) as a build context, [`Registry`]: every
//! drawing function takes `&mut Registry` and registers what it draws, in the Python's order. Nothing is global.
//!
//! - [`Registry::reg`] and [`Registry::reg_sector`] add footprints; [`Registry::target`] adds a walk target and keeps
//!   the [`Group`] `npc_approaches.py` reads from the caller's locals (`seat_groups`): the calling function's name and
//!   the named locals as they stood at the call, as Python-typed [`Local`]s.
//! - [`Registry::table`] registers a grill table, its seated sides' targets, and draws it.
//! - [`Registry::export_targets`] is the TARGETS block's rows.

use crate::consts::{CLEAR_AISLE, Sides, table_bbox};
use crate::draw::furniture::grill_table;
use crate::export::Target;
use crate::num::{Int, Num};
use crate::py;
use crate::pyfmt::repr;
use crate::svg::View;

/// A floor: the Python's `"main"` and `"lower"`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Level {
    /// The main floor (`"main"`).
    Main,
    /// The lower floor (`"lower"`).
    Lower,
}

impl Level {
    /// The Python's string.
    #[must_use]
    pub const fn as_str(self) -> &'static str {
        match self {
            Level::Main => "main",
            Level::Lower => "lower",
        }
    }
}

/// What a footprint is for the checks (the `kind` argument of `reg`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    /// `"item"`: furniture.
    Item,
    /// `"solid"`: walls, glass, shafts, columns' wraps.
    Solid,
    /// `"raised"`: a platform one riser up.
    Raised,
    /// `"room"`: an enclosure.
    Room,
}

impl Kind {
    /// The Python's string.
    #[must_use]
    pub const fn as_str(self) -> &'static str {
        match self {
            Kind::Item => "item",
            Kind::Solid => "solid",
            Kind::Raised => "raised",
            Kind::Room => "room",
        }
    }
}

/// An OBST row: a footprint rect (x0, y0, x1, y1), its corners ordered low to high.
#[derive(Clone, Debug, PartialEq)]
pub struct Obst {
    /// The floor.
    pub level: Level,
    /// The footprint's name.
    pub name: String,
    /// Its kind.
    pub kind: Kind,
    /// x0, y0, x1, y1.
    pub rect: [Num; 4],
}

/// A SECTORS row: a round footprint, an annular sector (cx, cy, r0, r1, a0, a1).
#[derive(Clone, Debug, PartialEq)]
pub struct SectorReg {
    /// The floor.
    pub level: Level,
    /// The footprint's name.
    pub name: String,
    /// Its kind.
    pub kind: Kind,
    /// cx, cy, r0, r1, a0, a1.
    pub sector: [Num; 6],
}

/// A caller's local as `repr` shows it: a number, or a tuple of numbers.
#[derive(Clone, Debug, PartialEq)]
pub enum Local {
    /// A number.
    Num(Num),
    /// A tuple of numbers.
    Tuple(Vec<Num>),
}

impl Local {
    /// Python's `repr` of the local.
    #[must_use]
    pub fn repr(&self) -> String {
        match self {
            Local::Num(n) => repr(*n),
            Local::Tuple(items) => {
                let inner = items.iter().map(|n| repr(*n)).collect::<Vec<_>>().join(", ");
                if items.len() == 1 {
                    format!("({inner},)")
                } else {
                    format!("({inner})")
                }
            }
        }
    }
}

impl From<Num> for Local {
    fn from(n: Num) -> Local {
        Local::Num(n)
    }
}

impl<const N: usize> From<[Num; N]> for Local {
    fn from(a: [Num; N]) -> Local {
        Local::Tuple(a.to_vec())
    }
}

impl From<&[Num]> for Local {
    fn from(a: &[Num]) -> Local {
        Local::Tuple(a.to_vec())
    }
}

/// What `npc_approaches.py` reads of a `target` call's caller: its function's name and the locals the grouping names,
/// in the order they are given.
#[derive(Clone, Debug, PartialEq)]
pub struct Group {
    /// The calling function's name (`f_code.co_name`; `"table"` for [`Registry::table`]).
    pub func: &'static str,
    /// The named locals as they stood at the call.
    pub locals: Vec<(&'static str, Local)>,
}

impl Group {
    /// A call with no locals the grouping reads.
    #[must_use]
    pub fn of(func: &'static str) -> Group {
        Group {
            func,
            locals: Vec::new(),
        }
    }

    /// Adds a named local.
    #[must_use]
    pub fn with(mut self, name: &'static str, value: impl Into<Local>) -> Group {
        self.locals.push((name, value.into()));
        self
    }

    /// A local by name.
    #[must_use]
    pub fn local(&self, name: &str) -> Option<&Local> {
        self.locals.iter().find(|(n, _)| *n == name).map(|(_, l)| l)
    }
}

/// A walk target: (level, name, alternative points, width needed) and its [`Group`].
#[derive(Clone, Debug, PartialEq)]
pub struct TargetReg {
    /// The floor.
    pub level: Level,
    /// The target's name.
    pub name: String,
    /// Its alternative points.
    pub points: Vec<[Num; 2]>,
    /// The clear width it needs.
    pub width: Num,
    /// The caller's grouping data.
    pub group: Group,
}

/// A wall piece's open face: the Python's `"N"`, `"E"`, `"S"` and `"W"`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Compass {
    /// North.
    N,
    /// East.
    E,
    /// South.
    S,
    /// West.
    W,
}

impl Compass {
    /// The letter a plan yaw (`FACE_N`, `FACE_W`, `FACE_S`, `FACE_E`) maps to in the Python's lookup dicts.
    ///
    /// # Panics
    /// On any other yaw, as the Python's dict lookup raises `KeyError`.
    #[must_use]
    pub fn from_yaw(yaw: Num) -> Compass {
        use crate::consts::{FACE_E, FACE_N, FACE_S, FACE_W};
        if yaw == FACE_N {
            Compass::N
        } else if yaw == FACE_S {
            Compass::S
        } else if yaw == FACE_E {
            Compass::E
        } else if yaw == FACE_W {
            Compass::W
        } else {
            panic!("KeyError: {yaw}")
        }
    }
}

/// render_plan.py:832 `front_point`: the point half the width off the middle of a wall piece's open face.
#[must_use]
pub fn front_point(r: &[Num; 4], face: Compass, width: Num) -> [Num; 2] {
    let [x0, y0, x1, y1] = *r;
    let g = width / 2;
    match face {
        Compass::N => [(x0 + x1) / 2, y1 + g],
        Compass::S => [(x0 + x1) / 2, y0 - g],
        Compass::E => [x1 + g, (y0 + y1) / 2],
        Compass::W => [x0 - g, (y0 + y1) / 2],
    }
}

/// `table`'s keyword arguments (also `grill_table`'s), with the Python's defaults.
#[derive(Clone, Copy, Debug)]
pub struct TableOpts {
    /// `rot`: the long axis runs north-south.
    pub rot: bool,
    /// `sides`: which long sides are chaired.
    pub sides: Sides,
    /// `hood`: `"ring"` or `"vent"`.
    pub hood: &'static str,
    /// `seats`: 4 or 6 (a table's chairs).
    pub seats: Num,
}

impl Default for TableOpts {
    fn default() -> TableOpts {
        TableOpts {
            rot: false,
            sides: (true, true),
            hood: "ring",
            seats: Int(6),
        }
    }
}

/// The clearance registries for one build of the plan.
#[derive(Clone, Debug, Default)]
pub struct Registry {
    /// render_plan.py:742 `OBST`: footprints, in registration order.
    pub obst: Vec<Obst>,
    /// render_plan.py:749 `SECTORS`: round footprints.
    pub sectors: Vec<SectorReg>,
    /// render_plan.py:825 `TARGETS`: walk targets.
    pub targets: Vec<TargetReg>,
}

impl Registry {
    /// An empty registry.
    #[must_use]
    pub fn new() -> Registry {
        Registry::default()
    }

    /// render_plan.py:745 `reg` (an `item`): a footprint, its corners ordered.
    pub fn reg(&mut self, level: Level, name: &str, r: [Num; 4]) {
        self.reg_kind(level, name, r, Kind::Item);
    }

    /// `reg` (render_plan.py) with its `kind`.
    pub fn reg_kind(&mut self, level: Level, name: &str, r: [Num; 4], kind: Kind) {
        let [x0, y0, x1, y1] = r;
        self.obst.push(Obst {
            level,
            name: name.to_owned(),
            kind,
            rect: [py::min(x0, x1), py::min(y0, y1), py::max(x0, x1), py::max(y0, y1)],
        });
    }

    /// render_plan.py:754 `reg_sector` (an `item`): a round footprint.
    pub fn reg_sector(&mut self, level: Level, name: &str, sector: [Num; 6]) {
        self.reg_sector_kind(level, name, sector, Kind::Item);
    }

    /// `reg_sector` (render_plan.py) with its `kind`.
    pub fn reg_sector_kind(&mut self, level: Level, name: &str, sector: [Num; 6], kind: Kind) {
        self.sectors.push(SectorReg {
            level,
            name: name.to_owned(),
            kind,
            sector,
        });
    }

    /// render_plan.py:828 `target` with the default width, `CLEAR_AISLE`.
    pub fn target(&mut self, level: Level, name: &str, points: &[[Num; 2]], group: Group) {
        self.target_w(level, name, points, CLEAR_AISLE, group);
    }

    /// `target` (render_plan.py) with its width.
    pub fn target_w(&mut self, level: Level, name: &str, points: &[[Num; 2]], width: Num, group: Group) {
        self.targets.push(TargetReg {
            level,
            name: name.to_owned(),
            points: points.to_vec(),
            width,
            group,
        });
    }

    /// render_plan.py:857 `wall_with_openings`: a straight wall or glass strip registered as solid, leaving the
    /// `(a, b)` openings.
    pub fn wall_with_openings(&mut self, level: Level, r: [Num; 4], openings: &[[Num; 2]], horizontal: bool) {
        let [x0, y0, x1, y1] = r;
        let (a0, a1) = if horizontal { (x0, x1) } else { (y0, y1) };
        let mut cuts = openings.to_vec();
        cuts.sort_by(|a, b| py::order_seq(a, b));
        cuts.push([a1, a1]);
        let mut pos = a0;
        for [o0, o1] in cuts {
            if o0 > pos {
                let wall = if horizontal {
                    [pos, y0, o0, y1]
                } else {
                    [x0, pos, x1, o0]
                };
                self.reg_kind(level, "wall", wall, Kind::Solid);
            }
            pos = py::max(pos, o1);
        }
    }

    /// render_plan.py:841 `table`: registers a grill table's footprint, a target at each seated side (every seated
    /// side must be reachable), and draws it.
    pub fn table(&mut self, v: &View, level: Level, name: &str, cx: Num, cy: Num, k: TableOpts) -> Vec<String> {
        let [x0, y0, x1, y1] = table_bbox(cx, cy, k.rot, k.sides, k.seats);
        self.reg(level, name, [x0, y0, x1, y1]);
        let gap = CLEAR_AISLE / 2;
        let mut pts: Vec<[Num; 2]> = Vec::new();
        if k.rot {
            if k.sides.0 {
                pts.push([x1 + gap, cy]);
            }
            if k.sides.1 {
                pts.push([x0 - gap, cy]);
            }
        } else {
            if k.sides.0 {
                pts.push([cx, y1 + gap]);
            }
            if k.sides.1 {
                pts.push([cx, y0 - gap]);
            }
        }
        for pt in pts {
            let group = Group::of("table").with("cx", cx).with("cy", cy).with("seats", k.seats);
            self.target(level, name, &[pt], group);
        }
        grill_table(v, cx, cy, k)
    }

    /// The TARGETS block's rows, in registration order.
    #[must_use]
    pub fn export_targets(&self) -> Vec<Target> {
        self.targets
            .iter()
            .map(|t| Target {
                level: t.level.as_str().to_owned(),
                name: t.name.clone(),
                points: t.points.iter().map(|&[x, y]| (x, y)).collect(),
                width: t.width,
            })
            .collect()
    }
}
