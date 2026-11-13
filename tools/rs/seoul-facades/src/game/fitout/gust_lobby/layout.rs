//! The hall's layout as data (`docs/detail-notes/64/fitout/gust-lobby/plan.md` section 4), in the tower's study frame
//! (x, z; [`super::frame`]): the zones ([`ZONES`]), each with the point a walker reaches it at; the routes
//! ([`FIXED_ROUTES`] and those keyed to b6's doorways and landing), each one clear walk of `Plan.CLEAR_PRIMARY`; the columns ([`COLUMN_X`] by [`COLUMN_Z`]); the hall
//! walk's waypoint ([`HALL_VIA`]); and the reserved block's layout ([`block`]), placed round the core shell and landing
//! that b6's rows give.
//!
//! The keep-outs ([`KeepOuts::reserve`]) are reserved before any piece (`docs/ops/rules.md` "Construction
//! architecture"): the core shell and its landing from the inputs' Lobby stop volumes, the Below heads' rows and the
//! stair's opening, the stadium doors' leaf tracks, the routes and each column's clearance. What b6's rows give is read
//! from the inputs, never copied here.

use geom::{Vec2, Vec3};

use crate::game::GameRow;
use crate::game::fitout::FitoutInputs;
use crate::game::fitout::gust_lobby::frame::{FLOOR, StudyFrame};
use crate::game::fitout::gust_lobby::north::{Door, Fixed, north};
use crate::game::fitout::gust_lobby::values::HallValues;
use crate::game::ground::check::corners;
use crate::game::ground::joint::{DOOR_STADIUM, DOOR_STREET};
use crate::game::ground::{LOBBY, StopRole, StudyChange, heads_element};
use crate::lower::limits::EPS;
use crate::{FacadeError, Result};

/// Half: a middle.
const HALF: f64 = 0.5;

/// A rect of the study frame: its x span and its z span, each low to high.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rect {
    /// The x span.
    pub x: [f64; 2],
    /// The z span.
    pub z: [f64; 2],
}

impl Rect {
    /// The rect from `x` and `z`.
    pub const fn new(x: [f64; 2], z: [f64; 2]) -> Self {
        Self { x, z }
    }

    /// The bounds of the study points `pts`, or `None` for none.
    pub fn bounds(pts: impl IntoIterator<Item = [f64; 2]>) -> Option<Self> {
        pts.into_iter().fold(None, |acc, [x, z]| {
            Some(match acc {
                None => Self::new([x, x], [z, z]),
                Some(r) => Self::new([r.x[0].min(x), r.x[1].max(x)], [r.z[0].min(z), r.z[1].max(z)]),
            })
        })
    }

    /// Its size along x.
    pub fn width(&self) -> f64 {
        self.x[1] - self.x[0]
    }

    /// Its size along z.
    pub fn depth(&self) -> f64 {
        self.z[1] - self.z[0]
    }

    /// Its area.
    pub fn area(&self) -> f64 {
        self.width() * self.depth()
    }

    /// Its middle.
    pub fn centre(&self) -> [f64; 2] {
        [(self.x[0] + self.x[1]) * HALF, (self.z[0] + self.z[1]) * HALF]
    }

    /// Whether it shares area with `o`, more than the lowering's tolerance deep (touching along a side is not sharing).
    pub fn overlaps(&self, o: &Self) -> bool {
        self.x[0] + EPS < o.x[1] && o.x[0] + EPS < self.x[1] && self.z[0] + EPS < o.z[1] && o.z[0] + EPS < self.z[1]
    }

    /// The rect grown by `d` on every side.
    pub fn grown(&self, d: f64) -> Self {
        Self::new([self.x[0] - d, self.x[1] + d], [self.z[0] - d, self.z[1] + d])
    }

    /// The part of it outside `hole`: itself, or up to four rects round the hole.
    pub fn minus(&self, hole: &Self) -> Vec<Self> {
        if !self.overlaps(hole) {
            return vec![*self];
        }
        let (hx0, hx1) = (hole.x[0].max(self.x[0]), hole.x[1].min(self.x[1]));
        let parts = [
            Self::new(self.x, [self.z[0], hole.z[0]]),
            Self::new(self.x, [hole.z[1], self.z[1]]),
            Self::new([self.x[0], hx0], [hole.z[0].max(self.z[0]), hole.z[1].min(self.z[1])]),
            Self::new([hx1, self.x[1]], [hole.z[0].max(self.z[0]), hole.z[1].min(self.z[1])]),
        ];
        parts
            .into_iter()
            .filter(|r| r.width() > 0.0 && r.depth() > 0.0)
            .collect()
    }
}

/// A zone of the hall: the plan's zones (section 4) and the package's own (the structure, the routes' floor). Its index
/// is its fit-out elements' zone ([`crate::game::fitout::Stop::element`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Zone {
    /// Inside the street portal.
    Threshold = 0,
    /// The portal's route between its channels.
    ArrivalAxis = 1,
    /// Seating for people being met.
    ArrivalLounge = 2,
    /// The west lounge.
    WindLounge = 3,
    /// The east tea house.
    TeaHouse = 4,
    /// The reserved block's margin round the elevator hall ([`block`]).
    Block = 5,
    /// The reading room.
    ReadingRoom = 6,
    /// The gallery.
    Gallery = 7,
    /// The indoor garden.
    GardenCourt = 8,
    /// The cloakroom.
    Cloakroom = 9,
    /// The transit zone.
    Transit = 10,
    /// The stadium concourse.
    Concourse = 11,
    /// The wind bar.
    WindBar = 12,
    /// The open floor (the column bay and the heads' landing space).
    OpenFloor = 13,
    /// The columns.
    Structure = 14,
    /// The routes' floor.
    Routes = 15,
}

impl Zone {
    /// Its index: its elements' zone.
    pub const fn index(self) -> u32 {
        self as u32
    }
}

/// A zone of the plan's table: its rects and the point a walker reaches it at.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ZonePlace {
    /// The zone.
    pub zone: Zone,
    /// Its rects (the chamfers clip the corner zones).
    pub rects: &'static [Rect],
    /// A point inside it, clear of its columns, a walker reaches it at.
    pub reach: [f64; 2],
}

/// The plan's zones south of the north cross aisle and either side of the north side (section 4's table), each with its
/// reach point; the north side's are placed from the inputs ([`super::north`]).
pub const ZONES: [ZonePlace; 10] = [
    zone(
        Zone::Threshold,
        &[Rect::new([-76.0, 6.0], [-213.0, -200.0])],
        [-60.0, -206.5],
    ),
    zone(
        Zone::ArrivalAxis,
        &[Rect::new([-78.0, -18.0], [-200.0, -66.0])],
        [-60.0, -133.0],
    ),
    zone(
        Zone::ArrivalLounge,
        &[Rect::new([-12.0, 56.0], [-200.0, -66.0])],
        [22.0, -133.0],
    ),
    zone(
        Zone::WindLounge,
        &[Rect::new([-276.0, -80.0], [-211.0, -66.0])],
        [-150.0, -138.0],
    ),
    zone(
        Zone::TeaHouse,
        &[Rect::new([60.0, 276.0], [-211.0, -66.0])],
        [150.0, -138.0],
    ),
    zone(Zone::Block, &[Rect::new([-60.0, 48.0], [-50.0, 34.0])], [-45.0, 0.0]),
    zone(
        Zone::ReadingRoom,
        &[Rect::new([-276.0, -76.0], [-50.0, 34.0])],
        [-150.0, -8.0],
    ),
    zone(Zone::Gallery, &[Rect::new([62.0, 276.0], [-50.0, 34.0])], [150.0, -8.0]),
    zone(
        Zone::GardenCourt,
        &[Rect::new([-276.0, -88.0], [50.0, 211.0])],
        [-150.0, 150.0],
    ),
    zone(
        Zone::WindBar,
        &[Rect::new([110.0, 276.0], [50.0, 211.0])],
        [150.0, 150.0],
    ),
];

/// A zone's rects as laid, with the point a walker reaches it at.
#[derive(Clone, Debug, PartialEq)]
pub struct Zoned {
    /// The zone.
    pub zone: Zone,
    /// Its rects.
    pub rects: Vec<Rect>,
    /// A point inside it a walker reaches it at.
    pub reach: [f64; 2],
}

/// A zone's place.
const fn zone(zone: Zone, rects: &'static [Rect], reach: [f64; 2]) -> ZonePlace {
    ZonePlace { zone, rects, reach }
}

/// A route: one clear walk of `Plan.CLEAR_PRIMARY` on a tile field, along its rect's longer side.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Route {
    /// What it is.
    pub what: &'static str,
    /// Its rect.
    pub rect: Rect,
}

impl Route {
    /// Its two ends: the middle of the square of its width at each end of its length (where a walker of its width
    /// stands at its end).
    pub fn ends(&self) -> [[f64; 2]; 2] {
        let r = &self.rect;
        let [cx, cz] = r.centre();
        if r.width() >= r.depth() {
            let h = r.depth() * HALF;
            [[r.x[0] + h, cz], [r.x[1] - h, cz]]
        } else {
            let h = r.width() * HALF;
            [[cx, r.z[0] + h], [cx, r.z[1] - h]]
        }
    }
}

/// The routes drawn as data (section 4's "Routes"): the cross aisles, the links either side of the reserved block and
/// the service walk. The routes keyed to b6's rows are placed from the inputs ([`KeepOuts::reserve`]):
/// the portal's route on the street doorway, the north side's walks ([`super::north`]) and the landing walk beside the
/// landing.
pub const FIXED_ROUTES: [Route; 5] = [
    route("the south cross aisle", [-276.0, 276.0], [-64.0, -52.0]),
    route("the north cross aisle", NORTH_AISLE_X, [36.0, NORTH_AISLE_Z1]),
    route("the west link", [-74.0, -62.0], [-52.0, 36.0]),
    route("the east link", [50.0, 62.0], [-52.0, 36.0]),
    route("the service walk", [-86.0, -74.0], [NORTH_AISLE_Z1, 190.0]),
];
/// The north cross aisle's x span, glass to glass.
const NORTH_AISLE_X: [f64; 2] = [-276.0, 276.0];
/// The north cross aisle's north side, where the walks north of it start.
pub const NORTH_AISLE_Z1: f64 = 48.0;
/// The service walk's index in [`FIXED_ROUTES`].
const SERVICE_WALK: usize = 4;
/// The portal's route: from 2 inside the glass, where the zones start (b7 holds that strip), to the south cross aisle.
pub const STREET_ROUTE: &str = "the street portal's route";
const STREET_Z: [f64; 2] = [-213.0, -64.0];
/// The landing walk: between the cross aisles, west of the landing.
pub const LANDING_ROUTE: &str = "the landing walk";
const LANDING_Z: [f64; 2] = [-52.0, 36.0];

/// A route.
const fn route(what: &'static str, x: [f64; 2], z: [f64; 2]) -> Route {
    Route {
        what,
        rect: Rect::new(x, z),
    }
}

/// The columns' x (section 4's "Structure and ceiling").
pub const COLUMN_X: [f64; 4] = [-192.0, -96.0, 96.0, 192.0];
/// The columns' z.
pub const COLUMN_Z: [f64; 3] = [-125.0, 0.0, 118.0];

/// Every column's centre, x outer.
pub fn columns() -> Vec<[f64; 2]> {
    COLUMN_X
        .iter()
        .flat_map(|&x| COLUMN_Z.iter().map(move |&z| [x, z]))
        .collect()
}

/// The street lobby's primary walk's waypoint (section 10): on the landing walk, level with the core door.
pub const HALL_VIA: [[f64; 2]; 1] = [[-36.0, 0.0]];

/// The reserved block's bounds (section 4's table).
pub const BLOCK: Rect = Rect::new([-60.0, 48.0], [-50.0, 34.0]);
/// The concierge's span along z, either side of the core door's axis.
pub const CONCIERGE_Z: [f64; 2] = [-18.0, 18.0];

/// A piece zone of the reserved block's layout (section 4's "The block's layout").
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BlockPart {
    /// The concierge: desk, staff and the lined back wall with the wordmark.
    Concierge,
    /// The west strip south of the concierge.
    WestSouth,
    /// The west strip north of the concierge.
    WestNorth,
    /// The landing's flank south of it.
    FlankSouth,
    /// The landing's flank north of it.
    FlankNorth,
    /// The shell's south strip.
    SouthStrip,
    /// The shell's east strip.
    EastStrip,
    /// The shell's north strip.
    NorthStrip,
}

/// The reserved block's piece zones round the core `shell` and its `landing` (the inputs'), west of the landing `walk`
/// and round the shell to the block's bounds.
pub fn block(shell: &Rect, landing: &Rect, walk: &Rect) -> Vec<(BlockPart, Rect)> {
    let west = [BLOCK.x[0], walk.x[0]];
    let flank = [landing.x[0], shell.x[0]];
    vec![
        (BlockPart::Concierge, Rect::new(west, CONCIERGE_Z)),
        (BlockPart::WestSouth, Rect::new(west, [BLOCK.z[0], CONCIERGE_Z[0]])),
        (BlockPart::WestNorth, Rect::new(west, [CONCIERGE_Z[1], BLOCK.z[1]])),
        (BlockPart::FlankSouth, Rect::new(flank, [BLOCK.z[0], landing.z[0]])),
        (BlockPart::FlankNorth, Rect::new(flank, [landing.z[1], BLOCK.z[1]])),
        (
            BlockPart::SouthStrip,
            Rect::new([shell.x[0], BLOCK.x[1]], [BLOCK.z[0], shell.z[0]]),
        ),
        (BlockPart::EastStrip, Rect::new([shell.x[1], BLOCK.x[1]], shell.z)),
        (
            BlockPart::NorthStrip,
            Rect::new([shell.x[0], BLOCK.x[1]], [shell.z[1], BLOCK.z[1]]),
        ),
    ]
}

/// What a keep-out keeps clear.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum KeepKind {
    /// A route ([`KeepOuts::routes`]' index).
    Route(usize),
    /// The core shell round the elevator hall (b6's).
    Shell,
    /// The landing before the core door (the move's).
    Landing,
    /// A row of the Below heads (the stair's guard, the service shaft and its door).
    Heads,
    /// The Below stair's opening in the floor.
    Stair,
    /// A stadium door's leaf's track: its open and closed poses.
    Track,
    /// A column and its clearance ([`columns`]' index).
    Column(usize),
}

impl KeepKind {
    /// Whether the floor's finish (a tile field, its top at `Detail.FINISH_T`) may lie in it: a route, the landing or a
    /// column's clearance, never the shell, the heads, the stair's opening or a leaf's track.
    pub fn takes_floor(self) -> bool {
        matches!(self, Self::Route(_) | Self::Landing | Self::Column(_))
    }
}

/// A keep-out: what it keeps and its rect, over the hall's floor.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct KeepOut {
    /// What it keeps.
    pub kind: KeepKind,
    /// Its rect.
    pub rect: Rect,
}

/// The hall's keep-outs, reserved before any piece.
#[derive(Clone, Debug, PartialEq)]
pub struct KeepOuts {
    /// Every keep-out.
    pub all: Vec<KeepOut>,
    /// The core shell's rect, when the inputs have one.
    pub shell: Option<Rect>,
    /// The landing's rect, when the inputs have one.
    pub landing: Option<Rect>,
    /// The routes: the portal's route, [`FIXED_ROUTES`], the north side's walks and the landing walk, in that order.
    pub routes: Vec<Route>,
    /// The north side's zones.
    pub north: Vec<Zoned>,
}

impl KeepOuts {
    /// The keep-outs of the inputs' hall: its Lobby stop volumes at the floor (the shell and the landing), the heads'
    /// rows and the stair's opening, the stadium doors' leaf tracks, the routes and each column with its ring and
    /// `Plan.CLEAR_COLUMN` round it.
    pub fn reserve(inputs: &FitoutInputs<'_>, frame: &StudyFrame<'_>, v: &HallValues) -> Result<Self> {
        let mut out = Self {
            all: Vec::new(),
            shell: None,
            landing: None,
            routes: Vec::new(),
            north: Vec::new(),
        };
        out.stops(inputs, frame);
        let ground = &inputs.ground.out.rows;
        let heads = ground.get(&heads_element(inputs.place.tower)).into_iter().flatten();
        for row in heads {
            out.push_row(KeepKind::Heads, row, frame);
        }
        let stair = inputs.places.stair.iter().map(|p| frame.study(p.at_z(FLOOR)).0);
        if let Some(rect) = Rect::bounds(stair) {
            out.all.push(KeepOut {
                kind: KeepKind::Stair,
                rect,
            });
        }
        let tracks = tracks(inputs, frame);
        for rect in &tracks {
            out.all.push(KeepOut {
                kind: KeepKind::Track,
                rect: *rect,
            });
        }
        let fixed = out.fixed(inputs, frame, &tracks)?;
        let north = north(&fixed, v)?;
        out.north = north.zones;
        out.routes = routes(inputs, frame, v, north.routes, out.landing)?;
        for (i, r) in out.routes.iter().enumerate() {
            out.all.push(KeepOut {
                kind: KeepKind::Route(i),
                rect: r.rect,
            });
        }
        for (i, c) in columns().into_iter().enumerate() {
            out.all.push(KeepOut {
                kind: KeepKind::Column(i),
                rect: column_rect(c, v).grown(v.clear_column),
            });
        }
        Ok(out)
    }

    /// Reserves the inputs' Lobby stop volumes at the floor: the shell and the landing.
    fn stops(&mut self, inputs: &FitoutInputs<'_>, frame: &StudyFrame<'_>) {
        let at_floor = inputs
            .stops
            .iter()
            .filter(|s| s.floor == LOBBY && s.z[0] <= FLOOR && FLOOR <= s.z[1]);
        for stop in at_floor {
            let pts = stop.poly.iter().map(|p| frame.study(p.at_z(FLOOR)).0);
            let Some(rect) = Rect::bounds(pts) else {
                continue;
            };
            let kind = match stop.role {
                StopRole::Landing => {
                    self.landing = Some(rect);
                    KeepKind::Landing
                }
                StopRole::Shell | StopRole::Storey => {
                    self.shell = Some(rect);
                    KeepKind::Shell
                }
            };
            self.all.push(KeepOut { kind, rect });
        }
    }

    /// The landing walk, when the inputs have a landing.
    pub fn landing_walk(&self) -> Option<&Route> {
        self.routes.iter().find(|r| r.what == LANDING_ROUTE)
    }

    /// Every zone's rects, each less the routes that cross it, with their reach points.
    pub fn zones(&self) -> Vec<Zoned> {
        let fixed = ZONES.iter().map(|z| Zoned {
            zone: z.zone,
            rects: z.rects.to_vec(),
            reach: z.reach,
        });
        fixed
            .chain(self.north.iter().cloned())
            .map(|mut z| {
                for r in &self.routes {
                    z.rects = z.rects.iter().flat_map(|p| p.minus(&r.rect)).collect();
                }
                z
            })
            .collect()
    }

    /// What the north side is placed from: the stadium doorways with their tracks, the stair's arrival edge and guard
    /// (the heads' rows clear of the shaft), the shaft, the service walk, the garden court's edge and the floor's
    /// keep-outs reserved so far.
    fn fixed(&self, inputs: &FitoutInputs<'_>, frame: &StudyFrame<'_>, tracks: &[Rect]) -> Result<Fixed> {
        let study = |pts: &[Vec2]| Rect::bounds(pts.iter().map(|p| frame.study(p.at_z(FLOOR)).0));
        let places = inputs.places;
        let shaft = study(&places.shaft).ok_or_else(|| missing(SHAFT))?;
        let arrival = study(&places.arrival).ok_or_else(|| missing(ARRIVAL))?;
        let guard = self
            .all
            .iter()
            .filter(|k| k.kind == KeepKind::Heads && !k.rect.overlaps(&shaft))
            .flat_map(|k| [[k.rect.x[0], k.rect.z[0]], [k.rect.x[1], k.rect.z[1]]]);
        let guard = Rect::bounds(guard).ok_or_else(|| missing(GUARD))?;
        let mut xs: Vec<f64> = doorways(inputs, frame)
            .into_iter()
            .filter(|d| d.0 == DOOR_STADIUM)
            .map(|d| d.1)
            .collect();
        xs.sort_by(f64::total_cmp);
        // A track is its nearest stadium doorway's.
        let nearest = |t: &Rect| {
            let x = t.centre()[0];
            xs.iter()
                .copied()
                .min_by(|a, b| (a - x).abs().total_cmp(&(b - x).abs()))
        };
        let mut doors = Vec::new();
        for &x in &xs {
            let mine = tracks
                .iter()
                .filter(|t| nearest(t) == Some(x))
                .flat_map(|t| [[t.x[0], t.z[0]], [t.x[1], t.z[1]]]);
            let tracks = Rect::bounds(mine).ok_or_else(|| missing(DOOR_STADIUM))?;
            doors.push(Door { x, tracks });
        }
        let garden = ZONES.iter().find(|z| z.zone == Zone::GardenCourt);
        Ok(Fixed {
            doors,
            arrival: arrival.x,
            guard,
            shaft,
            service: FIXED_ROUTES[SERVICE_WALK].rect,
            garden_x1: garden
                .and_then(|z| z.rects.first())
                .map_or(f64::NEG_INFINITY, |r| r.x[1]),
            holes: self.floor_holes(),
        })
    }

    /// Reserves `row`'s footprint as a keep-out of `kind`.
    fn push_row(&mut self, kind: KeepKind, row: &GameRow, frame: &StudyFrame<'_>) {
        let pts = corners(&row.part).into_iter().map(|p| frame.study(p).0);
        if let Some(rect) = Rect::bounds(pts) {
            self.all.push(KeepOut { kind, rect });
        }
    }

    /// The keep-outs the floor's finish stays out of: the holes in a tile field.
    pub fn floor_holes(&self) -> Vec<Rect> {
        self.all
            .iter()
            .filter(|k| !k.kind.takes_floor())
            .map(|k| k.rect)
            .collect()
    }

    /// The first keep-out other than `own` that `rect` shares area with.
    pub fn meets(&self, rect: &Rect, own: KeepKind) -> Option<&KeepOut> {
        self.all.iter().find(|k| k.kind != own && k.rect.overlaps(rect))
    }
}

/// Each stadium door leaf's track: the bounds of its leaf's rows built (parked open) and of its leaf moved to its
/// closed pose.
fn tracks(inputs: &FitoutInputs<'_>, frame: &StudyFrame<'_>) -> Vec<Rect> {
    let mut out = Vec::new();
    for leaf in &inputs.ground.leaves {
        let Some(rows) = inputs.ground.out.rows.get(&leaf.element) else {
            continue;
        };
        let parts: Vec<&GameRow> = leaf.rows.iter().filter_map(|&i| rows.get(i)).collect();
        let closed = parts.first().map(|r| {
            let mut part = r.part.clone();
            let [x, y, z, yaw, pitch, roll] = leaf.closed;
            part.centre = Vec3::new(x, y, z);
            part.angles = [yaw, pitch, roll];
            part
        });
        let pts = parts
            .iter()
            .map(|r| &r.part)
            .chain(closed.as_ref())
            .flat_map(corners)
            .map(|p| frame.study(p).0);
        out.extend(Rect::bounds(pts));
    }
    out
}

/// The street lobby's doorways: each one's kind and its centre's study x.
fn doorways(inputs: &FitoutInputs<'_>, frame: &StudyFrame<'_>) -> Vec<(&'static str, f64)> {
    inputs
        .ground
        .changes
        .iter()
        .filter_map(|c| match c {
            StudyChange::Doorway { kind, centre, .. } => Some((*kind, frame.study(centre.at_z(FLOOR)).0[0])),
            _ => None,
        })
        .collect()
}

/// The routes: the portal's route centred on the street doorway, [`FIXED_ROUTES`], the north side's `north` walks and
/// the landing walk beside the landing, when there is one. Each is `Plan.CLEAR_PRIMARY` wide.
fn routes(
    inputs: &FitoutInputs<'_>,
    frame: &StudyFrame<'_>,
    v: &HallValues,
    north: Vec<Route>,
    landing: Option<Rect>,
) -> Result<Vec<Route>> {
    let half = v.clear_primary * HALF;
    let doors = doorways(inputs, frame);
    let street = doors
        .iter()
        .find(|d| d.0 == DOOR_STREET)
        .ok_or_else(|| missing(DOOR_STREET))?;
    let mut out = vec![route(STREET_ROUTE, [street.1 - half, street.1 + half], STREET_Z)];
    out.extend(FIXED_ROUTES);
    out.extend(north);
    if let Some(l) = landing {
        out.push(route(LANDING_ROUTE, [l.x[0] - v.clear_primary, l.x[0]], LANDING_Z));
    }
    Ok(out)
}

/// The error of an input the layout keys a route to and the ground level doesn't hold.
fn missing(what: &str) -> FacadeError {
    FacadeError::UnknownKey {
        table: GROUND_DOORS,
        key: what.to_owned(),
    }
}

/// The table [`missing`] names: the ground level's doorways, leaves and heads.
const GROUND_DOORS: &str = "the ground level's doorways and heads";
/// The service shaft (`Places::shaft`).
const SHAFT: &str = "the service shaft";
/// The Below stair's arrival edge (`Places::arrival`).
const ARRIVAL: &str = "the Below stair's arrival edge";
/// The Below stair's guard (the heads' rows clear of the shaft).
const GUARD: &str = "the Below stair's guard";

/// The plan rect a column at `c` takes: its rings, `Detail.RECESS` proud of its radius.
pub fn column_rect(c: [f64; 2], v: &HallValues) -> Rect {
    Rect::new([c[0], c[0]], [c[1], c[1]]).grown(v.col_r + v.recess)
}
