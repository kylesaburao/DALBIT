//! The ground level's rows (G3, [`Ground`]) on the model tree today's Luau readers walk: every lift stop is one lobby
//! element, its floor's slot ([`Floor::slot`]: `b` the floor's place in [`Floor::ALL`]), whose Model is the floor
//! (`DalbitSeoul.Towers.<Key>.<Floor>`) with its `LiftLobby` (and the street lobby's `Heads`) inside. G3's lobby
//! elements are named by their model paths ([`Ground::models`]: the floor first, then `LiftLobby`, `Heads` or the
//! hall's shell): each is merged into its floor's element, its rows in the `LiftLobby` Model by [`Hook::LiftLobby`]
//! (its `LiftHallZone` the zone), in the `Heads` Model by [`Hook::Heads`], and any other in the floor's Model; each
//! tower door's leaf in its own Model by [`Hook::DoorLeaf`]. Every other element of the ground level is kept as it is.

use std::collections::BTreeMap;

use crate::game::GameOut;
use crate::game::elements::Floor;
use crate::game::ground::{Ground, M_HEADS, M_LIFT};
use crate::game::park::lobby::names::name::ZONE;
use crate::names::{ElementId, ElementKind};
use crate::page::hooks::{DoorLeafHook, Hook};
use crate::run::error::{Result, RunError};
use seoul_core::rows::cframe;

/// Merges `ground`'s rows, lights and signs into `out` (module doc), adding their hooks to `hooks`; gives each ground element
/// the element it went to.
pub fn merge_ground(
    ground: &Ground,
    out: &mut GameOut,
    hooks: &mut BTreeMap<ElementId, Vec<Hook>>,
) -> Result<BTreeMap<ElementId, ElementId>> {
    let mut went = BTreeMap::new();
    for (id, rows) in &ground.out.rows {
        let (target, sub) = if id.kind() == Some(ElementKind::Lobby) {
            let path = ground
                .models
                .get(id)
                .ok_or_else(|| RunError::Value(format!("{id}: a lobby element with no model path")))?;
            let first = path
                .first()
                .ok_or_else(|| RunError::Value(format!("{id}: an empty model path")))?;
            let floor = Floor::from_key(first)
                .ok_or_else(|| RunError::Value(format!("{id}: {first} is no lift stop's floor")))?;
            (floor.slot(id.tower).id()?, path.get(1).copied())
        } else {
            (*id, None)
        };
        let at = out.rows.get(&target).map_or(0, Vec::len);
        let span: Vec<usize> = (at..at + rows.len()).collect();
        match sub {
            Some(M_LIFT) => {
                let zone = rows
                    .iter()
                    .position(|r| r.name == Some(ZONE))
                    .ok_or_else(|| RunError::Value(format!("{id}: a LiftLobby with no {ZONE}")))?;
                hooks.entry(target).or_default().push(Hook::LiftLobby {
                    rows: span,
                    zone: at + zone,
                });
            }
            Some(M_HEADS) => hooks.entry(target).or_default().push(Hook::Heads(span)),
            _ => {}
        }
        for leaf in ground.leaves.iter().filter(|l| l.element == *id) {
            hooks
                .entry(target)
                .or_default()
                .push(Hook::DoorLeaf(Box::new(DoorLeafHook {
                    rows: leaf.rows.iter().map(|r| at + r).collect(),
                    entrance: leaf.entrance.clone(),
                    side: leaf.side,
                    track: leaf.track,
                    open: cframe(&leaf.entrance, leaf.open)?,
                    closed: cframe(&leaf.entrance, leaf.closed)?,
                })));
        }
        if let Some(lights) = ground.out.lights.get(id) {
            let moved = lights.iter().cloned().map(|mut l| {
                l.part += at;
                l
            });
            out.lights.entry(target).or_default().extend(moved);
        }
        if let Some(signs) = ground.out.signs.get(id) {
            let moved = signs.iter().cloned().map(|mut s| {
                s.part += at;
                s
            });
            out.signs.entry(target).or_default().extend(moved);
        }
        out.rows.entry(target).or_default().extend(rows.iter().cloned());
        went.insert(*id, target);
    }
    Ok(went)
}
