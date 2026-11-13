//! One element's rows, written ([`write_element`]): its Models rows (the tower's container, a show run's Model or an
//! element's, through L7's [`write_models`] and [`write_run_model`], and each door leaf's Model, [`leaf_models`]), one
//! Meta row, its parts with their flags and
//! names, its lights, its signs, a run's ShowDomain and ShowSample, and its hooks ([`super::hooks`]).
//!
//! The element's `seoul_core` id is its [`ElementId::rows_id`] under [`ROWS_KIND`] in the Towers section, so page
//! assembly writes a tower's container first. Every row is locked (`s`, brief 64 item 22); a row that doesn't collide
//! is decor (`d`), one that casts no shadow `n`, a Seat `S`.
//!
//! The element's Model carries its `seoul_core` id's text as [`ATTR_ELEMENT_ID`], the Elements table's id, so the
//! deploy driver finds it in the place.
//!
//! The Meta row is the element's: its id as the sourceId (the Model's name derives from it), [`META_GROUP`], the
//! element's kind as the component ([`COMPONENT_TOWER`] for the container, the show kind for a run) and the tower's key
//! as the placement.

use seoul_core::ElementRows;
use seoul_core::decode::section_segment;
use seoul_core::rows::names::{
    ATTR_SHOW_DOMAIN, ATTR_SHOW_SAMPLE, FLAG_DECOR, FLAG_NO_SHADOW, FLAG_SEAT, FLAG_STRUCTURAL,
};
use seoul_core::rows::{AttrValue, ElementWriter, LightSpec, Ref, Stream, attr_number};

use crate::game::RowFlags;
use crate::game::elements::{ElementModels, Slot, Unwritten, write_models, write_run_model};
use crate::names::{ATTR_ELEMENT_ID, ElementId, ElementPart, SHOW_KIND, doors};
use crate::page::hooks::{Hook, HookValues};
use crate::run::error::{Result, RunError};
use crate::run::tower::ElementGame;

/// The section key (`SeoulPlan.Towers`, `SeoulPlanTowers.luau`).
pub const SECTION: &str = "Towers";
/// The node kind of every Towers element's `seoul_core` id (`seoul.towers.facade.<element id>`).
pub const ROWS_KIND: &str = "facade";
/// The Meta group of every Towers row (`seoul_towers_rows.GROUP`, `studio/context/seoul_towers_rows.py:34`: the
/// archive's parent group for the towers).
pub const META_GROUP: &str = "skyscrapers";
/// The Meta component of the tower's container (today's tower models' `ComponentType`, `seoul_towers.py`).
pub const COMPONENT_TOWER: &str = "tower";

/// An element written, with what its Models rows couldn't carry.
#[derive(Clone, Debug, PartialEq)]
pub struct Written {
    /// The rows.
    pub rows: ElementRows,
    /// What the Models rows couldn't carry: a decor element's `StreamingMesh` level of detail, which the pages never
    /// write (b6: the Luau side doesn't set `Model.LevelOfDetail`), so every Models row keeps its 10 cells.
    pub unwritten: Vec<Unwritten>,
}

/// The `seoul_core` id of `id`.
pub fn rows_id(id: &ElementId) -> Result<seoul_core::ElementId> {
    Ok(id.rows_id(&section_segment(SECTION), ROWS_KIND)?)
}

/// A row's flags as the rows write them, in [`seoul_core::rows::names::FLAGS`]' order.
pub fn flags_text(flags: RowFlags) -> String {
    let mut out = String::new();
    if !flags.collide {
        out.push(FLAG_DECOR);
    }
    out.push(FLAG_STRUCTURAL);
    if !flags.shadow {
        out.push(FLAG_NO_SHADOW);
    }
    if flags.seat {
        out.push(FLAG_SEAT);
    }
    out
}

/// Writes element `id` from its game rows (module doc), its hooks' Kit values from `values`.
pub fn write_element(id: &ElementId, game: &ElementGame, values: &HookValues) -> Result<Written> {
    let container = rows_id(&ElementId::container(id.tower))?;
    let mut w = ElementWriter::new(rows_id(id)?);
    let lift = game.hooks.iter().any(|h| matches!(h, Hook::LiftLobby { .. }));
    let (models, component) = match id.part {
        ElementPart::Container => (
            write_models(&mut w, &Slot::container(id.tower), Ref::None, false)?,
            COMPONENT_TOWER.to_owned(),
        ),
        ElementPart::ShowRun { .. } => (
            write_run_model(&mut w, id, Ref::Foreign(container, 1))?,
            SHOW_KIND.to_owned(),
        ),
        ElementPart::Element { kind, .. } => (
            write_models(&mut w, &Slot::of_id(id), Ref::Foreign(container, 1), lift)?,
            kind.to_string(),
        ),
    };
    let meta = w.meta(&id.to_string(), META_GROUP, &component, id.tower.key())?;
    let in_lobby = lobby_rows(id, &game.hooks, &models)?;
    let in_heads = heads_rows(id, &game.hooks, &models)?;
    let in_leaves = leaf_models(&mut w, &game.hooks, &models)?;
    for (i, row) in game.rows.iter().enumerate() {
        let leaf = in_leaves.iter().find(|(rows, _)| rows.contains(&i));
        let model = match (&in_lobby, &in_heads, leaf) {
            (_, _, Some((_, leaf))) => leaf.clone(),
            (Some((rows, lobby)), _, _) if rows.contains(&i) => lobby.clone(),
            (_, Some((rows, heads)), _) if rows.contains(&i) => heads.clone(),
            _ => models.element.clone(),
        };
        let at = row.part.write(&mut w, meta, &flags_text(row.flags), model)?;
        if let Some(name) = row.name {
            w.name(Ref::Local(at), name)?;
        }
    }
    let part = |i: usize| -> Result<Ref> {
        if i >= game.rows.len() {
            return Err(RunError::Value(format!(
                "{id}: row {i} names no row of {}",
                game.rows.len()
            )));
        }
        Ok(Ref::Local(u32::try_from(i + 1).map_err(|_| {
            RunError::Value(format!("{id}: row {i} is past a u32"))
        })?))
    };
    for l in &game.lights {
        let spec = LightSpec {
            class: &l.class,
            face: &l.face,
            range: l.range,
            angle: l.angle,
            brightness: l.brightness,
            colour: &l.colour,
            shadows: l.shadows,
            enabled: l.enabled,
        };
        w.light(part(l.part)?, &spec)?;
    }
    for s in &game.signs {
        w.sign(part(s.part)?, &s.face, &s.text, &s.font, &s.colour, &s.style)?;
    }
    for s in &game.show {
        w.attr(part(s.row)?, ATTR_SHOW_DOMAIN, AttrValue::Str(s.domain.clone()))?;
        w.attr(part(s.row)?, ATTR_SHOW_SAMPLE, attr_number(f64::from(s.sample))?)?;
    }
    let mut sky_art = false;
    for hook in &game.hooks {
        match hook {
            Hook::SkyArtTiles(tiles) => {
                sky_art = true;
                for &i in tiles {
                    w.tag(part(i)?, &values.sky_art_tag)?;
                }
            }
            Hook::LiftLobby { zone, .. } => {
                w.interior(part(*zone)?, &values.lift_hall)?;
            }
            Hook::Heads(_) | Hook::DoorLeaf(_) => {}
        }
    }
    let mut rows = w.finish();
    let id_text = AttrValue::Str(rows.id.to_string());
    model_attrs(&mut rows, &models.element, &[(ATTR_ELEMENT_ID.to_owned(), id_text)])?;
    if sky_art {
        model_attrs(&mut rows, &models.element, &values.sky_art_attrs)?;
    }
    Ok(Written {
        rows,
        unwritten: models.unwritten,
    })
}

/// The rows a [`Hook::LiftLobby`] puts in the element's `LiftLobby` Model, with that Model; `None` without the hook.
/// The hook on an element with no `LiftLobby` Model (not a lift stop's lobby) is an error.
fn lobby_rows(id: &ElementId, hooks: &[Hook], models: &ElementModels) -> Result<Option<(Vec<usize>, Ref)>> {
    let Some(rows) = hooks.iter().find_map(|h| match h {
        Hook::LiftLobby { rows, .. } => Some(rows.clone()),
        Hook::SkyArtTiles(_) | Hook::Heads(_) | Hook::DoorLeaf(_) => None,
    }) else {
        return Ok(None);
    };
    let lobby = models.lift_lobby.clone().ok_or_else(|| {
        RunError::Value(format!(
            "{id}: a lift lobby hook on an element that is no lift stop's lobby"
        ))
    })?;
    Ok(Some((rows, lobby)))
}

/// The rows a [`Hook::Heads`] puts in the element's `Heads` Model, with that Model; `None` without the hook. The hook
/// on an element with no `Heads` Model (not the street lobby) is an error.
fn heads_rows(id: &ElementId, hooks: &[Hook], models: &ElementModels) -> Result<Option<(Vec<usize>, Ref)>> {
    let Some(rows) = hooks.iter().find_map(|h| match h {
        Hook::Heads(rows) => Some(rows.clone()),
        Hook::SkyArtTiles(_) | Hook::LiftLobby { .. } | Hook::DoorLeaf(_) => None,
    }) else {
        return Ok(None);
    };
    let heads = models
        .heads
        .clone()
        .ok_or_else(|| RunError::Value(format!("{id}: a heads hook on an element that is no street lobby")))?;
    Ok(Some((rows, heads)))
}

/// Writes each [`Hook::DoorLeaf`]'s Model in the element's Model (`names::doors`): named [`doors::LEAF`], streamed
/// atomic, tagged [`doors::TAG`], with its entrance, side, track and open and closed pivots as attributes and its world
/// pivot the open one; each with the rows it holds.
fn leaf_models(w: &mut ElementWriter, hooks: &[Hook], models: &ElementModels) -> Result<Vec<(Vec<usize>, Ref)>> {
    let mut out = Vec::new();
    for hook in hooks {
        let Hook::DoorLeaf(leaf) = hook else { continue };
        let attrs = vec![
            (doors::ENTRANCE.to_owned(), AttrValue::Str(leaf.entrance.clone())),
            (doors::SIDE.to_owned(), attr_number(f64::from(leaf.side))?),
            (doors::TRACK.to_owned(), attr_number(f64::from(leaf.track))?),
            (doors::OPEN_PIVOT.to_owned(), AttrValue::CFrame(leaf.open)),
            (doors::CLOSED_PIVOT.to_owned(), AttrValue::CFrame(leaf.closed)),
        ];
        let model = w.model(
            doors::LEAF,
            models.element.clone(),
            Stream::Atomic,
            attrs,
            vec![doors::TAG.to_owned()],
            None,
        )?;
        w.world_pivot(&model, leaf.open.0.map(geom::Milli::to_f64))?;
        out.push((leaf.rows.clone(), model));
    }
    Ok(out)
}

/// Sets `attrs` on the element's Model `model` (a local reference), after the attributes it has: the row writer takes
/// a Model's attributes when it writes the row, and L7 writes the element's Models rows with none.
fn model_attrs(rows: &mut ElementRows, model: &Ref, attrs: &[(String, AttrValue)]) -> Result<()> {
    let Ref::Local(i) = model else {
        return Err(RunError::Value(format!("{}: its Model is not its own row", rows.id)));
    };
    let at = usize::try_from(*i).ok().and_then(|i| i.checked_sub(1));
    let target = at
        .and_then(|i| rows.models.get_mut(i))
        .ok_or_else(|| RunError::Value("a Model reference names no Models row".to_owned()))?;
    for (name, value) in attrs {
        if name.is_empty() || target.attrs.iter().any(|(k, _)| k == name) {
            return Err(RunError::Value(format!(
                "{}: attribute {name:?} is empty or given twice",
                target.name
            )));
        }
        target.attrs.push((name.clone(), value.clone()));
    }
    Ok(())
}
