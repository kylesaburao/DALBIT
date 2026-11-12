//! The node `seoul.below.service_lift.Needle` ([`run`]): reads the committed Below pages, the tower doors and the
//! house values; places the shaft by the rule ([`crate::rule`]); rebuilds the `ServiceLiftA` block and every table
//! that names it together; and gives the pages' texts and the heads fact. A run on pages it wrote finds dx 0 and
//! gives the same bytes.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use geom::Milli;
use geom::pymath::radians;
use kit::Kit;
use seoul_core::ElementId;
use seoul_core::rows::{ElementWriter, Ref};

use crate::block::{Block, page_id, seeds, select, splice};
use crate::doors::TowerDoor;
use crate::error::{Result, page, rule};
use crate::fact::{self, Fact};
use crate::house::House;
use crate::names::{Lift, NODE};
use crate::pages::Pages;
use crate::rule::{Band, Rect, check, clearances, shift};
use crate::shell::frame::Sink;
use crate::shell::room::{Room, ShellModels, Side, room_shell};
use crate::tables::{self, Moves, head_points, lobby_room};

/// The pages' folder under the repo.
pub const PAGES_DIR: &str = "studio/context";
/// The lattice step dx keeps even, so half of it (the lobby's centre) stays on the lattice.
const EVEN: i64 = 2;

/// The node's id for the tower `tower` (`seoul.below.service_lift.<tower>`).
pub fn node_id(tower: &str) -> Result<ElementId> {
    Ok(ElementId::of(NODE.0, NODE.1, tower)?)
}

/// What a run gives.
#[derive(Clone, Debug)]
pub struct Outcome {
    /// Each page's file and its text.
    pub texts: Vec<(PathBuf, String)>,
    /// The heads fact.
    pub fact: Fact,
    /// The move's figures.
    pub report: Report,
}

/// The move's figures.
#[derive(Clone, Debug, PartialEq)]
pub struct Report {
    /// The shift east.
    pub dx: Milli,
    /// Each door band a head crosses, after the move: (door, head (0 the shaft, 1 the landing), set-back).
    pub clearances: Vec<(usize, usize, Milli)>,
    /// The B1 lobby's depth after the move.
    pub lobby_d: f64,
    /// The Parts rows of each page's join slice, before and after.
    pub page_parts: (Vec<usize>, Vec<usize>),
    /// The block's rows, before and after.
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

/// The run (module doc) on the repo at `repo` for lift `l` of tower `tower`, with the tower's doors `doors`.
pub fn run(repo: &Path, l: &Lift, tower: &str, doors: &[TowerDoor]) -> Result<Outcome> {
    let house = House::read(&Kit::load(repo)?)?;
    let mut pages = Pages::read(&repo.join(PAGES_DIR))?;
    let mut section = pages.section_mut()?.clone();
    let shaft = Rect::of(&head_points(&mut section, &l.head_shaft())?)?;
    let landing = Rect::of(&head_points(&mut section, &l.head_landing())?)?;
    let room = lobby_room(&mut section, l)?;
    let inside = (shaft.x0.to_f64() + shaft.x1.to_f64()) / 2.0;
    let bands = doors.iter().map(|d| Band::of(d, inside)).collect::<Result<Vec<_>>>()?;
    let clear = lat(house.clear_primary)?;
    let raw = shift(&bands, &[shaft, landing], clear)?;
    let dx = Milli(raw.0 + raw.0.rem_euclid(EVEN));
    let moved = [shaft.moved(dx), landing.moved(dx)];
    let (room2, moves, end) = shortened(&room, dx)?;
    check(&bands, &moved, clear, room2.d)?;

    let decoded = pages.decode()?;
    let mut rows = decoded.rows;
    let block = select(&rows, l)?;
    let port = rebuild(&rows, &block, &house, &room2, end, (l, tower))?;
    let before = pages.parts_counts()?;
    let block_before = block.lobby.len() + block.lift.len();
    splice(&mut rows, &block, &port, dx)?;
    pages.put_rows(&rows, block.first + 1)?;
    let section_page = &mut pages.modules.first_mut().ok_or_else(|| page("no section module"))?.page;
    tables::apply(section_page, l, moves)?;
    let fact = fact::build(section_page)?;
    let after = pages.parts_counts()?;
    Ok(Outcome {
        texts: pages.texts()?,
        fact,
        report: Report {
            dx,
            clearances: clearances(&bands, &moved),
            lobby_d: room2.d,
            page_parts: (before, after),
            block_rows: (block_before, port.parts.len() + block.lift.len()),
        },
    })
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
