//! The node `seoul.below.service_lift.<Tower>` ([`run`]): reads the committed Below pages, the towers' hall inputs
//! and the house values, and places each tower's service lift by the rule's rungs ([`crate::rule::place`]). R0 keeps a
//! lift as committed. R1 slides it along its axis: its lift rows move, its B1 lobby shortens from its shaft end through
//! the port of the kit's room shell, and every table that names it moves with them. R2 re-places it: the lift rows move
//! by (dx, dy), the lobby is rebuilt through the shell's port from the fitted record (`Room::fitted`) and the passage
//! through the corridor fit-out's port ([`crate::passage`]), both replacing their committed rows, and the tables move
//! ([`tables::apply_replace`]). Each move refreshes the section's part estimate. The run gives the pages' texts and the
//! heads fact; a run on pages it wrote keeps every lift (R0) and gives the same bytes.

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
use crate::pages::estimate;
use crate::passage::record::Corridor;
use crate::passage::{Fitout, ids, passage};
use crate::place::{Place, Rung};
use crate::rule::{self, EVEN, Hall};
use crate::shell::frame::Sink;
use crate::shell::room::{Room, ShellModels, Side, room_shell};
use crate::tables::{self, Moves, head_points, lobby_room};
use seoul_core::rows::Cell;
use seoul_core::rows::schema::{Col, Target};

/// The pages' folder under the repo.
pub const PAGES_DIR: &str = "studio/context";

/// The node's id for the tower `tower` (`seoul.below.service_lift.<tower>`).
pub fn node_id(tower: &str) -> Result<ElementId> {
    Ok(ElementId::of(NODE.0, NODE.1, tower)?)
}

/// A re-placed lift's rebuilt rows, each in the port's element form (references to the page's models foreign).
#[derive(Clone, Debug, PartialEq)]
struct Rebuilt {
    /// The B1 lobby's shell, from the lobby's Room record at the fitted place.
    lobby: seoul_core::ElementRows,
    /// The passage's fit-out.
    passage: seoul_core::ElementRows,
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
    /// Whether the run moved the lift's rows and tables (R1 or R2).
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

/// The run (module doc) on the repo at `repo` with the towers' hall inputs `halls` (by tower key).
pub fn run(repo: &Path, halls: &BTreeMap<String, HallInputs>) -> Result<Outcome> {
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
                let fits = fits.ok_or_else(|| rule(format!("{}: a re-place with no fit", l.id())))?;
                let fit = r
                    .place
                    .fit
                    .ok_or_else(|| rule(format!("{}: a re-place with no fit", l.id())))?;
                r.lobby_d = fit.lobby.d.to_f64();
                let rebuilt = rebuilt(repo, &pages, &l, &tower, &house, &r.place)?;
                r.block_rows = replace_rows(&mut pages, &l, &r.place, &fits, &rebuilt, &walls)?;
                r.applied = true;
            }
        }
        report.push(r);
    }
    estimate::refresh(pages.section_mut()?)?;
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
    let changes = [
        (
            block.first + 1,
            count(rebuilt.lobby.parts.len())? - count(block.lobby.len())?,
        ),
        (
            passage.first + 1,
            count(rebuilt.passage.parts.len())? - count(passage.lobby.len())?,
        ),
    ];
    // the later block first, so the earlier one's indices still hold
    if block.first > passage.first {
        splice(&mut rows, &block, &rebuilt.lobby, (place.dx, place.dy))?;
        splice(&mut rows, &passage, &rebuilt.passage, (Milli(0), Milli(0)))?;
    } else {
        splice(&mut rows, &passage, &rebuilt.passage, (Milli(0), Milli(0)))?;
        splice(&mut rows, &block, &rebuilt.lobby, (place.dx, place.dy))?;
    }
    pages.put_rows_at(&rows, &changes)?;
    let section_page = &mut pages.modules.first_mut().ok_or_else(|| page("no section module"))?.page;
    tables::apply_replace(section_page, l, place, fits, walls)?;
    Ok((before, rebuilt.lobby.parts.len() + block.lift.len()))
}

/// A row count as a signed difference's term.
fn count(n: usize) -> Result<i64> {
    i64::try_from(n).map_err(|_| page("a row count past i64"))
}

/// A re-placed lift's rebuilt rows (module doc): its lobby's shell from the committed Room record fitted at `place`,
/// and its passage's fit-out from the committed Corridor record moved there, its segment and leaf models the committed
/// passage's.
fn rebuilt(repo: &Path, pages: &Pages, l: &Lift, tower: &str, house: &House, place: &Place) -> Result<Rebuilt> {
    let fit = place
        .fit
        .ok_or_else(|| rule(format!("{}: a re-place with no fit", l.id())))?;
    let rows = pages.decode()?.rows;
    let mut section = match &pages.modules.first().ok_or_else(|| page("no section module"))?.page.ret {
        luaupage::Value::Map(m) => m.clone(),
        _ => return Err(page("the Below module doesn't return a table")),
    };
    let committed = lobby_room(&mut section, l)?;
    let [door] = committed.doors.as_slice() else {
        return Err(rule(format!("{} hasn't one door", l.lobby())));
    };
    let room = committed.fitted(&fit, door.width);
    let block = select(&rows, l)?;
    let lobby = rebuild(&rows, &block, house, &room, fit.lobby.near, (l, tower))?;
    let fitout = Fitout::load(repo, &section)?;
    let name = l.passage();
    let rec = Corridor::read(&section, &name)?;
    let lobby_door = rec
        .openings
        .iter()
        .find(|o| o.to == l.lobby())
        .ok_or_else(|| rule(format!("{name} has no door to {}", l.lobby())))?;
    let moved = Corridor::passage(
        &rec,
        (&fit.lobby, &l.lobby(), lobby_door.width),
        &fit.passage,
        fitout.dims.door_h,
    )?;
    let built = passage(&fitout, &moved, &ids::seeds(&rows.meta, &name), node_id(tower)?)?;
    if let Some(w) = built.warnings.first() {
        return Err(rule(format!("{name}: {w}")));
    }
    let models = passage_models(&rows, &l.passage_model())?;
    Ok(Rebuilt {
        lobby,
        passage: onto(built.rows, &models)?,
    })
}

/// The committed passage's models (its segment, then its children in order), 1-based.
fn passage_models(rows: &seoul_core::ElementRows, name: &str) -> Result<Vec<u32>> {
    let block = select_model(rows, name)?;
    let top = block.room_model;
    let mut out = vec![top];
    for (i, m) in rows.models.iter().enumerate() {
        if m.parent == Ref::Local(top) {
            out.push(u32::try_from(i + 1).map_err(|_| page("a model index past u32"))?);
        }
    }
    Ok(out)
}

/// A built passage's rows with its local models put onto the committed passage's `models`, in order.
fn onto(mut built: seoul_core::ElementRows, models: &[u32]) -> Result<seoul_core::ElementRows> {
    if built.models.len() != models.len() {
        return Err(rule(format!(
            "the rebuilt passage has {} models, the committed one {}: a longer run's models aren't spliced",
            built.models.len(),
            models.len()
        )));
    }
    let pid = page_id()?;
    let map = |r: &Ref| -> Result<Ref> {
        match r {
            Ref::Local(k) => models
                .get(*k as usize - 1)
                .map(|&m| Ref::Foreign(pid.clone(), m))
                .ok_or_else(|| rule("a passage part's model past its models")),
            other => Ok(other.clone()),
        }
    };
    for p in &mut built.parts {
        p.model = map(&p.model)?;
    }
    for (key, list) in &mut built.rows {
        let fields = key.fields();
        for row in list {
            for ((_, c), cell) in fields.iter().zip(row.iter_mut()) {
                if let (Col::Ref(Target::Model), Cell::Ref(r)) = (c, &mut *cell) {
                    *r = map(r)?;
                }
            }
        }
    }
    Ok(built)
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
