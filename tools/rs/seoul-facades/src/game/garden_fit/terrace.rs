//! SKY GATE's six sky terraces (brief 64 item 31.3), beside the study's pieces (`study::gate::terrace` and
//! `study::gate::furniture`), which all keep their place and size. Each terrace is its deck with the study boxes that
//! stand over it, read in the deck's own frame (along the face, up, and out from it):
//!
//! - **Benches** ("Keep as drawn"): each drawn oak board gains two legs filling the gap between the deck and the
//!   board, a back rest along its edge nearest the face within the board's footprint, and Seats along it facing out,
//!   at the park benches' pitch.
//! - **Stools and tables:** a Seat on each stool, facing its table; under each table a pedestal on the deck, and a
//!   band round its top's edge.
//! - **Planters and the middle bed:** soil on top inside a kerb, with shrubs on it (on the middle bed, on its hedge).
//! - **The deck:** joint strips both ways every [`DECK_JOINT`] and a border band along its edges
//!   (`game::strips`).
//! - **The balustrade:** posts along each glass guard from its foot to its rail.
//!
//! The terraces' trees gain their limbs and lobes in [`super::plants`]. No lights, lanterns, bar furniture, signage or
//! table-top objects: those are another builder's.

use geom::Vec3;

use super::fittings::bench_seat;
use super::stone::{JOINT_SINK, JOINT_W};
use super::{FLAGS, FOOT_SINK, Fit, SEAT, SOLID, joint, no_host, seat_finish};
use crate::Result;
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::strips::{Axis, Face, Host, Lines, StripSpec, cut, strips};
use crate::lower::boxes::{StudyBox, study_boxes};
use crate::names::{Builder, Mat};
use crate::study::PieceTag;

/// The terraces' drawing calls the detail reads, from the study's sites ([`crate::study::gate::sites`]): the tag sites
/// of their pieces.
pub mod gate_site {
    use crate::study::gate::sites::{furniture, terrace};

    /// The deck.
    pub const DECK: u32 = terrace::DECK;
    /// The front balustrade's glass and rail.
    pub const FRONT_GUARD: u32 = terrace::FRONT_GUARD;
    /// The side balustrades' glass and rail.
    pub const SIDE_GUARD: u32 = terrace::SIDE_GUARD;
    /// The side planters.
    pub const PLANTER: u32 = terrace::PLANTER;
    /// The middle bed and its hedge.
    pub const BED: u32 = terrace::BED;
    /// The tables' legs and tops.
    pub const TABLE: u32 = furniture::TABLE;
    /// The stools beside and at the ends of a table.
    pub const STOOLS: [u32; 2] = [furniture::SIDE_STOOLS, furniture::END_STOOLS];
    /// The benches.
    pub const BENCH: u32 = terrace::BENCH;
    /// Every call above, each of which draws on SKY GATE ([`crate::game::detail_pass`] checks that each draws).
    pub const ALL: [u32; 9] = [
        DECK,
        FRONT_GUARD,
        SIDE_GUARD,
        PLANTER,
        BED,
        TABLE,
        STOOLS[0],
        STOOLS[1],
        BENCH,
    ];
}

/// A bench leg's length along the board, its inset from the board's end and from its long edges.
pub const LEG: f64 = 0.8;
pub const LEG_IN: f64 = 1.5;
pub const LEG_EDGE: f64 = 0.6;
/// A bench's back rest: its height over the board and its thickness.
pub const BACK: [f64; 2] = [1.5, 0.4];
/// A table's pedestal: its side and thickness.
pub const PEDESTAL: [f64; 2] = [3.0, 0.3];
/// A table's edge band: its reach past the top's edge and its height (thinner than the top, centred in it).
pub const BAND: [f64; 2] = [0.1, 0.3];
/// A planter's kerb: its width and height, and the soil's thickness inside it.
pub const KERB: [f64; 2] = [0.6, 0.4];
pub const SOIL_T: f64 = 0.2;
/// A planter's shrubs: their diameter, and each one's place across the planter's top as shares of its length and
/// depth from its middle (clear of the tree at the middle).
pub const SHRUB: f64 = 2.6;
pub const SHRUB_AT: [[f64; 2]; 5] = [[-0.32, -0.25], [0.32, -0.25], [-0.32, 0.25], [0.32, 0.25], [0.0, -0.32]];
/// The middle bed's shrubs on its hedge: their diameter, their places along the hedge as shares of its length, and
/// how much of each stands over the hedge's top.
pub const HEDGE_SHRUB: f64 = 2.0;
pub const HEDGE_AT: [f64; 3] = [-0.3, 0.0, 0.3];
pub const HEDGE_OVER: f64 = 0.3;
/// Every third shrub flowers, from the first (the park's azaleas, html line 1235).
pub const SHRUB_FLOWERS: usize = 3;
/// The deck's joints' spacing both ways, and its border band's width.
pub const DECK_JOINT: f64 = 10.0;
pub const BORDER_W: f64 = 1.0;
/// The balustrade's posts: along the front guard and along each side guard.
pub const FRONT_POSTS: u32 = 8;
pub const SIDE_POSTS: u32 = 2;
/// A balustrade post's side: wider than the glass, narrower than the rail.
pub const POST: f64 = 0.8;
/// How far over the deck (studs) a terrace's pieces stand at most, and how far past its edges: what groups a study
/// box with its deck.
const OVER: f64 = 30.0;
const PAST: f64 = 6.0;

/// A study box in its own frame.
#[derive(Clone, Copy, Debug)]
struct Piece {
    mat: Mat,
    tag: PieceTag,
    centre: Vec3,
    /// Unit axes: along the face, up, and across (the study's box columns).
    e: [Vec3; 3],
    size: [f64; 3],
}

impl Piece {
    fn of(b: &StudyBox) -> Option<Self> {
        let col = |k: usize| Vec3::new(b.m[4 * k], b.m[4 * k + 1], b.m[4 * k + 2]);
        let cols = [col(0), col(1), col(2)];
        let size = cols.map(Vec3::length);
        let e = [
            cols[0].normalise().ok()?,
            cols[1].normalise().ok()?,
            cols[2].normalise().ok()?,
        ];
        Some(Self {
            mat: b.mat,
            tag: b.tag,
            centre: Vec3::new(b.m[12], b.m[13], b.m[14]),
            e,
            size,
        })
    }

    fn top(&self) -> f64 {
        self.centre.y + self.size[1] / 2.0
    }

    fn foot(&self) -> f64 {
        self.centre.y - self.size[1] / 2.0
    }

    /// A box in this piece's frame at `centre`: `size` is along the face, up, and across.
    fn part(&self, centre: Vec3, size: [f64; 3]) -> Local {
        Local {
            shape: seoul_core::rows::Shape::Box,
            centre,
            axes: [self.e[0], Vec3::Y.cross(self.e[0]), Vec3::Y],
            size: [size[0], size[2], size[1]],
        }
    }

    /// The point `along` and `across` from this piece's centre, at height `y`.
    fn at(&self, along: f64, across: f64, y: f64) -> Vec3 {
        let p = self.centre + self.e[0] * along + self.e[2] * across;
        Vec3::new(p.x, y, p.z)
    }
}

/// One terrace: its deck and the study boxes over it.
struct Terrace {
    deck: Piece,
    pieces: Vec<Piece>,
}

impl Terrace {
    fn at(&self, site: u32, mat: Mat) -> impl Iterator<Item = &Piece> {
        self.pieces.iter().filter(move |p| p.tag.site == site && p.mat == mat)
    }

    /// The sign of a piece's across axis that points out from the face: toward the deck's middle from the benches,
    /// which stand at the back.
    fn out(&self, p: &Piece) -> f64 {
        let back = self
            .at(gate_site::BENCH, Mat::Oak)
            .next()
            .map_or(self.deck.centre, |b| b.centre);
        if (self.deck.centre - back).dot(p.e[2]) >= 0.0 {
            1.0
        } else {
            -1.0
        }
    }
}

/// The terraces of the inputs' tower, in the study's draw order.
fn terraces_of(fit: &Fit<'_>) -> Vec<Terrace> {
    let gate: Vec<Piece> = study_boxes(fit.inputs.t)
        .iter()
        .filter(|b| b.tag.builder == Builder::Gate)
        .filter_map(Piece::of)
        .collect();
    gate.iter()
        .filter(|d| d.tag.site == gate_site::DECK)
        .map(|deck| {
            let over = |p: &&Piece| {
                let d = p.centre - deck.centre;
                d.dot(deck.e[0]).abs() <= deck.size[0] / 2.0 + PAST
                    && d.dot(deck.e[2]).abs() <= deck.size[2] / 2.0 + PAST
                    && d.y >= -EPS_BELOW
                    && d.y <= OVER
            };
            Terrace {
                deck: *deck,
                pieces: gate.iter().filter(over).copied().collect(),
            }
        })
        .collect()
}

/// A piece counts as over a deck from this far under the deck's middle: its own thickness.
const EPS_BELOW: f64 = 1.0;

/// The terraces' detail.
pub fn terraces(fit: &mut Fit<'_>) -> Result<()> {
    let seat = bench_seat(fit)?;
    for t in terraces_of(fit) {
        // A terrace's Seats take the park benches' pitch and thickness: their rows must be there.
        let seat = seat.ok_or_else(|| no_host(t.deck.tag))?;
        benches(fit, &t, seat)?;
        tables(fit, &t, seat)?;
        planters(fit, &t)?;
        deck(fit, &t)?;
        posts(fit, &t)?;
        fit.mark("terrace");
    }
    Ok(())
}

/// The benches' legs, back rests and Seats.
fn benches(fit: &mut Fit<'_>, t: &Terrace, [pitch, seat_t]: [f64; 2]) -> Result<()> {
    let (oak, steel, invisible) = (fit.finish(Mat::Oak), fit.finish(Mat::Dark), seat_finish()?);
    let deck_top = t.deck.top();
    for b in t.at(gate_site::BENCH, Mat::Oak) {
        let [len, _, depth] = b.size;
        let gap = b.foot() - deck_top;
        if gap > 0.0 {
            for side in [-1.0, 1.0] {
                let centre = b.at(side * (len / 2.0 - LEG_IN), 0.0, deck_top + gap / 2.0);
                fit.add(
                    b.tag,
                    b.part(centre, [LEG, gap, depth - 2.0 * LEG_EDGE]),
                    steel.clone(),
                    SOLID,
                    DetailLayer::Fitting,
                )?;
            }
        }
        let out = t.out(b);
        let [back_h, back_t] = BACK;
        let back = b.at(0.0, -out * (depth - back_t) / 2.0, b.top() + back_h / 2.0);
        fit.add(
            b.tag,
            b.part(back, [len, back_h, back_t]),
            oak.clone(),
            SOLID,
            DetailLayer::Fitting,
        )?;
        let n = (len / pitch).floor().max(1.0);
        let step = len / n;
        for k in 0..n as usize {
            let along = -len / 2.0 + (k as f64 + 0.5) * step;
            let centre = b.at(along, out * back_t / 2.0, b.top() - seat_t / 2.0);
            let facing = b.e[2] * out;
            let part = Local::facing(centre, facing, [step, depth - back_t, seat_t]);
            fit.add(b.tag, part, invisible.clone(), SEAT, DetailLayer::Seat)?;
        }
    }
    Ok(())
}

/// The stools' Seats, and the tables' pedestals and edge bands.
fn tables(fit: &mut Fit<'_>, t: &Terrace, [_, seat_t]: [f64; 2]) -> Result<()> {
    let (steel, invisible) = (fit.finish(Mat::Dark), seat_finish()?);
    let tops: Vec<&Piece> = t.at(gate_site::TABLE, Mat::Oak).collect();
    for leg in t.at(gate_site::TABLE, Mat::Dark) {
        let [side, thick] = PEDESTAL;
        let centre = leg.at(0.0, 0.0, leg.foot() + (thick - FOOT_SINK) / 2.0);
        fit.add(
            leg.tag,
            leg.part(centre, [side, thick + FOOT_SINK, side]),
            steel.clone(),
            FLAGS,
            DetailLayer::Fitting,
        )?;
    }
    for top in &tops {
        let [reach, tall] = BAND;
        let size = [top.size[0] + 2.0 * reach, tall, top.size[2] + 2.0 * reach];
        fit.add(
            top.tag,
            top.part(top.centre, size),
            steel.clone(),
            FLAGS,
            DetailLayer::Fitting,
        )?;
    }
    for site in gate_site::STOOLS {
        for stool in t.at(site, Mat::Oak) {
            // The sitter faces the nearest table.
            let Some(table) = tops.iter().min_by(|a, b| {
                (a.centre - stool.centre)
                    .length()
                    .total_cmp(&(b.centre - stool.centre).length())
            }) else {
                return Err(no_host(stool.tag).into());
            };
            let to = table.centre - stool.centre;
            let Ok(facing) = Vec3::new(to.x, 0.0, to.z).normalise() else {
                continue;
            };
            let centre = stool.at(0.0, 0.0, stool.top() - seat_t / 2.0);
            let part = Local::facing(centre, facing, [stool.size[0], stool.size[2], seat_t]);
            fit.add(stool.tag, part, invisible.clone(), SEAT, DetailLayer::Seat)?;
        }
    }
    Ok(())
}

/// The soil and the kerb on the top of the planter `p`; the soil's top.
fn soil_and_kerb(fit: &mut Fit<'_>, p: &Piece) -> Result<f64> {
    let (stone, soil) = (fit.finish(p.mat), fit.finish(Mat::Trunk));
    let [len, _, depth] = p.size;
    let [kw, kh] = KERB;
    let top = p.top();
    let inside = p.part(
        p.at(0.0, 0.0, top + SOIL_T / 2.0),
        [len - 2.0 * kw, SOIL_T, depth - 2.0 * kw],
    );
    fit.add(p.tag, inside, soil, FLAGS, DetailLayer::Planting)?;
    for side in [-1.0, 1.0] {
        let long = p.part(p.at(0.0, side * (depth - kw) / 2.0, top + kh / 2.0), [len, kh, kw]);
        fit.add(p.tag, long, stone.clone(), FLAGS, DetailLayer::Kerb)?;
        let end = p.part(
            p.at(side * (len - kw) / 2.0, 0.0, top + kh / 2.0),
            [kw, kh, depth - 2.0 * kw],
        );
        fit.add(p.tag, end, stone.clone(), FLAGS, DetailLayer::Kerb)?;
    }
    Ok(top + SOIL_T)
}

/// The planters' and the middle bed's soil, kerbs and shrubs.
fn planters(fit: &mut Fit<'_>, t: &Terrace) -> Result<()> {
    let mut shrub = 0;
    let mut leaf = |fit: &Fit<'_>| {
        shrub += 1;
        fit.finish(if (shrub - 1) % SHRUB_FLOWERS == 0 {
            Mat::Azalea
        } else {
            Mat::Green
        })
    };
    for p in t.at(gate_site::PLANTER, Mat::Stone) {
        let soil = soil_and_kerb(fit, p)?;
        for [along, across] in SHRUB_AT {
            let centre = p.at(along * p.size[0], across * p.size[2], soil + SHRUB * 0.3);
            let finish = leaf(fit);
            fit.add(p.tag, Local::ball(centre, SHRUB), finish, FLAGS, DetailLayer::Shrub)?;
        }
    }
    for bed in t.at(gate_site::BED, Mat::Stone) {
        soil_and_kerb(fit, bed)?;
    }
    for hedge in t.at(gate_site::BED, Mat::Green) {
        for along in HEDGE_AT {
            let y = hedge.top() + HEDGE_SHRUB * (HEDGE_OVER - 0.5);
            let centre = hedge.at(along * hedge.size[0], 0.0, y);
            let finish = leaf(fit);
            fit.add(
                hedge.tag,
                Local::ball(centre, HEDGE_SHRUB),
                finish,
                FLAGS,
                DetailLayer::Shrub,
            )?;
        }
    }
    Ok(())
}

/// The deck's joints and border band.
fn deck(fit: &mut Fit<'_>, t: &Terrace) -> Result<()> {
    let row = fit.row(&t.deck.tag)?;
    let host = Host::of_row(row)?;
    let face = Face {
        normal: Axis::W,
        positive: true,
    };
    let finish = joint()?;
    let set = fit.inputs.coplanar.set;
    for (run, across) in [(Axis::U, Axis::V), (Axis::V, Axis::U)] {
        let wide = host.size[across.index()];
        let edge = set + BORDER_W / 2.0;
        let specs = [
            (Lines::At(vec![edge, wide - edge]), BORDER_W),
            (Lines::Pitch(DECK_JOINT), JOINT_W),
        ];
        for (lines, width) in specs {
            let spec = StripSpec {
                face,
                run,
                lines,
                width,
                sink: JOINT_SINK,
            };
            for strip in strips(&host, &spec, fit.inputs.coplanar)? {
                for piece in cut(
                    &strip,
                    spec.run,
                    spec.width,
                    &fit.keeps(t.deck.tag, &strip)?,
                    fit.inputs.coplanar.tol,
                ) {
                    fit.solid(t.deck.tag, piece, finish.clone(), FLAGS, DetailLayer::JointStrip)?;
                }
            }
        }
    }
    Ok(())
}

/// The balustrade's posts.
fn posts(fit: &mut Fit<'_>, t: &Terrace) -> Result<()> {
    let steel = fit.finish(Mat::Dark);
    for (site, count) in [
        (gate_site::FRONT_GUARD, FRONT_POSTS),
        (gate_site::SIDE_GUARD, SIDE_POSTS),
    ] {
        for glass in t.at(site, Mat::Bglass) {
            let Some(rail) = t.at(site, Mat::SigRail).min_by(|a, b| {
                (a.centre - glass.centre)
                    .length()
                    .total_cmp(&(b.centre - glass.centre).length())
            }) else {
                return Err(no_host(glass.tag).into());
            };
            let (foot, head) = (glass.foot(), rail.foot());
            // The glass runs along its longer ground axis.
            let along_face = glass.size[0] >= glass.size[2];
            let len = if along_face { glass.size[0] } else { glass.size[2] };
            for n in 0..count {
                let d = -len / 2.0 + (f64::from(n) + 0.5) * len / f64::from(count);
                let centre = if along_face {
                    glass.at(d, 0.0, (foot + head) / 2.0)
                } else {
                    glass.at(0.0, d, (foot + head) / 2.0)
                };
                fit.add(
                    glass.tag,
                    glass.part(centre, [POST, head - foot, POST]),
                    steel.clone(),
                    FLAGS,
                    DetailLayer::Fitting,
                )?;
            }
        }
    }
    Ok(())
}
