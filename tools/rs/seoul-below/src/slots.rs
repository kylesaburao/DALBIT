//! A re-placed lift's raft slots (`seoul_below_slots.tower_slot`): the tower's two `RaftSlots` polygons in its
//! gallery's frame, the band from where the gallery enters the footprint to the pieces' far end, and the rect round the
//! pieces (the stair's well and passage, the stair's cut, shaft and landing heads grown by the room wall, the lift's
//! shaft, its lobby grown by the room wall, its passage) and past the passage's end. The footprint isn't on the Below
//! pages, so each extent moves by the lift's pieces' change from the committed polygon's own: extent = the pieces'
//! extent at the place, plus the committed extent less the pieces' extent at the committed place.

use luaupage::{Map, Number, Value};

use crate::error::{Result, page};
use crate::fit::{BOH, Fits, Fitted};
use crate::geo::{P, dirv, grow, project, seg_poly};
use crate::keep::{Gallery, Walls, box_poly, find, gallery, list, point, points, text, tower_name};
use crate::names::{Lift, keys};
use crate::tables::field;

/// The Stairs table.
const STAIRS: &str = "Stairs";
/// A stair's well.
const WELL: &str = "well";
/// A raft slot's tower.
const TOWER: &str = "tower";
/// A raft slot's outline.
const POLY: &str = "poly";
/// A corridor's ends.
const ENDS: [&str; 2] = ["a", "b"];
/// A corridor's width.
const WIDTH: &str = "width";
/// A tower's raft slots: the gallery's band, then the pieces' rect.
const SLOTS: usize = 2;

/// An extent in the gallery's frame: s0, s1, t0, t1.
type Extent = [f64; 4];

/// A polygon's extent in the gallery's frame (`_extent`).
fn extent(g: &Gallery, poly: &[P]) -> Extent {
    poly.iter().map(|&q| project(q, g.o, g.yaw)).fold(
        [f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY],
        |e, (s, t)| [e[0].min(s), e[1].max(s), e[2].min(t), e[3].max(t)],
    )
}

/// The union of extents.
fn union(es: impl IntoIterator<Item = Extent>) -> Extent {
    es.into_iter().fold(
        [f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY],
        |a, e| [a[0].min(e[0]), a[1].max(e[1]), a[2].min(e[2]), a[3].max(e[3])],
    )
}

/// The lift's pieces' extent and its passage's far end (`s_end`) for a fit.
fn lift_part(g: &Gallery, f: &Fitted, walls: &Walls) -> (Extent, f64) {
    let lobby = grow(
        &crate::geo::rect_poly(f.lobby.c, f.lobby.yaw, f.oa, f.lobby.d),
        walls.rwt,
    );
    let pieces = [
        grow(&f.shaft, walls.rwt),
        grow(&f.landing, walls.rwt),
        f.shaft.clone(),
        lobby,
        f.passage.poly.clone(),
    ];
    let s_end = project(f.passage.end, g.o, g.yaw).0 + BOH / f.passage.rate / 2.0 + walls.wt;
    (union(pieces.iter().map(|p| extent(g, p))), s_end)
}

/// The slot rect's extent (s0, s1, t0, t1) from the stair's part and the lift's.
fn slot_extent(stair: (Extent, f64), lift: (Extent, f64), wall_g: f64, wt: f64) -> Extent {
    let e = union([stair.0, lift.0]);
    let s_end = stair.1.max(lift.1);
    [e[0], e[1].max(s_end + wt), e[2].min(-wall_g), e[3].max(wall_g)]
}

/// A committed slot's corners (`_frame_corners`' order: (s0, t0), (s1, t0), (s1, t1), (s0, t1)) each moved by its
/// extents' change: a corner whose extents don't change keeps its committed bits.
fn moved(g: &Gallery, poly: &[P], delta: Extent) -> Result<Vec<P>> {
    if poly.len() != CORNERS.len() {
        return Err(page("a raft slot isn't four corners"));
    }
    let (d, n) = (dirv(g.yaw), dirv(g.yaw + QUARTER));
    Ok(poly
        .iter()
        .zip(CORNERS)
        .map(|(&p, (si, ti))| {
            let (ds, dt) = (delta[si], delta[ti]);
            (p.0 + ds * d.0 + dt * n.0, p.1 + ds * d.1 + dt * n.1)
        })
        .collect())
}

/// Each corner's extents in `_frame_corners`' order, as indices into an [`Extent`].
const CORNERS: [(usize, usize); 4] = [(0, 2), (1, 2), (1, 3), (0, 3)];
/// A quarter turn, degrees.
const QUARTER: f64 = 90.0;

/// A polygon as a page value of lattice rows.
fn poly_value(poly: &[P]) -> Result<Value> {
    poly.iter()
        .map(|&(x, y)| {
            let m = |v: f64| {
                geom::Milli::from_f64(v)
                    .map(Number::Lattice)
                    .map_err(|e| page(format!("a slot corner off the lattice: {e}")))
            };
            Ok(vec![m(x)?, m(y)?])
        })
        .collect::<Result<Vec<_>>>()
        .map(Value::Rows)
}

/// Rewrites lift `l`'s tower's raft slots in the section for the move `fits` (module doc).
pub fn apply(section: &mut Map, l: &Lift, fits: &Fits, walls: &Walls) -> Result<()> {
    let g = gallery(section, l, walls)?;
    let wall_g = g.width / 2.0 + walls.wt;
    let mut stair_pieces = vec![grow(
        &points(find(section, keys::HEADS, field::NAME, &l.stair())?.get(field::POINTS))?,
        walls.rwt,
    )];
    let st = find(section, STAIRS, field::NAME, &l.stair())?;
    match st.get(WELL) {
        Some(Value::List(items)) => {
            for w in items.iter().filter_map(Value::as_map) {
                stair_pieces.push(box_poly(w)?);
            }
        }
        Some(Value::Map(w)) => stair_pieces.push(box_poly(w)?),
        _ => {}
    }
    let sp = find(section, keys::CORRIDORS, field::NAME, &l.stair_passage())?;
    let walled = grow(
        &seg_poly(
            point(sp.get(ENDS[0]))?,
            point(sp.get(ENDS[1]))?,
            crate::keep::num(sp, WIDTH)?,
        ),
        walls.wt,
    );
    let stair_end = extent(&g, &walled)[1];
    stair_pieces.push(walled);
    let stair = (union(stair_pieces.iter().map(|p| extent(&g, p))), stair_end);
    let was = slot_extent(stair, lift_part(&g, &fits.was, walls), wall_g, walls.wt);
    let now = slot_extent(stair, lift_part(&g, &fits.at, walls), wall_g, walls.wt);
    let own = tower_name(section, l)?.to_owned();
    let slots: Vec<usize> = list(section, keys::RAFT_SLOTS)?
        .iter()
        .enumerate()
        .filter(|(_, m)| text(m, TOWER) == Some(own.as_str()))
        .map(|(i, _)| i)
        .collect();
    let [band, rect] = slots.as_slice() else {
        return Err(page(format!("{own} hasn't {SLOTS} raft slots")));
    };
    let Some(Value::List(items)) = section.get_mut(keys::RAFT_SLOTS) else {
        return Err(page("no RaftSlots"));
    };
    for (i, keep_s0_t) in [(*band, true), (*rect, false)] {
        let slot = items
            .get_mut(i)
            .and_then(|v| match v {
                Value::Map(m) => Some(m),
                _ => None,
            })
            .ok_or_else(|| page("a raft slot isn't a record"))?;
        let committed = points(slot.get(POLY))?;
        let delta: Extent = if keep_s0_t {
            [0.0, now[1] - was[1], 0.0, 0.0]
        } else {
            [now[0] - was[0], now[1] - was[1], now[2] - was[2], now[3] - was[3]]
        };
        *slot.get_mut(POLY).ok_or_else(|| page("a raft slot with no poly"))? =
            poly_value(&moved(&g, &committed, delta)?)?;
    }
    Ok(())
}
