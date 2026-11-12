//! Today's `LiftLobby` model, ported from `studio/context/seoul_towers_lift.py` (`lift_layout`, `_lift_walls`,
//! `door_leaves`, `_lift_hall`, `_shafts` and `lifts_row`) in the hall's local frame: the lift wall with its door
//! openings, leaves and seams, head infills and sills, the hall's returns, ceiling, zone, cladding, slot ceiling and door
//! spots, and the shaft enclosure; the shaft's pit and the front over the hall ceiling are built only when the shafts'
//! base and top leave them room: the pit where the caller asks for one under a bank's lowest stop (its shafts' walls
//! reaching that much deeper, as `lift_lobby`'s `z_base` gives them), the front never at `lift_lobby`'s default top
//! (used here). Part names are
//! `seoul_towers_layout.py`'s, the finishes its `FIN_` keys, the flags its `S`, `D` and `DN`.

use seoul_core::rows::names::LIGHT_KIT;

use super::layout::{Layout, stop};
use super::names::{Fins, name};
use super::{LiftStop, Out};
use crate::Result;
use crate::game::GameLight;
use crate::game::park::{DECOR, DECOR_DARK, DOOR, LobbyValues, STRUCTURE};
use crate::lower::limits::EPS;

/// The door spots' Kit.Light kind and face (`LIGHT_DOOR_SPOT`, `DOWN_FACE`).
const SPOT_KIND: &str = "LiftDoorSpot";
const SPOT_FACE: &str = "Bottom";

/// The `LiftLobby` model of layout `lay` at the floor `z` (plan z) into `out`, in its frame (unturned: the caller turns
/// the rows, [`Out::turn_from`]), and its stop. `pit` is how deep the shafts' pit slab lies under the parked car's
/// floor slab (a bank's lowest stop, whose shafts nothing else floors), its shafts' walls reaching its foot; 0 builds
/// none.
pub fn build(out: &mut Out, lay: &Layout, v: &LobbyValues, z: f64, pit: f64) -> Result<LiftStop> {
    let f = Fins::new()?;
    let z_base = z - v.car_slab;
    let z_top = z + v.lobby_h + v.car_slab;
    walls(out, lay, v, &f, z, z_base);
    hall(out, lay, v, &f, z);
    shafts(out, lay, v, &f, z, z_base - pit, z_top);
    Ok(stop(out, lay, v, z))
}

/// `_lift_walls` and `door_leaves`.
fn walls(out: &mut Out, lay: &Layout, v: &LobbyValues, f: &Fins, z: f64, z_base: f64) {
    let zt = z + v.lobby_h;
    let wall = [lay.u_back, lay.uf];
    let mut edges = vec![lay.v0];
    edges.extend(lay.doors.iter().flatten());
    edges.push(lay.v1);
    for &pier in edges.as_chunks::<2>().0 {
        out.add(
            wall,
            pier,
            [z_base, zt],
            f.blackstone.clone(),
            STRUCTURE,
            Some(name::WALL),
        );
    }
    for &door in &lay.doors {
        out.add(
            wall,
            door,
            [z + v.door_h, zt],
            f.blackstone.clone(),
            STRUCTURE,
            Some(name::WALL),
        );
        let infill = [z + v.lift_door_h, z + v.door_h];
        out.add(wall, door, infill, f.blackstone.clone(), STRUCTURE, Some(name::INFILL));
        sill_and_leaves(out, wall, door, [z_base, z], v, f);
    }
    for ret in [[lay.vb0, lay.v0], [lay.v1, lay.vb1]] {
        let y = [z, zt + v.car_slab];
        out.add(
            [lay.uf, lay.um],
            ret,
            y,
            f.concrete.clone(),
            STRUCTURE,
            Some(name::WALL),
        );
    }
}

/// A lift landing's door in a wall across `wall` (u) at `door` (v), its floor from `z[0]` to `z[1]` (its top): the
/// stainless sill under the door through the wall's depth from the floor's foot to its top, and `door_leaves`' two
/// leaves ([`name::DOOR`], Kit.Lifts.DoorName, colliding) LEAF_T thick about the wall's middle, door high, the first
/// stopping a seam short of the door's middle, and the [`name::SEAM`] strip in that gap (Kit.Lifts.Seam's, decor): the
/// parts a tower bank's landing (`LiftBanks.tagLandings`) finds by name and slides. Into `out`, in its frame.
pub fn landing_door(out: &mut Out, wall: [f64; 2], door: [f64; 2], z: [f64; 2], v: &LobbyValues) -> Result<()> {
    sill_and_leaves(out, wall, door, z, v, &Fins::new()?);
    Ok(())
}

/// [`landing_door`] with the finishes `f`.
fn sill_and_leaves(out: &mut Out, wall: [f64; 2], door: [f64; 2], [z_base, z]: [f64; 2], v: &LobbyValues, f: &Fins) {
    out.add(
        wall,
        door,
        [z_base, z],
        f.stainless.clone(),
        STRUCTURE,
        Some(name::SILL),
    );
    let mid_u = (wall[0] + wall[1]) / 2.0;
    let [a0, a1] = door;
    let mid = (a0 + a1) / 2.0;
    let leaf = [mid_u - v.leaf_t / 2.0, mid_u + v.leaf_t / 2.0];
    for side in [[a0, mid - v.seam_w], [mid, a1]] {
        out.add(
            leaf,
            side,
            [z, z + v.lift_door_h],
            f.lift_door.clone(),
            DOOR,
            Some(name::DOOR),
        );
    }
    let c = v.leaf_t / 2.0 - v.recess;
    let seam = [mid - v.seam_w, mid];
    out.add(
        [mid_u - c, mid_u + c],
        seam,
        [z, z + v.lift_door_h],
        f.hood.clone(),
        DECOR,
        Some(name::SEAM),
    );
}

/// `_lift_hall`: the ceiling, the zone, the cladding, the slot ceiling and the door spots with their lights.
fn hall(out: &mut Out, lay: &Layout, v: &LobbyValues, f: &Fins, z: f64) {
    let zt = z + v.lobby_h;
    let (uf, um, v0, v1) = (lay.uf, lay.um, lay.v0, lay.v1);
    let whole = [lay.u_back, um];
    out.add(
        whole,
        [v0, v1],
        [zt, zt + v.car_slab],
        f.blackstone.clone(),
        STRUCTURE,
        Some(name::CEILING),
    );
    out.add(
        whole,
        [v0, v1],
        [z, zt],
        f.invisible.clone(),
        DECOR_DARK,
        Some(name::ZONE),
    );
    for side in [[v0, v0 + v.panel_d], [v1 - v.panel_d, v1]] {
        let low = [z, z + v.wainscot_h];
        out.add(
            [uf, um],
            side,
            low,
            f.blackstone.clone(),
            STRUCTURE,
            Some(name::WAINSCOT),
        );
        out.add(
            [uf, um],
            side,
            [z + v.wainscot_h, zt],
            f.walnut.clone(),
            STRUCTURE,
            Some(name::PANEL),
        );
    }
    let zc0 = zt - v.car_slab;
    let across = [v0 + v.panel_d, v1 - v.panel_d];
    let step = (um - uf) / (v.glow_slots as f64 + 1.0);
    let half = v.downlight / 2.0;
    let mut cuts = vec![uf];
    for i in 1..=v.glow_slots {
        let c = uf + i as f64 * step;
        cuts.extend([c - half, c + half]);
        let slot = [zc0 + v.recess, zt];
        out.add(
            [c - half, c + half],
            across,
            slot,
            f.glow.clone(),
            DECOR_DARK,
            Some(name::SLOT),
        );
    }
    cuts.push(um);
    for &u in cuts.as_chunks::<2>().0 {
        out.add(
            u,
            across,
            [zc0, zt],
            f.walnut.clone(),
            STRUCTURE,
            Some(name::HALL_CEILING),
        );
    }
    for door in &lay.doors {
        let mid = (door[0] + door[1]) / 2.0;
        let u = uf + v.lift_door / 2.0;
        let spot = out.add(
            [u - half, u + half],
            [mid - half, mid + half],
            [zc0 - v.set, zc0],
            f.stainless.clone(),
            DECOR_DARK,
            Some(name::SPOT),
        );
        let at = out.rows[spot].part.centre;
        out.lights.push(GameLight {
            class: format!("{LIGHT_KIT}{SPOT_KIND}"),
            part: spot,
            face: SPOT_FACE.to_owned(),
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: String::new(),
            shadows: true,
            enabled: true,
            at,
        });
    }
}

/// `_shafts`: the back wall, the end walls, the dividers, the fill past the bank, and the pit and the front over the
/// hall when there is room for them.
fn shafts(out: &mut Out, lay: &Layout, v: &LobbyValues, f: &Fins, z: f64, z_base: f64, z_top: f64) {
    let (us, ub) = (lay.u_shaft, lay.u_back);
    let full = [z_base, z_top];
    let mut parts: Vec<([f64; 2], [f64; 2], [f64; 2])> = vec![([lay.ub, us], [lay.vb0, lay.vb1], full)];
    for end in [[lay.vb0, lay.v0], [lay.v1, lay.vb1]] {
        parts.push(([us, lay.uf], end, full));
    }
    for pair in lay.shafts.windows(2) {
        parts.push(([us, ub], [pair[0][1], pair[1][0]], full));
    }
    let bank_end = lay.v0 + lay.bank;
    if lay.v1 - bank_end > EPS {
        parts.push(([us, ub], [bank_end, lay.v1], full));
    }
    if z - v.car_slab - z_base > EPS {
        parts.push(([us, ub], [lay.v0, bank_end], [z_base, z - v.car_slab]));
    }
    let z_over = z + v.lobby_h + v.car_slab;
    if z_top - z_over > EPS {
        parts.push(([ub, lay.uf], [lay.v0, lay.v1], [z_over, z_top]));
    }
    for (u, w, y) in parts {
        out.add(u, w, y, f.concrete.clone(), STRUCTURE, Some(name::SHAFT));
    }
}
