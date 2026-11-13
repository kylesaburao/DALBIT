//! The fit-out's shared furniture library (brief 64 item 32): the pieces two or more packages ask for, each ported
//! from its house constructor. A piece one package alone asks for stays in that package.
//!
//! **The API.** A piece is a pure function of:
//! - a [`Frame`]: a point in plan coordinates (x, y, and z the height above the street; the page's plan frame), the
//!   piece's origin on its floor, and a yaw in plan degrees counter-clockwise from plan +x, the same sense as the
//!   towers' yaws (`docs/detail-notes/64/rust-facades.md` section 7). A piece builds in its own frame (local x along
//!   it, local y toward its front, the way a sitter faces, z up) and turns once, through the frame;
//! - its finish set: a small struct of finish keys, one per role (a `K:SeoulTowers.*` or `P:*` key the caller
//!   chooses), so a piece takes no finish of its own;
//! - the size parameters its house constructor has (a bench's length and depth), with the house's fixed values from
//!   [`PieceValues`], read from Kit;
//! - the source tag its rows take: its row `k` takes the tag's call plus `k`.
//!
//! It returns a [`PieceOut`]: its rows ([`GameRow`], a Seat with the `seat` flag) and its lights ([`GameLight`], each
//! `part` an index into the piece's own rows). [`PieceOut::into_out`] gives it as a package's output for one element,
//! and `GameOut::merge` moves each light's index past the element's rows already there, so a package adds pieces to an
//! element one after another.
//!
//! **The merged list** from the five plans' asks (`docs/detail-notes/64/fitout/<package>/plan.md`: gust-lobby section
//! 10 (GL), needle-lobby section 3 (NL), needle-sky section 9 (NS), skygate-lobby section 4 to the totem (SL) and
//! skygate-sky section 7 (SS)). "Parts" is the plans' count of the house piece at its house size, from the offline
//! mock build of `studio/build/Build`. Rows marked built are built.
//!
//! | Piece | Packages | House constructor | Parts |
//! |---|---|---|---|
//! | bench ([`bench`], built; lobby bench; back rail, long and dining forms) | GL NL NS SL SS | `Circulation.luau` `hallBench` | 9 |
//! | sofa ([`sofa`], built) | GL NL NS SL SS | `Hall.luau` `waitingLounge`, `Fitout.luau` `loungeChair` (shared: `pieces/lounge_chair.rs`) | 35 |
//! | armchair | GL NL NS SL SS | `Hall.luau` `waitingLounge`, `Fitout.luau` `loungeChair` (shared: `pieces/lounge_chair.rs`) | 22 |
//! | wing chair | GL NL NS | `Fitout.luau` `loungeChair` (shared: `pieces/lounge_chair.rs`) | 31 |
//! | club lounge chair | GL NL | `Fitout.luau` `loungeChair` (shared: `pieces/lounge_chair.rs`) | 26 |
//! | dining chair | GL NS SL | `Furniture.luau` `chair`, `koreanChair` | 48 |
//! | counter stool (backless; back and swivel) | GL NL NS SL SS | `Furniture.luau` `counterStool`, `stool` | 33, 38 |
//! | round bar stool | GL NL | `Furniture.luau` `barStool` | 38 |
//! | floor seat | NL NS | `Fitout.luau` `bench` at one seat | 8 |
//! | low table (A7; inlaid) | GL NL NS SL SS | `Hall.luau` `waitingLounge`, `Fitout.luau` `loungeTable` | 36 |
//! | side table | GL NL SL SS | `Fitout.luau` `roundTable` (SS's: the lounger side table, `Service.luau`, 33) | 12 |
//! | cafe table (table for four) | GL NS SL | the dining table (SL's count) | 20 |
//! | long table | GL SL | the dining table, long (GL 30, SL 40) | 30 to 40 |
//! | standing table | GL NL NS SL | `Fitout.luau` `standingTable` | 3 |
//! | game table | NL SS | `Fitout.luau` `loungeTable` with a board (SS's: `Service.luau:1199`, 84) | 36 |
//! | horseshoe booth | GL NS | `Fitout.luau` `horseshoe` | 398 |
//! | bar counter | GL NL NS SL SS | `Fitout.luau` `barCounter` | 129 |
//! | back bar (gantry, with bottles) | GL NS SL SS | `Fitout.luau` `backBar` | 41, bottles 60 |
//! | under-bar | NS SS | `Fitout.luau` `underBar` | 82 |
//! | desk (with props) ([`desk`], built) | GL NL NS | `Hall.luau` `desk`, `deskProps` | 25 |
//! | console with jar ([`console`], built) | GL NL NS SL SS | `Circulation.luau` `hallConsole`, `moonJar` | 20 |
//! | sideboard | NL NS | `Fitout.luau` `sideboard` | 27 |
//! | service station with ware | NS SS | `Fitout.luau` `sideboard`, `Dining.luau` ware | 72 |
//! | table props (tea set, tray, glasses, books) | NL NS SS | `Props.luau` `tableSetting`, `deskProps` | 12 to 60 |
//! | rug (deck mat) | GL NL NS SL SS | `Fitout.luau` `rug` | 24 |
//! | slat screen ([`slat_screen`], built) | GL NL NS SL SS | `Fitout.luau` `slatScreen` | 17 |
//! | kumiko screen | NL NS | `Fitout.luau` `screen` | 75 |
//! | byeongpung (folding screen) | NL NS SS | `Fitout.luau` `byeongpung` | 30 |
//! | bookcase (wall shelves with books) | GL NS SL | `Fitout.luau` `wallShelves`, UMBRA's bookcases | 68 to 248 |
//! | display wall (freestanding wall) | GL NL SL | `Architecture.luau` `panelled` | 5, framed 34 |
//! | vitrine | GL NL NS SL SS | `Circulation.luau` `hallVitrine` | 18 |
//! | hanging scroll | GL NL NS | the ink scroll (`Ink.luau`) | 60 |
//! | plinth (vase plinth, stacked forms) | GL NL SL | `Hall.luau` `vasePlinths` | 9 |
//! | planter (with or without a tree; a trough is a long one) ([`planter`], built) | GL NL NS SL SS | `Fitout.luau` `planter` | 25 |
//! | tree | NL NS | `Fitout.luau` `tree` | 16 |
//! | bamboo planter | GL NL NS SL SS | `Circulation.luau` `bamboo` | 32 |
//! | seokdeung (stone lantern) | GL NL NS SS | `Hall.luau` `seokdeung` | 11 |
//! | hanji lantern (standing and hanging) | GL SL SS | `Hall.luau` `lantern` | 21 |
//! | table lamp (table lantern) | GL NL SL SS | `Fitout.luau` `lamp`, `detailedLamp` | 6 |
//! | floor lamp | GL NL SL | `Fitout.luau` `floorLamp` | 6 |
//! | pendant | GL NL NS | the stair's pendant (`Circulation.luau`) | 11 |
//! | post lantern | GL SS | `StreetKit.luau` `lantern` | 8 to 15 |
//! | sconce | NL SL | `Fitout.luau` `sconce` | 2 |
//! | uplight | NS SL | none (NS prices it at 3) | 2 to 3 |
//! | raft with hangers (ceiling raft) | GL NL NS SL SS | `Raft.luau` `raft` | 70 (40 to 220) |
//! | downlight | GL NL NS SL SS | `Fitout.luau` `downlight` | 5 |
//! | cove | GL NL NS | `Fitout.luau` `cove` | 3 |
//! | ceiling service group | GL NL SL | `Fitout.luau` `ceilingService` | 2 each, 7 to 24 a group |
//! | tile field (with wedge cuts and joints) | GL NL NS SL | `Surfaces.luau` `tileField` | 1 a tile |
//! | inlay strip | NL SL | `Architecture.luau` `inlays` | 1 a strip |
//! | skirting run | GL NL NS SL | `Architecture.luau` skirting | 1 to 2 a run |
//! | lined wall (wainscot, slats, crown) | GL NL SL SS | `Core.luau` `cladWall`, `panelled` | 1.4 a stud |
//! | door with frame and hardware | GL NL SL | `Walls.luau` `door`, `Architecture.luau` `casing` | 6 |
//! | lean or foot rail | NL NS SS | `Fitout.luau` `footRail`, `ledge` (SS's: `Service.luau:1178`, 10) | 9 |
//! | coat rack | GL NL SL | `Fitout.luau` `coatRack` | 9 to 15 |
//! | bin | GL SS | `StreetKit.luau` `bin` | 4 |
//! | sign plate (its text a sign row) | GL NL NS SL SS | `Circulation.luau` `sign`, `Fitout.luau` `wordmark` | 1 to 6 |
//! | sign totem | GL SL SS | `Circulation.luau` `sign` on a post | 8 |
//!
//! Kept in their packages (one asks): GL's raised platform, round column, restroom fittings and ticket kiosk; NL's
//! pavilion, bottle wall, backlit hanji field, hero moon and garden stone, paving, stepping stones and moss; NS's city
//! model, art screen, display wall, pool, planted bed, tea deck, viewing steps, telescope and floor glow strip (its
//! own by its plan); SL's tteulsal screen, tea pavilion and planting bed; SS's lift lobby dressing (at its nine stops),
//! high-top, framed hanji panel, patio heater, fire bowl, string-light run, umbrella, throw, telescope, cabana,
//! lounger, pyeongsang, tea table with cushions, tea kiosk and bollard light.

use cache::{Fingerprint, FingerprintBuilder};
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use crate::Result;
use crate::game::{GameLight, GameOut, GameRow, RowFlags};
use crate::lower::row::PartRow;
use crate::lower::solid::{Solid, cuboid};
use crate::names::ElementId;
use crate::study::PieceTag;

mod console;
mod desk;
mod lounge_chair;
mod planter;
mod slat_screen;
mod sofa;

pub use console::{ConsoleFinish, ConsoleValues, console};
pub use desk::{DESK_PLATE, DeskFinish, DeskValues, desk};
pub use lounge_chair::{LoungeFinish, LoungeValues};
pub use planter::{PlanterFinish, PlanterTree, PlanterValues, planter};
pub use slat_screen::{SlatScreenFinish, SlatScreenValues, slat_screen};
pub use sofa::sofa;

/// The fingerprint domain of the pieces' Kit values.
const DOMAIN: &str = "seoul-facades.game.fitout.pieces";
/// A solid piece of furniture: players meet it and it casts a shadow.
const SOLID: RowFlags = RowFlags {
    collide: true,
    seat: false,
    shadow: true,
};
/// A Seat that is also the visible piece it sits on (a bench's middle slat).
const SEAT: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: true,
};
/// A part players pass through that casts a shadow (Kit's `decor`).
const DECOR: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: true,
};
/// A part players pass through that casts no shadow (Props' `PROP`: Kit's `decor` with `CastShadow` off).
const PROP: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: false,
};
/// A half and a middle.
const HALF: f64 = 0.5;

/// `Kit.Plan.SEAT_Z`.
const SEAT_Z: [&str; 2] = ["Plan", "SEAT_Z"];
/// `Kit.Plan.SEAT_PITCH`.
const SEAT_PITCH: [&str; 2] = ["Plan", "SEAT_PITCH"];
/// `Kit.Detail.SEAT_T`.
const SEAT_T: [&str; 2] = ["Detail", "SEAT_T"];
/// `Kit.Detail.KICK_D`.
const KICK_D: [&str; 2] = ["Detail", "KICK_D"];
/// `Kit.Detail.KICK_H`.
const KICK_H: [&str; 2] = ["Detail", "KICK_H"];
/// `Kit.Detail.COPLANAR_SET`.
const COPLANAR_SET: [&str; 2] = ["Detail", "COPLANAR_SET"];
/// `Kit.Detail.LEDGE_T`.
const LEDGE_T: [&str; 2] = ["Detail", "LEDGE_T"];
/// `Kit.Detail.RECESS`.
const RECESS: [&str; 2] = ["Detail", "RECESS"];
/// `Kit.Detail.SABOT_H`.
const SABOT_H: [&str; 2] = ["Detail", "SABOT_H"];
/// `Kit.Detail.COLLAR_D`.
const COLLAR_D: [&str; 2] = ["Detail", "COLLAR_D"];
/// `Kit.Detail.STOOL_LEG_FOOT`.
const STOOL_LEG_FOOT: [&str; 2] = ["Detail", "STOOL_LEG_FOOT"];
/// `Kit.LiftHall.BENCH_SET`.
const BENCH_SET: [&str; 2] = ["LiftHall", "BENCH_SET"];
/// `Kit.LiftHall.BENCH_PLINTH_W`.
const BENCH_PLINTH_W: [&str; 2] = ["LiftHall", "BENCH_PLINTH_W"];
/// `Kit.LiftHall.BENCH_BATTEN_H`.
const BENCH_BATTEN_H: [&str; 2] = ["LiftHall", "BENCH_BATTEN_H"];
/// `Kit.LiftHall.SLAT_W`.
const SLAT_W: [&str; 2] = ["LiftHall", "SLAT_W"];
/// `Kit.LiftHall.BENCH_SLAT_GAP`.
const BENCH_SLAT_GAP: [&str; 2] = ["LiftHall", "BENCH_SLAT_GAP"];

/// The house's fixed values the pieces read, studs, each from its Kit path.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PieceValues {
    /// `Kit.Plan.SEAT_Z`: a seat's top over its floor.
    pub seat_z: f64,
    /// `Kit.Plan.SEAT_PITCH`: one sitter's width.
    pub seat_pitch: f64,
    /// `Kit.Detail.SEAT_T`: a Seat's thickness.
    pub seat_t: f64,
    /// `Kit.Detail.KICK_D`: a kick's set-back.
    pub kick_d: f64,
    /// `Kit.Detail.KICK_H`: a kick's height.
    pub kick_h: f64,
    /// `Kit.Detail.COPLANAR_SET`: the set-back that keeps two faces off one plane, and so the thinnest part a piece
    /// lays (its rows' floor; a thinner part would break the set-backs).
    pub coplanar_set: f64,
    /// `Kit.Detail.LEDGE_T`: a ledge board's (a top's, a lip's) thickness.
    pub ledge_t: f64,
    /// `Kit.Detail.RECESS`: a shadow line's set-back, and a lip's stand proud.
    pub recess: f64,
    /// `Kit.Detail.SABOT_H`: a brass sabot's height under a leg or base.
    pub sabot_h: f64,
    /// `Kit.Detail.COLLAR_D`: a collar's reach past its post.
    pub collar_d: f64,
    /// `Kit.Detail.STOOL_LEG_FOOT`: a slim leg's section at its foot.
    pub stool_leg_foot: f64,
    /// The bench's values.
    pub bench: BenchValues,
    /// The lounge chair's values (the sofa's and the armchair's).
    pub lounge: LoungeValues,
    /// The slat screen's values.
    pub slat_screen: SlatScreenValues,
    /// The planter's values.
    pub planter: PlanterValues,
    /// The console's and its jar's values.
    pub console: ConsoleValues,
    /// The desk's and its props' values.
    pub desk: DeskValues,
}

/// The lobby bench's values (`Kit.LiftHall`), studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct BenchValues {
    /// `BENCH_SET`: the plinths' set-back from the seat's front and ends.
    pub set: f64,
    /// `BENCH_PLINTH_W`: a plinth's length along the bench.
    pub plinth_w: f64,
    /// `BENCH_BATTEN_H`: a batten's height under the slats.
    pub batten_h: f64,
    /// `SLAT_W`: a slat's width.
    pub slat_w: f64,
    /// `BENCH_SLAT_GAP`: the gap between the slats.
    pub slat_gap: f64,
}

impl PieceValues {
    /// Reads them from `kit`, with the fingerprint of their text.
    pub fn read(kit: &Kit) -> std::result::Result<(Self, Fingerprint), kit::KitError> {
        let paths = [
            SEAT_Z,
            SEAT_PITCH,
            SEAT_T,
            KICK_D,
            KICK_H,
            COPLANAR_SET,
            LEDGE_T,
            RECESS,
            SABOT_H,
            COLLAR_D,
            STOOL_LEG_FOOT,
            BENCH_SET,
            BENCH_PLINTH_W,
            BENCH_BATTEN_H,
            SLAT_W,
            BENCH_SLAT_GAP,
        ];
        let mut print = FingerprintBuilder::new(DOMAIN);
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let (lounge, print) = LoungeValues::read(kit, print)?;
        let (slat_screen, print) = SlatScreenValues::read(kit, print)?;
        let (planter, print) = PlanterValues::read(kit, print)?;
        let (console, print) = ConsoleValues::read(kit, print)?;
        let (desk, print) = DeskValues::read(kit, print)?;
        let values = Self {
            seat_z: kit.number(&SEAT_Z)?,
            seat_pitch: kit.number(&SEAT_PITCH)?,
            seat_t: kit.number(&SEAT_T)?,
            kick_d: kit.number(&KICK_D)?,
            kick_h: kit.number(&KICK_H)?,
            coplanar_set: kit.number(&COPLANAR_SET)?,
            ledge_t: kit.number(&LEDGE_T)?,
            recess: kit.number(&RECESS)?,
            sabot_h: kit.number(&SABOT_H)?,
            collar_d: kit.number(&COLLAR_D)?,
            stool_leg_foot: kit.number(&STOOL_LEG_FOOT)?,
            bench: BenchValues {
                set: kit.number(&BENCH_SET)?,
                plinth_w: kit.number(&BENCH_PLINTH_W)?,
                batten_h: kit.number(&BENCH_BATTEN_H)?,
                slat_w: kit.number(&SLAT_W)?,
                slat_gap: kit.number(&BENCH_SLAT_GAP)?,
            },
            lounge,
            slat_screen,
            planter,
            console,
            desk,
        };
        Ok((values, print.finish()))
    }
}

/// A piece's frame (the module doc): its origin in plan, on its floor, and its yaw in plan degrees counter-clockwise
/// from plan +x.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Frame {
    /// The origin: plan x and y, and z the floor's height.
    pub origin: Vec3,
    /// The yaw, degrees.
    pub yaw: f64,
}

impl Frame {
    /// The plan direction of local x.
    pub fn x(&self) -> Vec3 {
        let (s, c) = self.yaw.to_radians().sin_cos();
        Vec3::new(c, s, 0.0)
    }

    /// The plan direction of local y (local x turned a quarter counter-clockwise).
    pub fn y(&self) -> Vec3 {
        let (s, c) = self.yaw.to_radians().sin_cos();
        Vec3::new(-s, c, 0.0)
    }

    /// The plan point of local `p`.
    pub fn at(&self, p: Vec3) -> Vec3 {
        self.origin + self.dir(p)
    }

    /// The plan direction of local direction `d` (turned by the yaw, not moved).
    pub fn dir(&self, d: Vec3) -> Vec3 {
        self.x() * d.x + self.y() * d.y + Vec3::Z * d.z
    }
}

/// A piece's rows and lights; each light's `part` indexes the piece's rows.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct PieceOut {
    /// The rows.
    pub rows: Vec<GameRow>,
    /// The lights.
    pub lights: Vec<GameLight>,
}

impl PieceOut {
    /// The piece as a package's output for element `id`.
    pub fn into_out(self, id: ElementId) -> GameOut {
        let mut out = GameOut::default();
        if !self.rows.is_empty() {
            out.rows.insert(id, self.rows);
        }
        if !self.lights.is_empty() {
            out.lights.insert(id, self.lights);
        }
        out
    }
}

/// Lays a piece's parts in its frame: a box from its local low corner to its high one, square to the frame, its
/// sizes along local x, local y and up, so a Seat's look is local y ([`Layer::add`]), or any shape on local axes of
/// its own ([`Layer::solid`]); row `k` takes the source's call plus `k`, and no part is thinner than
/// [`PieceValues::coplanar_set`]. The shared pieces and a package's own pieces lay their parts with it.
pub(super) struct Layer<'a> {
    frame: &'a Frame,
    source: PieceTag,
    floor: f64,
    out: PieceOut,
}

impl<'a> Layer<'a> {
    /// An empty piece in `frame`, its rows sourced from `source`, with the house values `v`.
    pub(super) fn new(frame: &'a Frame, source: PieceTag, v: &PieceValues) -> Self {
        Self {
            frame,
            source,
            floor: v.coplanar_set,
            out: PieceOut::default(),
        }
    }

    /// Adds the local box from `lo` to `hi` with `finish` and `flags`; returns its row's index.
    pub(super) fn add(&mut self, lo: Vec3, hi: Vec3, finish: &FinishKey, flags: RowFlags) -> Result<usize> {
        let size = hi - lo;
        let centre = self.frame.at((lo + hi) * HALF);
        let solid = cuboid(centre, self.frame.x(), self.frame.y(), [size.x, size.y, size.z]);
        self.push(&solid, finish, flags)
    }

    /// Adds a part of any `shape` (a Cyl's axis is its `u`) at local `centre`, its local unit `axes` `u`, `v`, `w`
    /// (square, `u x v = w`) and its `size` along them, with `finish` and `flags`; the frame turns the centre and the
    /// axes. Returns its row's index. The one path for a part that isn't a frame-square box (a tube, a disc, a tilted
    /// box).
    pub(super) fn solid(
        &mut self,
        shape: Shape,
        centre: Vec3,
        axes: [Vec3; 3],
        size: [f64; 3],
        finish: &FinishKey,
        flags: RowFlags,
    ) -> Result<usize> {
        let solid = Solid {
            shape,
            centre: self.frame.at(centre),
            axes: axes.map(|a| self.frame.dir(a)),
            size,
        };
        self.push(&solid, finish, flags)
    }

    /// Adds `solid`, in plan, as the next row, sourced from the source's call plus its index; returns the index.
    fn push(&mut self, solid: &Solid, finish: &FinishKey, flags: RowFlags) -> Result<usize> {
        let k = self.out.rows.len();
        let tag = PieceTag {
            call: self.source.call.saturating_add(u32::try_from(k).unwrap_or(u32::MAX)),
            ..self.source
        };
        let part = PartRow::with_floor(solid, finish, tag, self.floor)?;
        self.out.rows.push(GameRow {
            part,
            flags,
            name: None,
        });
        Ok(k)
    }

    /// The piece laid.
    pub(super) fn finish(self) -> PieceOut {
        self.out
    }
}

/// The bench's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct BenchFinish {
    /// The two plinths and their kicks (the house's `LiftHallStone`).
    pub plinth: FinishKey,
    /// The battens, slats and the Seats' slat (the house's `LiftHallWalnut`).
    pub timber: FinishKey,
}

/// A bench (`Circulation.luau` `hallBench`), `length` along local x centred on the frame's origin and `depth` along
/// local y, its back at `-depth / 2` and its front, which its sitters face, at `+depth / 2`: two plinths
/// [`BenchValues::plinth_w`] long, [`BenchValues::set`] in from the seat's ends and front, each kicked all round
/// ([`PieceValues::kick_d`] in, [`PieceValues::kick_h`] high) under a batten [`BenchValues::batten_h`] high; on the
/// battens an odd number of slats about [`BenchValues::slat_w`] wide, [`BenchValues::slat_gap`] apart and
/// [`PieceValues::seat_t`] thick, their tops at [`PieceValues::seat_z`]. The middle slat is the Seats, one per whole
/// [`PieceValues::seat_pitch`] of the length (at least one).
pub fn bench(
    frame: &Frame,
    length: f64,
    depth: f64,
    finish: &BenchFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let b = &v.bench;
    let mut lay = Layer::new(frame, source, v);
    let (back, front) = (-depth * HALF, depth * HALF);
    let (left, right) = (-length * HALF, length * HALF);
    let z_seat = v.seat_z;
    let z_slat = z_seat - v.seat_t;
    let z_batten = z_slat - b.batten_h;
    let plinth_front = front - b.set;
    for x0 in [left + b.set, right - b.set - b.plinth_w] {
        let x1 = x0 + b.plinth_w;
        lay.add(
            Vec3::new(x0, back, v.kick_h),
            Vec3::new(x1, plinth_front, z_batten),
            &finish.plinth,
            SOLID,
        )?;
        lay.add(
            Vec3::new(x0 + v.kick_d, back + v.kick_d, 0.0),
            Vec3::new(x1 - v.kick_d, plinth_front - v.kick_d, v.kick_h),
            &finish.plinth,
            SOLID,
        )?;
        lay.add(
            Vec3::new(x0, back, z_batten),
            Vec3::new(x1, plinth_front, z_slat),
            &finish.timber,
            SOLID,
        )?;
    }
    let slats = odd_count(depth, b.slat_w, b.slat_gap);
    let width = (depth - f64::from(slats - 1) * b.slat_gap) / f64::from(slats);
    let seats = (length / v.seat_pitch).floor().max(1.0);
    let seat_len = length / seats;
    for k in 0..slats {
        let y0 = back + f64::from(k) * (width + b.slat_gap);
        let y1 = y0 + width;
        if k == (slats - 1) / 2 {
            for s in 0..seats as u32 {
                let x0 = left + f64::from(s) * seat_len;
                lay.add(
                    Vec3::new(x0, y0, z_slat),
                    Vec3::new(x0 + seat_len, y1, z_seat),
                    &finish.timber,
                    SEAT,
                )?;
            }
        } else {
            lay.add(
                Vec3::new(left, y0, z_slat),
                Vec3::new(right, y1, z_seat),
                &finish.timber,
                SOLID,
            )?;
        }
    }
    Ok(lay.finish())
}

/// The odd number of slats about `slat` wide, `gap` apart, that fill `depth` (`hallBench`'s rule: as many as fit, one
/// fewer if even), at least one.
fn odd_count(depth: f64, slat: f64, gap: f64) -> u32 {
    let n = ((depth + gap) / (slat + gap)).floor().max(1.0) as u32;
    if n.is_multiple_of(2) { n - 1 } else { n }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_slat_count_is_odd_and_at_least_one() {
        assert_eq!(odd_count(1.0, 0.3, 0.1), 1);
        assert_eq!(odd_count(1.5, 0.3, 0.1), 3);
        assert_eq!(odd_count(0.1, 0.3, 0.1), 1);
        assert_eq!(odd_count(2.3, 0.3, 0.1), 5);
    }

    #[test]
    fn a_frame_turns_local_x_by_its_yaw() {
        let f = Frame {
            origin: Vec3::new(10.0, 20.0, 5.0),
            yaw: 90.0,
        };
        let p = f.at(Vec3::new(1.0, 2.0, 3.0));
        assert!((p - Vec3::new(8.0, 21.0, 8.0)).length() < 1e-9, "{p:?}");
        assert!(f.x().cross(f.y()).dot(Vec3::Z) > 0.0);
    }

    /// Positions and directions agree to this.
    const EPS: f64 = 1e-9;
    /// A turned frame's yaw, degrees, off every quarter.
    const YAW: f64 = 30.0;
    /// A tilted box's tilt about its local x, radians.
    const TILT: f64 = 0.3;
    /// Below a floor by this.
    const UNDER: f64 = 1e-3;

    /// The house values from the checkout's Kit.
    fn values() -> PieceValues {
        let repo = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
        PieceValues::read(&Kit::load(&repo).unwrap()).unwrap().0
    }

    fn source() -> PieceTag {
        PieceTag {
            builder: crate::names::Builder::Gust,
            helper: crate::names::Helper::Inline,
            site: 1,
            call: 10,
        }
    }

    /// Plan to Roblox world (`Kit.world` without its datum): (x, y, z) to (x, z, -y).
    fn world(p: Vec3) -> Vec3 {
        Vec3::new(p.x, p.z, -p.y)
    }

    /// The Roblox rotation a row's angles give (rows.md: yaw about Y, then pitch about Z, then roll about X).
    fn roblox(angles: [f64; 3]) -> geom::Mat3 {
        let [yaw, pitch, roll] = angles.map(f64::to_radians);
        geom::Mat3::rotation_y(yaw) * geom::Mat3::rotation_z(pitch) * geom::Mat3::rotation_x(roll)
    }

    /// Local `p` turned by `deg` about plan z, by hand.
    fn turned(p: Vec3, deg: f64) -> Vec3 {
        let (s, c) = deg.to_radians().sin_cos();
        Vec3::new(c * p.x - s * p.y, s * p.x + c * p.y, p.z)
    }

    /// Catches `Layer::solid` turning a part's centre or axes wrongly, or not the way Studio reads the row: a Cyl
    /// along local y and a box tilted about its local x, in a frame turned off the quarters, each against the Roblox
    /// CFrame built by hand (its X the part's `u`, its Y `w` and its Z `-v`, in world space); and the row's axes
    /// orthonormal and right-handed.
    #[test]
    fn a_solid_turns_with_its_frame_as_studio_reads_it() {
        let v = values();
        let frame = Frame {
            origin: Vec3::new(10.0, 20.0, 5.0),
            yaw: YAW,
        };
        let finish = FinishKey::parse("P:Oak").unwrap();
        let (s, c) = TILT.sin_cos();
        let cyl = [Vec3::Y, -Vec3::X, Vec3::Z];
        let tilted = [Vec3::X, Vec3::new(0.0, c, s), Vec3::new(0.0, -s, c)];
        let centre = Vec3::new(1.0, 2.0, 3.0);
        let mut lay = Layer::new(&frame, source(), &v);
        lay.solid(Shape::Cyl, centre, cyl, [2.0, 0.5, 0.5], &finish, SOLID)
            .unwrap();
        lay.solid(Shape::Box, centre, tilted, [1.0, 0.25, 1.0], &finish, SOLID)
            .unwrap();
        let out = lay.finish();
        for (row, axes) in out.rows.iter().zip([cyl, tilted]) {
            let p = &row.part;
            assert!((p.centre - (frame.origin + turned(centre, YAW))).length() < EPS);
            let r = roblox(p.angles);
            let [u, v, w] = axes.map(|a| world(turned(a, YAW)));
            for (k, want) in [u, w, -v].into_iter().enumerate() {
                assert!((r.column(k) - want).length() < EPS, "{:?} column {k}", p.shape);
            }
            let [x, y, z] = [r.column(0), r.column(1), r.column(2)];
            for a in [x, y, z] {
                assert!((a.length() - 1.0).abs() < EPS);
            }
            assert!(x.dot(y).abs() < EPS && y.dot(z).abs() < EPS && z.dot(x).abs() < EPS);
            assert!((x.cross(y) - z).length() < EPS, "right-handed");
        }
    }

    /// Catches `solid` sourcing its rows apart from `add`'s: rows laid by either count up from the source's call.
    #[test]
    fn solid_and_add_rows_count_up_from_the_source() {
        let v = values();
        let frame = Frame {
            origin: Vec3::ZERO,
            yaw: YAW,
        };
        let finish = FinishKey::parse("P:Oak").unwrap();
        let mut lay = Layer::new(&frame, source(), &v);
        let one = Vec3::new(1.0, 1.0, 1.0);
        assert_eq!(lay.add(Vec3::ZERO, one, &finish, SOLID).unwrap(), 0);
        let axes = [Vec3::X, Vec3::Y, Vec3::Z];
        assert_eq!(lay.solid(Shape::Ball, one, axes, [1.0; 3], &finish, SOLID).unwrap(), 1);
        assert_eq!(lay.add(one, one * 2.0, &finish, SOLID).unwrap(), 2);
        for (k, r) in lay.finish().rows.iter().enumerate() {
            assert_eq!(r.part.tag.call, source().call + u32::try_from(k).unwrap());
        }
    }

    /// Catches a piece's rows taking the study's floor, or none: a part as thin as `Kit.Detail.COPLANAR_SET` lays, a
    /// thinner one doesn't.
    #[test]
    fn a_pieces_floor_is_the_coplanar_set() {
        let v = values();
        let frame = Frame {
            origin: Vec3::ZERO,
            yaw: 0.0,
        };
        let finish = FinishKey::parse("P:Oak").unwrap();
        let mut lay = Layer::new(&frame, source(), &v);
        let top = |t: f64| Vec3::new(1.0, 1.0, t);
        assert!(lay.add(Vec3::ZERO, top(v.coplanar_set), &finish, SOLID).is_ok());
        assert!(
            lay.add(Vec3::ZERO, top(v.coplanar_set - UNDER), &finish, SOLID)
                .is_err()
        );
    }
}
