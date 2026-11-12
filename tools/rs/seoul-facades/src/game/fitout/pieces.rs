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
//! mock build of `studio/build/Build`. Only [`bench`] is built so far.
//!
//! | Piece | Packages | House constructor | Parts |
//! |---|---|---|---|
//! | bench (lobby bench; back rail, long and dining forms) | GL NL NS SL SS | `Circulation.luau` `hallBench` | 9 |
//! | sofa | GL NL NS SL SS | `Hall.luau` `waitingLounge`, `Fitout.luau` `sofa` | 35 |
//! | armchair | GL NL NS SL SS | `Hall.luau` `waitingLounge`, `Fitout.luau` `loungeChair` | 22 |
//! | wing chair | GL NL NS | `Fitout.luau` `loungeChair` | 31 |
//! | club lounge chair | GL NL | `Fitout.luau` `loungeChair` | 26 |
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
//! | desk (with props) | GL NL NS | `Hall.luau` `desk`, `deskProps` | 25 |
//! | console with jar | GL NL NS SL SS | `Circulation.luau` `hallConsole`, `moonJar` | 20 |
//! | sideboard | NL NS | `Fitout.luau` `sideboard` | 27 |
//! | service station with ware | NS SS | `Fitout.luau` `sideboard`, `Dining.luau` ware | 72 |
//! | table props (tea set, tray, glasses, books) | NL NS SS | `Props.luau` `tableSetting`, `deskProps` | 12 to 60 |
//! | rug (deck mat) | GL NL NS SL SS | `Fitout.luau` `rug` | 24 |
//! | slat screen | GL NL NS SL SS | `Fitout.luau` `slatScreen` | 17 |
//! | kumiko screen | NL NS | `Fitout.luau` `screen` | 75 |
//! | byeongpung (folding screen) | NL NS SS | `Fitout.luau` `byeongpung` | 30 |
//! | bookcase (wall shelves with books) | GL NS SL | `Fitout.luau` `wallShelves`, UMBRA's bookcases | 68 to 248 |
//! | display wall (freestanding wall) | GL NL SL | `Architecture.luau` `panelled` | 5, framed 34 |
//! | vitrine | GL NL NS SL SS | `Circulation.luau` `hallVitrine` | 18 |
//! | hanging scroll | GL NL NS | the ink scroll (`Ink.luau`) | 60 |
//! | plinth (vase plinth, stacked forms) | GL NL SL | `Hall.luau` `vasePlinths` | 9 |
//! | planter (with or without a tree; a trough is a long one) | GL NL NS SL SS | `Fitout.luau` `planter` | 25 |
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

use crate::Result;
use crate::game::{GameLight, GameOut, GameRow, RowFlags};
use crate::lower::row::PartRow;
use crate::lower::solid::cuboid;
use crate::names::ElementId;
use crate::study::PieceTag;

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
    /// The bench's values.
    pub bench: BenchValues,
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
        let values = Self {
            seat_z: kit.number(&SEAT_Z)?,
            seat_pitch: kit.number(&SEAT_PITCH)?,
            seat_t: kit.number(&SEAT_T)?,
            kick_d: kit.number(&KICK_D)?,
            kick_h: kit.number(&KICK_H)?,
            bench: BenchValues {
                set: kit.number(&BENCH_SET)?,
                plinth_w: kit.number(&BENCH_PLINTH_W)?,
                batten_h: kit.number(&BENCH_BATTEN_H)?,
                slat_w: kit.number(&SLAT_W)?,
                slat_gap: kit.number(&BENCH_SLAT_GAP)?,
            },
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
        self.origin + self.x() * p.x + self.y() * p.y + Vec3::Z * p.z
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

/// Lays a piece's boxes in its frame: each box from its local low corner to its high one, square to the frame, its
/// sizes along local x, local y and up, so a Seat's look is local y; row `k` takes the source's call plus `k`. The
/// shared pieces and a package's own pieces lay their boxes with it.
pub(super) struct Layer<'a> {
    frame: &'a Frame,
    source: PieceTag,
    out: PieceOut,
}

impl<'a> Layer<'a> {
    /// An empty piece in `frame`, its rows sourced from `source`.
    pub(super) fn new(frame: &'a Frame, source: PieceTag) -> Self {
        Self {
            frame,
            source,
            out: PieceOut::default(),
        }
    }

    /// Adds the local box from `lo` to `hi` with `finish` and `flags`; returns its row's index.
    pub(super) fn add(&mut self, lo: Vec3, hi: Vec3, finish: &FinishKey, flags: RowFlags) -> Result<usize> {
        let k = self.out.rows.len();
        let tag = PieceTag {
            call: self.source.call.saturating_add(u32::try_from(k).unwrap_or(u32::MAX)),
            ..self.source
        };
        let size = hi - lo;
        let centre = self.frame.at((lo + hi) * HALF);
        let solid = cuboid(centre, self.frame.x(), self.frame.y(), [size.x, size.y, size.z]);
        let part = PartRow::of(&solid, finish, tag)?;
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
    let mut lay = Layer::new(frame, source);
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
}
