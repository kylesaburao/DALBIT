//! The park's runtime hooks laid on a tower's game rows (brief 67, `docs/detail-notes/67/sky-garden-move.md` section 4),
//! when the run has the park's plan (`RunInputs::park`):
//!
//! - [`tablet_place`], after the detail pass: the jeongja's tea table (the study's centre block, its one lowered row,
//!   in its cushions' `garden_fit` element by `game::elements::ElementMap`'s tea-table override) named [`TEA_TABLE`],
//!   and a [`Hook::TabletPlace`] on its element: the place's foot on the table's top at the tablet's side, its centre
//!   `TabletInset` in from that edge and turned as that side's sitter faces (across the table, as the old garden turned
//!   it), its seats the four cushion Seats ([`TEA_CUSHIONS`]), rows of the table's own element;
//! - [`glow`], on the painting's rows before they merge: the seams named [`SEAM_ROLE`], the spill carriers (with the
//!   park page's points) added to the first block's element, and a [`Hook::SkyGlow`] on every painting element, its
//!   home that first block's element.

use std::collections::BTreeMap;

use geom::{Frame, RowAngles, Vec3};
use seoul_core::rows::cframe;

use crate::game::ceiling::glow::{SpillInput, spill_carriers};
use crate::game::ceiling::{SEAM_LAYER, SEAM_ROLE};
use crate::game::garden_fit::TEA_CUSHIONS;
use crate::game::park::jeongja::{Frame as Jeongja, TEA_TABLE};
use crate::game::{GameOut, GameRow};
use crate::lower::Placement;
use crate::names::{ElementId, ElementPart};
use crate::page::hooks::{Hook, SeatRow, SkyGlowHook, TabletPlaceHook};
use crate::run::error::{Result, RunError};
use crate::run::park_runtime::{Spill, SpillValues, TabletValues};
use crate::study::Tower;
use crate::study::park::plan_direction;

/// The jeongja's tablet place on `out` (module doc): names the tea table's row and returns its element's hook; `None`
/// when `t` has no jeongja. A cushion name that isn't on exactly one row, cushions in more than one element, or no
/// row of the centre block in theirs is an error: a tablet place's seats are rows of its own element.
pub fn tablet_place(
    t: &Tower,
    place: &Placement,
    out: &mut GameOut,
    values: &TabletValues,
) -> Result<Option<(ElementId, Hook)>> {
    let Some(jeongja) = Jeongja::of(t) else {
        return Ok(None);
    };
    let mut element = None;
    let mut seats = Vec::with_capacity(TEA_CUSHIONS.len());
    for name in TEA_CUSHIONS {
        let found = rows_where(out, |r| r.name == Some(name));
        let [(at, row)] = found.as_slice() else {
            return Err(RunError::Value(format!("{name} is on {} rows, not one", found.len())));
        };
        if *element.get_or_insert(*at) != *at {
            return Err(RunError::Value(format!(
                "{name} is in {at}, not in the other cushions' element: a tablet place's seats are rows of its own \
                 element"
            )));
        }
        seats.push(SeatRow { row: *row, name });
    }
    let element = element.ok_or_else(|| RunError::Value("the jeongja has no cushions".to_owned()))?;
    // The lowered block is its element's first row of the block: the lowering's rows come first in every element
    // (`GameOut::merge` appends), before the tea set the detail pass hosts on the block.
    let (table, row) = out
        .rows
        .get_mut(&element)
        .and_then(|rows| {
            rows.iter_mut()
                .enumerate()
                .find(|(_, r)| r.part.tag == jeongja.block.tag)
        })
        .ok_or_else(|| RunError::Value(format!("{element}: the cushions' element holds no tea table")))?;
    row.name = Some(TEA_TABLE);
    let [dx, dz] = plan_direction(values.side);
    let out_dir = place.vector([dx, 0.0, dz]);
    let offset = foot_offset(row, out_dir, values.inset)?;
    let hook = TabletPlaceHook {
        table,
        offset: cframe("tablet_place", offset)?,
        place: values.place.clone(),
        key: values.key.clone(),
        title: values.title.clone(),
        tablet: true,
        seats,
    };
    Ok(Some((element, Hook::TabletPlace(Box::new(hook)))))
}

/// The tablet's foot relative to the table row `table`, {x, y, z, yaw, pitch, roll} in its plan axes: on its top face,
/// toward `out` (a horizontal plan direction) by the table's half extent that way less `inset`, its look across the
/// table (against `out`).
pub fn foot_offset(table: &GameRow, out: Vec3, inset: f64) -> Result<[f64; 6]> {
    let p = &table.part;
    let [yaw, pitch, roll] = p.angles;
    let frame = Frame::from_row(p.centre, RowAngles { yaw, pitch, roll });
    let out = Vec3::new(out.x, out.y, 0.0)
        .normalise()
        .map_err(|_| RunError::Value("the tablet's side has no ground direction".to_owned()))?;
    let [u, v, w] = frame.axes();
    let half = out.dot(u).abs() * p.size.x / 2.0 + out.dot(v).abs() * p.size.y / 2.0;
    let top = frame.point_to_world(Vec3::new(0.0, 0.0, p.size.z / 2.0));
    let at = top + out * (half - inset);
    // The look is the frame's v (Roblox's -Z): against `out`, so its x axis is v turned a quarter clockwise.
    let look = -out;
    let foot = Frame::from_axes(at, Vec3::new(look.y, -look.x, 0.0), w)
        .map_err(|_| RunError::Value("the tea table's top isn't level enough for the tablet".to_owned()))?;
    let rel = frame.inverse().compose(&foot);
    let a = rel.row_angles();
    Ok([rel.position.x, rel.position.y, rel.position.z, a.yaw, a.pitch, a.roll])
}

/// The painting's glow on its rows `painting` (module doc): names the seams, adds the carriers at `spill`'s points, and
/// returns each painting element's hook, its rows counted from `first(id)` (the rows its element holds before
/// the painting's merge). No painting element is an error.
pub fn glow(
    painting: &mut GameOut,
    spill: (&Spill, &SpillValues),
    first: &dyn Fn(&ElementId) -> usize,
) -> Result<Vec<(ElementId, Hook)>> {
    let layer = |id: &ElementId| match id.part {
        ElementPart::Element { t, .. } => Some(t),
        _ => None,
    };
    let home = *painting
        .rows
        .keys()
        .filter(|id| layer(id).is_some_and(|t| t != SEAM_LAYER))
        .min()
        .ok_or_else(|| RunError::Value("the painting has no block".to_owned()))?;
    let tiles: usize = painting
        .rows
        .iter()
        .filter(|(id, _)| layer(id).is_some_and(|t| t != SEAM_LAYER))
        .map(|(_, rows)| rows.len())
        .sum();
    for (id, rows) in &mut painting.rows {
        if layer(id) == Some(SEAM_LAYER) {
            for r in rows.iter_mut() {
                r.name = Some(SEAM_ROLE);
            }
        }
    }
    let (s, v) = spill;
    let under = painting
        .rows
        .values()
        .flatten()
        .map(|r| r.part.centre.z - r.part.size.z / 2.0)
        .fold(f64::INFINITY, f64::min);
    let input = SpillInput {
        frame: &s.frame,
        points: &s.points,
        range: v.range,
        reach: v.reach,
        under,
    };
    let at = painting.rows.get(&home).map_or(0, Vec::len);
    let (rows, lights) = spill_carriers(&input, at, tiles)?;
    let carriers: Vec<usize> = (at..at + rows.len()).collect();
    painting.rows.entry(home).or_default().extend(rows);
    painting.lights.entry(home).or_default().extend(lights);
    let mut hooks = Vec::new();
    for (id, rows) in &painting.rows {
        let from = first(id);
        let own: &[usize] = if *id == home { &carriers } else { &[] };
        hooks.push((
            *id,
            Hook::SkyGlow(Box::new(SkyGlowHook {
                home,
                tagged: (from..from + rows.len()).collect(),
                carriers: own.iter().map(|i| from + i).collect(),
            })),
        ));
    }
    Ok(hooks)
}

/// Every (element, row) of `out` whose row passes `keep`, in element order.
fn rows_where(out: &GameOut, keep: impl Fn(&GameRow) -> bool) -> Vec<(ElementId, usize)> {
    let mut found = Vec::new();
    for (id, rows) in &out.rows {
        found.extend(rows.iter().enumerate().filter(|(_, r)| keep(r)).map(|(i, _)| (*id, i)));
    }
    found
}

/// The hooks of `pairs` added to `hooks`.
pub fn add(hooks: &mut BTreeMap<ElementId, Vec<Hook>>, pairs: impl IntoIterator<Item = (ElementId, Hook)>) {
    for (id, hook) in pairs {
        hooks.entry(id).or_default().push(hook);
    }
}
