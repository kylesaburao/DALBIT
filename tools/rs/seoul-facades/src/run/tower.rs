//! Stage 2 and the game layer for one tower (the plan's sections 3 items 2 and 3, and 6): the element map, the show
//! runs, the lowering through the map, then each game package's rows, merged by element into [`TowerGame`].
//!
//! The calls are whole-tower: the lowering merges coincident boxes across elements and the show moves played pieces
//! into their runs' elements, so one element's rows can't be made from its own pieces alone. The run caches the result
//! per element ([`super::entries`]) and runs this once for a tower with any element missing.
//!
//! The order in an element is the lowering's rows first (the study's draw order), then the lit rooms and backings
//! (L3), the planting (L4) and the seals' strokes (L6). The L5 packages (the park as a walkable place, the ceiling
//! painting, their lobby) add their rows and hooks here when they land.

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use crate::game::elements::ElementMap;
use crate::game::planting::planting;
use crate::game::rooms::rooms;
use crate::game::seal::{SealBlock, seal};
use crate::game::show::{ShowOut, ShowRole, show};
use crate::game::{GameLight, GameOut, GameRow};
use crate::lower::{Placement, lower};
use crate::names::{ElementId, Mat};
use crate::page::hooks::Hook;
use crate::run::error::{Result, RunError};
use crate::run::stage1::Built;
use crate::study::rooms::RoomGrid;
use crate::study::{PieceTag, Prim};

/// One part's show data: the row it is in its element's rows, its run's id (ShowDomain) and its sample (ShowSample).
#[derive(Clone, Debug, PartialEq)]
pub struct ShowAttr {
    /// The row's index in the element's rows, from 0.
    pub row: usize,
    /// The run's id.
    pub domain: String,
    /// The strip's place in the run, from 1.
    pub sample: u32,
}

/// One element's rows before they are written: its game rows, its lights (each on one of its rows), the show data of
/// its run's parts and the hooks for what rows can't carry.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ElementGame {
    /// The rows, in the module doc's order.
    pub rows: Vec<GameRow>,
    /// The lights; a light's `part` indexes `rows`.
    pub lights: Vec<GameLight>,
    /// The show data, for a run's element.
    pub show: Vec<ShowAttr>,
    /// The hooks ([`Hook`]).
    pub hooks: Vec<Hook>,
}

/// One tower's elements and its show.
#[derive(Clone, Debug)]
pub struct TowerGame {
    /// The tower.
    pub tower: TowerKey,
    /// Every element with rows, by id.
    pub elements: BTreeMap<ElementId, ElementGame>,
    /// The show runs.
    pub show: ShowOut,
}

/// What stage 2 reads besides the tower.
pub struct Stage2<'a> {
    /// The lit-room grids.
    pub grids: &'a [RoomGrid; 3],
    /// The tower's placement.
    pub place: &'a Placement,
    /// Each material's finish.
    pub finish: &'a dyn Fn(Mat) -> FinishKey,
    /// The show roles Kit switches on.
    pub roles: &'a [ShowRole],
}

/// Stage 2 and the game layer of `built` (module doc).
pub fn stage2(built: &Built, inputs: &Stage2<'_>) -> Result<TowerGame> {
    let t = &built.t;
    let tower = built.tower.tower_key();
    let place = inputs.place;
    let mut map = ElementMap::of(tower, t, &t.prims)?;
    let shown = show(t, &t.prims, place, inputs.roles)?;
    map.assign_runs(&shown)?;
    let element_of = |tag: &PieceTag| map.element_of(tag);
    let lowered = lower(t, &t.prims, place, inputs.finish, &element_of)?;
    let mut out = GameOut::default();
    for (id, rows) in lowered.rows {
        let rows = rows
            .into_iter()
            .map(|part| GameRow {
                flags: map.flags(&part.tag),
                part,
                name: None,
            })
            .collect();
        out.rows.insert(id, rows);
    }
    let room_elements = room_elements(&map, &t.prims)?;
    let room_of = |tag: &PieceTag| room_elements.get(tag).copied().unwrap_or_else(|| map.element_of(tag));
    out.merge(rooms(&t.prims, inputs.grids, place, &room_of)?.out);
    out.merge(planting(t, place, &element_of)?);
    for block in SealBlock::in_tower(t, &element_of)? {
        out.merge(seal(tower, &block, place)?);
    }
    // TODO(L5): the park as a walkable place and the ceiling painting merge here, with their hooks
    // (`Hook::SkyArtTiles` on each ceiling panel's tiles, `Hook::LiftLobby` on the park's stop).
    let mut elements: BTreeMap<ElementId, ElementGame> = BTreeMap::new();
    for (id, rows) in out.rows {
        elements.entry(id).or_default().rows = rows;
    }
    for (id, lights) in out.lights {
        elements.entry(id).or_default().lights = lights;
    }
    show_attrs(&shown, &mut elements)?;
    Ok(TowerGame {
        tower,
        elements,
        show: shown,
    })
}

/// The Rooms element of each glass prism with lit faces: its first side's ([`ElementMap::rooms`]). `rooms` gives one
/// element per prism, so every side's rooms share the first side's element until it takes one per side.
fn room_elements(map: &ElementMap, prims: &[Prim]) -> Result<BTreeMap<PieceTag, ElementId>> {
    let mut out = BTreeMap::new();
    for prim in prims {
        if matches!(prim, Prim::Prism { .. }) && !prim.glass_faces().is_empty() {
            let tag = prim.tag();
            out.insert(tag, map.rooms(&tag, 0)?);
        }
    }
    Ok(out)
}

/// Each run part's show data, by the row the lowering wrote it to: the `part`-th row of its piece in its run's element.
/// A run part the lowering didn't write there is an error.
fn show_attrs(shown: &ShowOut, elements: &mut BTreeMap<ElementId, ElementGame>) -> Result<()> {
    for run in &shown.runs {
        let missing = || {
            RunError::Value(format!(
                "show run {}: a part the lowering didn't write in {}",
                run.id, run.element
            ))
        };
        let element = elements.get_mut(&run.element).ok_or_else(missing)?;
        let mut by_tag: BTreeMap<PieceTag, Vec<usize>> = BTreeMap::new();
        for (i, row) in element.rows.iter().enumerate() {
            by_tag.entry(row.part.tag).or_default().push(i);
        }
        for part in &run.parts {
            let row = *by_tag
                .get(&part.tag)
                .and_then(|rows| rows.get(part.part))
                .ok_or_else(missing)?;
            element.show.push(ShowAttr {
                row,
                domain: part.domain.clone(),
                sample: part.sample,
            });
        }
    }
    Ok(())
}
