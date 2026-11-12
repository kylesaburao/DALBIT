//! The node `seoul.below.service_lift.<Tower>` ([`run`]): reads the committed Below pages, the towers' hall inputs
//! and the house values, and places each tower's service lift by the rule's rungs ([`crate::rule::place`]). R0 keeps a
//! lift as committed. R1 slides it along its axis: its lift rows move, its B1 lobby shortens from its shaft end through
//! the port of the kit's room shell, and every table that names it moves with them. R2 re-places it: with its rebuilt
//! lobby and passage rows given ([`Rebuilt`], the shell and passage ports' output) the lift rows move by (dx, dy) and
//! the rebuilt rows replace the committed ones; with none given the run reports the place and leaves the lift as it
//! is. The run gives the pages' texts and the heads fact; a run on pages it wrote keeps every lift (R0) and gives the
//! same bytes.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use geom::Milli;
use geom::pymath::radians;
use kit::Kit;
use seoul_core::ElementId;
use seoul_core::rows::{ElementWriter, Ref};

use crate::block::{Block, page_id, seeds, select, select_model, splice};
use crate::doors::HallInputs;
use crate::error::{Result, page, rule};
use crate::fact::{self, Fact};
use crate::fit::Fits;
use crate::house::House;
use crate::keep::Walls;
use crate::names::{Lift, NODE};
use crate::pages::Pages;
use crate::place::{Place, Rung};
use crate::rule::{self, EVEN, Hall};
use crate::shell::frame::Sink;
use crate::shell::room::{Room, ShellModels, Side, room_shell};
use crate::tables::{self, Moves, head_points, lobby_room};

/// The pages' folder under the repo.
pub const PAGES_DIR: &str = "studio/context";

/// The node's id for the tower `tower` (`seoul.below.service_lift.<tower>`).
pub fn node_id(tower: &str) -> Result<ElementId> {
    Ok(ElementId::of(NODE.0, NODE.1, tower)?)
}

/// A re-placed lift's rebuilt rows, each in the port's element form (references to the page's models foreign).
#[derive(Clone, Debug, PartialEq)]
pub struct Rebuilt {
    /// The B1 lobby's shell, from the lobby's Room record at the fitted place.
    pub lobby: seoul_core::ElementRows,
    /// The passage's fit-out.
    pub passage: seoul_core::ElementRows,
}

/// What a run gives.
#[derive(Clone, Debug)]
pub struct Outcome {
    /// Each page's file and its text.
    pub texts: Vec<(PathBuf, String)>,
    /// The heads fact.
    pub fact: Fact,
    /// Each service lift's figures, by its letter.
    pub report: Vec<Report>,
}

/// One lift's figures.
#[derive(Clone, Debug, PartialEq)]
pub struct Report {
    /// Its place.
    pub place: Place,
    /// Each door band a head crosses at the place: (door, head (0 the shaft, 1 the landing), set-back).
    pub clearances: Vec<(usize, usize, f64)>,
    /// The heads' least gap to the stair's cut.
    pub stair_gap: f64,
    /// The B1 lobby's depth at the place.
    pub lobby_d: f64,
    /// Whether the run rebuilt the lift's rows and tables (an R2 lift with no rebuilt rows is reported only).
    pub applied: bool,
    /// The lift block's rows, before and after.
    pub block_rows: (usize, usize),
}

/// The lobby record shortened by dx from its shaft end, and the tables' moves; the shaft end is its one omitted
/// side, a v side, with v along plan x and the end at its low x.
pub fn shortened(room: &Room, dx: Milli) -> Result<(Room, Moves, Side)> {
    let [end] = room.omit.as_slice() else {
        return Err(rule("the lobby doesn't omit exactly one side (its landing wall's)"));
    };
    let v_x = radians(room.yaw + 90.0).cos().round();
    let e = match end {
        Side::VMinus => -1.0,
        Side::VPlus => 1.0,
        _ => return Err(rule("the lobby's landing side isn't a v side")),
    };
    if v_x.abs() != 1.0 || e * v_x != -1.0 {
        return Err(rule("the lobby's landing side isn't its low-x end along plan x"));
    }
    let half = Milli(dx.0 / EVEN);
    let door_s = Milli(-(v_x as i64) * half.0);
    let mut out = room.clone();
    out.cx = Milli(lat(room.cx)?.0 + half.0).to_f64();
    out.d = Milli(lat(room.d)?.0 - dx.0).to_f64();
    for d in out.doors.iter_mut().filter(|d| !d.side.is_v()) {
        d.s = Milli(lat(d.s)?.0 + door_s.0).to_f64();
    }
    Ok((
        out,
        Moves {
            dx,
            centre: half,
            depth: Milli(-dx.0),
            door_s,
        },
        *end,
    ))
}

/// A value on the lattice.
fn lat(v: f64) -> Result<Milli> {
    Milli::from_f64(v).map_err(|e| rule(format!("{v} off the lattice: {e}")))
}

/// The run (module doc) on the repo at `repo` with the towers' hall inputs `halls` (by tower key) and the rebuilt rows
/// of re-placed lifts (by tower key).
pub fn run(repo: &Path, halls: &BTreeMap<String, HallInputs>, rebuilt: &BTreeMap<String, Rebuilt>) -> Result<Outcome> {
    let house = House::read(&Kit::load(repo)?)?;
    let walls = Walls::read(repo, &house)?;
    let mut pages = Pages::read(&repo.join(PAGES_DIR))?;
    let section = pages.section_mut()?.clone();
    let lifts = fact::service_lifts(&pages.modules.first().ok_or_else(|| page("no section module"))?.page)?;
    let mut report = Vec::new();
    for (l, tower) in lifts {
        let inputs = halls
            .get(&tower)
            .ok_or_else(|| page(format!("the towers fact has no {tower}")))?;
        let (place, fits) = rule::place(&section, &l, &tower, inputs, &house, &walls)?;
        let mut s = section.clone();
        let room = lobby_room(&mut s, &l)?;
        let hall = Hall::new(inputs, head_points(&mut s, &l.stair())?, &house)?;
        let heads = [place.shaft, place.landing];
        let mut r = Report {
            clearances: hall.clearances(&heads),
            stair_gap: hall.stair_gap(&heads),
            lobby_d: room.d,
            applied: false,
            block_rows: (0, 0),
            place,
        };
        match r.place.rung {
            Rung::Keep => {}
            Rung::Slide => {
                let (room2, moves, end) = shortened(&room, r.place.dx)?;
                r.lobby_d = room2.d;
                r.block_rows = slide_rows(&mut pages, &l, &tower, &house, &room2, end, moves)?;
                r.applied = true;
            }
            Rung::Replace => {
                if let Some(fit) = r.place.fit {
                    r.lobby_d = fit.lobby.d.to_f64();
                }
                if let (Some(rows), Some(fits)) = (rebuilt.get(&tower), fits.as_ref()) {
                    r.block_rows = replace_rows(&mut pages, &l, &r.place, fits, rows, &walls)?;
                    r.applied = true;
                }
            }
        }
        report.push(r);
    }
    let section_page = &pages.modules.first().ok_or_else(|| page("no section module"))?.page;
    let fact = fact::build(section_page)?;
    Ok(Outcome {
        texts: pages.texts()?,
        fact,
        report,
    })
}

/// R1's rows and tables: the lobby rebuilt from its shortened record `room` (its shaft end `end`), the lift's rows
/// moved by the slide, the tables moved; the block's rows before and after.
fn slide_rows(
    pages: &mut Pages,
    l: &Lift,
    tower: &str,
    house: &House,
    room: &Room,
    end: Side,
    moves: Moves,
) -> Result<(usize, usize)> {
    let mut rows = pages.decode()?.rows;
    let block = select(&rows, l)?;
    let port = rebuild(&rows, &block, house, room, end, (l, tower))?;
    let before = block.lobby.len() + block.lift.len();
    splice(&mut rows, &block, &port, (moves.dx, Milli(0)))?;
    pages.put_rows(&rows, block.first + 1)?;
    let section_page = &mut pages.modules.first_mut().ok_or_else(|| page("no section module"))?.page;
    tables::apply(section_page, l, moves)?;
    Ok((before, port.parts.len() + block.lift.len()))
}

/// R2's rows and tables: the lift's rows moved by (dx, dy), its lobby's and passage's rows replaced by the rebuilt
/// ones, the tables moved; the lift block's rows before and after.
fn replace_rows(
    pages: &mut Pages,
    l: &Lift,
    place: &Place,
    fits: &Fits,
    rebuilt: &Rebuilt,
    walls: &Walls,
) -> Result<(usize, usize)> {
    let mut rows = pages.decode()?.rows;
    let block = select(&rows, l)?;
    let passage = select_model(&rows, &l.passage_model())?;
    let before = block.lobby.len() + block.lift.len();
    let (first, other) = (block.first.min(passage.first) + 1, block.first.max(passage.first) + 1);
    if page_of(pages, first)? != page_of(pages, other)? {
        return Err(rule(format!(
            "{}: its lift and passage rows lie on two pages; the pages' writer takes one changed block",
            l.id()
        )));
    }
    // the later block first, so the earlier one's indices still hold
    if block.first > passage.first {
        splice(&mut rows, &block, &rebuilt.lobby, (place.dx, place.dy))?;
        splice(&mut rows, &passage, &rebuilt.passage, (Milli(0), Milli(0)))?;
    } else {
        splice(&mut rows, &passage, &rebuilt.passage, (Milli(0), Milli(0)))?;
        splice(&mut rows, &block, &rebuilt.lobby, (place.dx, place.dy))?;
    }
    pages.put_rows(&rows, first)?;
    let section_page = &mut pages.modules.first_mut().ok_or_else(|| page("no section module"))?.page;
    tables::apply_replace(section_page, l, place, fits, walls)?;
    Ok((before, rebuilt.lobby.parts.len() + block.lift.len()))
}

/// The Parts page (its index in join order) that holds Parts row `row` (from 1).
fn page_of(pages: &Pages, row: usize) -> Result<usize> {
    let mut first = 1;
    for (k, n) in pages.parts_counts()?.iter().enumerate() {
        if row >= first && row < first + n {
            return Ok(k);
        }
        first += n;
    }
    Err(page(format!("Parts row {row} is on no page")))
}

/// The lobby shell rebuilt from `room` through the port, its references to the page's models foreign; the house
/// ids and models are the block's.
pub fn rebuild(
    rows: &seoul_core::ElementRows,
    block: &Block,
    house: &House,
    room: &Room,
    end: Side,
    lift: (&Lift, &str),
) -> Result<seoul_core::ElementRows> {
    rebuild_lobby(
        seeds(rows, block)?,
        (block.room_model, &block.leaf_models),
        house,
        room,
        end,
        lift,
    )
}

/// Lift `lift.0`'s lobby shell (tower `lift.1`) rebuilt from `room`, its house ids numbered from `seeds` and its
/// models the page's `models` (the room's, then each leaf's, 1-based).
pub fn rebuild_lobby(
    seeds: BTreeMap<&'static str, u32>,
    models: (u32, &[u32]),
    house: &House,
    room: &Room,
    end: Side,
    lift: (&Lift, &str),
) -> Result<seoul_core::ElementRows> {
    let pid = page_id()?;
    let mut sink = Sink::new(ElementWriter::new(node_id(lift.1)?), seeds);
    let room_model = Ref::Foreign(pid.clone(), models.0);
    let leaves: Vec<Ref> = models.1.iter().map(|&m| Ref::Foreign(pid.clone(), m)).collect();
    let placement = lift.0.service();
    let shell = ShellModels {
        room: &room_model,
        placement: &placement,
        leaves: &leaves,
    };
    room_shell(&mut sink, house, room, &shell, &[end])?;
    Ok(sink.w.finish())
}
