//! The model tree (the plan's sections 6 item 6 and 10, call 3): `DalbitSeoul` and its sections are Folders (the
//! Luau builder's, not rows); each tower is one container Model named by its key, directly in the Towers section, so
//! CityLights' outermost Model under `DalbitSeoul.Towers` is still the tower; each element is a Model inside it. A lift
//! stop's lobby element keeps the paths the lifts read: `Workspace.DalbitSeoul.Towers.<Key>.<Floor>.LiftLobby`, with
//! the street lobby's `Heads` beside its `LiftLobby` (Below's `<Key>.Lobby.Heads`); a lobby element with no lift (GUST's
//! street hall) has no `LiftLobby`.
//!
//! An element's Model name is its id's kind and indices joined by [`NAME_SEP`] (`slice-2-5-11`): stable, derived from
//! the id (its Meta sourceId), and free of `/`, `|`, newlines, a leading `(` and the paths' `.`. A lobby is named by
//! its floor and the container by its tower's key, as the paths need; a show run's Model by its run id
//! ([`write_run_model`]), as today's are (no lift path runs through it); a fit-out element's by its stop's floor
//! ([`crate::game::fitout::model_name`]: `Fitout-SkyFloor-7-3`), in the container like every other decor element, since
//! the stop's Model is a lobby element written after it.
//!
//! The row writer's Models rows carry every stream mode (the container's is `nonatomic`) and no level of detail, so
//! [`write_models`] leaves `LevelOfDetail` unset and returns it as an [`Unwritten`]; the pages never write it.

use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::{ElementWriter, Ref, Stream};

use super::error::ElementError;
use super::kind::{Kind, LevelOfDetail, Slot, StreamMode};
use crate::Result;
use crate::game::fitout;
use crate::game::show::run_id;
use crate::names::{ElementId, ElementPart, named_enum};

/// The separator of an element Model's name parts.
pub const NAME_SEP: char = '-';
/// The separator of a path's names (`seoul_towers_layout.PATH_SEP`).
pub const PATH_SEP: &str = ".";
/// The Towers section's path from Workspace (`seoul_towers_layout.PATH_ROOT`, `studio/context/seoul_towers_layout.py`).
pub const PATH_ROOT: &str = "Workspace.DalbitSeoul.Towers";
/// The lift lobby's Model in each floor's Model (`seoul_towers_layout.M_LIFT`).
pub const LIFT_LOBBY: &str = "LiftLobby";
/// The heads' Model in the street lobby (`seoul_towers_lobby_design_plan.M_HEADS`), Below's service lift landing.
pub const HEADS: &str = "Heads";

named_enum! {
    /// A lift stop's floor: the `Lifts` table's floor keys, each its lobby element's Model name.
    pub enum Floor {
        /// The street lobby (`seoul_towers_layout.FLOOR_LOBBY`).
        Lobby => "Lobby",
        /// The terrace stop (`seoul_towers_terrace_names.FLOOR_TERRACE`).
        Terrace => "Terrace",
        /// The sky floor (`seoul_towers_layout.FLOOR_SKY`).
        SkyFloor => "SkyFloor",
        /// SKY GATE's -x leg's door onto the park (`Kit.Lifts.TowerFloors.LegPark1`).
        LegPark1 => "LegPark1",
        /// SKY GATE's +x leg's door onto the park (`Kit.Lifts.TowerFloors.LegPark2`).
        LegPark2 => "LegPark2",
        /// SKY GATE's leg terraces, lowest first, the odd ones on the -x leg (`Kit.Lifts.TowerFloors.LegTerrace1` to
        /// `LegTerrace6`).
        LegTerrace1 => "LegTerrace1",
        /// See [`Floor::LegTerrace1`].
        LegTerrace2 => "LegTerrace2",
        /// See [`Floor::LegTerrace1`].
        LegTerrace3 => "LegTerrace3",
        /// See [`Floor::LegTerrace1`].
        LegTerrace4 => "LegTerrace4",
        /// See [`Floor::LegTerrace1`].
        LegTerrace5 => "LegTerrace5",
        /// See [`Floor::LegTerrace1`].
        LegTerrace6 => "LegTerrace6",
    }
}

impl Floor {
    /// The lobby slot of `tower`'s stop on this floor: `b` is the floor's place in [`Floor::ALL`].
    pub fn slot(self, tower: TowerKey) -> Slot {
        Slot {
            tower,
            kind: Kind::Lobby,
            b: self as u32,
            f: 0,
            t: 0,
        }
    }

    /// The floor a lobby slot stands for.
    pub fn of_slot(slot: &Slot) -> Option<Self> {
        if slot.kind != Kind::Lobby {
            return None;
        }
        usize::try_from(slot.b).ok().and_then(|b| Self::ALL.get(b)).copied()
    }
}

/// A Model the row writer can't fully carry.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Unwritten {
    /// A `LevelOfDetail`, left unset.
    LevelOfDetail(LevelOfDetail),
}

/// The Models rows [`write_models`] wrote for one element.
#[derive(Clone, Debug, PartialEq)]
pub struct ElementModels {
    /// The element's Model: its parts' model.
    pub element: Ref,
    /// A lobby's `LiftLobby` Model.
    pub lift_lobby: Option<Ref>,
    /// The street lobby's `Heads` Model.
    pub heads: Option<Ref>,
    /// What the writer couldn't carry.
    pub unwritten: Vec<Unwritten>,
}

/// The lift lobby's path of `tower`'s stop on `floor`, as the `Lifts` table writes it.
pub fn lift_path(tower: TowerKey, floor: Floor) -> String {
    [PATH_ROOT, tower.key(), floor.as_str(), LIFT_LOBBY].join(PATH_SEP)
}

/// The Model name of a slot (the module's header).
pub fn model_name(slot: &Slot) -> Result<String> {
    if slot.kind == Kind::Tower {
        return Ok(slot.tower.key().to_owned());
    }
    if let Some(floor) = Floor::of_slot(slot) {
        return Ok(floor.as_str().to_owned());
    }
    if slot.kind == Kind::Fitout {
        return fitout::model_name(slot);
    }
    let kind = slot.kind.element_kind().ok_or(ElementError::Container(*slot))?;
    let sep = NAME_SEP;
    Ok(format!("{kind}{sep}{}{sep}{}{sep}{}", slot.b, slot.f, slot.t))
}

/// Writes `slot`'s Models rows into its element's writer `w`: its Model (in `container`, the tower's container Model's
/// reference, or in the section for the container itself), a lobby's `LiftLobby` when it has a lift (`lift`: a lift
/// stop's lobby, not GUST's street hall, whose way up is the house's lifts) and the street lobby's `Heads`.
pub fn write_models(w: &mut ElementWriter, slot: &Slot, container: Ref, lift: bool) -> Result<ElementModels> {
    let streaming = slot.kind.streaming();
    let stream = match streaming.mode {
        StreamMode::Persistent => Stream::Persistent,
        StreamMode::Atomic => Stream::Atomic,
        StreamMode::Nonatomic => Stream::Nonatomic,
    };
    let unwritten = streaming.lod.map(Unwritten::LevelOfDetail).into_iter().collect();
    let parent = if slot.kind == Kind::Tower { Ref::None } else { container };
    let element = model(w, &model_name(slot)?, parent, stream)?;
    let floor = Floor::of_slot(slot);
    let lift_lobby = match floor {
        Some(_) if lift => Some(model(w, LIFT_LOBBY, element.clone(), stream)?),
        _ => None,
    };
    let heads = match floor {
        Some(Floor::Lobby) => Some(model(w, HEADS, element.clone(), stream)?),
        _ => None,
    };
    Ok(ElementModels {
        element,
        lift_lobby,
        heads,
        unwritten,
    })
}

/// Writes a show run's Model into its element's writer `w`, in `container` (the tower's container Model's reference):
/// named by its run id ([`run_id`]), as today's run Models are, and streaming as decor does ([`Kind::Detail`]: its
/// lines are decor rows), its level of detail returned as [`Unwritten`].
pub fn write_run_model(w: &mut ElementWriter, run: &ElementId, container: Ref) -> Result<ElementModels> {
    let ElementPart::ShowRun { role, n } = run.part else {
        return Err(ElementError::NotARun(*run).into());
    };
    let streaming = Kind::Detail.streaming();
    let stream = match streaming.mode {
        StreamMode::Persistent => Stream::Persistent,
        StreamMode::Atomic => Stream::Atomic,
        StreamMode::Nonatomic => Stream::Nonatomic,
    };
    let unwritten = streaming.lod.map(Unwritten::LevelOfDetail).into_iter().collect();
    let element = model(w, &run_id(run.tower.key(), role, n), container, stream)?;
    Ok(ElementModels {
        element,
        lift_lobby: None,
        heads: None,
        unwritten,
    })
}

/// One Models row with no attributes, tags or pivot.
fn model(w: &mut ElementWriter, name: &str, parent: Ref, stream: Stream) -> Result<Ref> {
    w.model(name, parent, stream, Vec::new(), Vec::new(), None)
        .map_err(|e| ElementError::Rows(e.to_string()).into())
}
