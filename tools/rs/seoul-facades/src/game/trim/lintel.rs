//! T10: the edge trim under SKY GATE's lintel, in the lintel's finish: along the underside's front and back edges, in
//! the glass-free strip between the glass under the lintel (which carries the lit ceiling painting) and the opening's
//! head line on that face, [`COURSES`] courses side by side, the outer the deeper. Nothing passes through the glass or
//! hangs under it: each course keeps [`SET`] off the glass's edge and off the head line, sits on the lintel's
//! underside (sunk [`SEAT`] into it) and drops less than the glass is thick, and along the edge it stops [`SET`] short
//! of whatever else stands in its way (the legs, the jambs' lines: `strips::cut`).

use geom::Vec3;

use super::FLAGS;
use super::names::{Item, LINTEL, LINTEL_GLASS, OPENING_LINES};
use super::rows::{AXES, axes, boxes_of, finish_of, sizes, upright};
use super::solids::SEAT;
use crate::game::layers::DetailLayer;
use crate::game::strips::{Axis, Keep, cut};
use crate::game::{DetailInputs, DetailPart};
use crate::lower::limits::{EPS, MIN_THICKNESS};
use crate::lower::row::PartRow;
use crate::lower::solid::cuboid;

/// How far a course keeps off the glass's edge, the head line and anything it stops at, studs.
pub const SET: f64 = 0.5;
/// The courses, outer (by the head line) first: each one's drop below the lintel's underside, studs. A course whose
/// drop is not less than the glass's thickness is not made, so no course hangs below the glass.
pub const COURSES: [f64; 2] = [1.2, 0.6];

/// A row's extent along the unit `dir`.
fn extent(row: &PartRow, dir: Vec3) -> [f64; 2] {
    let (ax, size) = (axes(row), sizes(row));
    let reach: f64 = (0..AXES).map(|k| ax[k].dot(dir).abs() * size[k] / 2.0).sum();
    let mid = row.centre.dot(dir);
    [mid - reach, mid + reach]
}

/// A head line's direction: the opening's line along the top of a face, its longest axis level; `None` for a jamb's.
fn head_axis(line: &PartRow) -> Option<Vec3> {
    let (ax, size) = (axes(line), sizes(line));
    let long = (0..AXES).max_by(|a, b| size[*a].total_cmp(&size[*b]))?;
    (ax[long].z.abs() <= EPS).then_some(ax[long])
}

/// The trim of the inputs' tower.
pub fn lintel(inputs: &DetailInputs<'_>) -> Vec<DetailPart> {
    let mut out = Vec::new();
    let Some(stone) = boxes_of(inputs, LINTEL).first().copied() else {
        return out;
    };
    let Some(finish) = finish_of(inputs, &stone.tag) else {
        return out;
    };
    let heads: Vec<(&PartRow, Vec3)> = boxes_of(inputs, OPENING_LINES)
        .into_iter()
        .filter_map(|line| head_axis(line).map(|along| (line, along)))
        .collect();
    // What a course stops at along its edge: every other row, but the lintel's, the glass and the head lines, which
    // bound a course across its edge by construction.
    let around: Vec<Keep> = inputs
        .fixed
        .iter()
        .filter(|r| !LINTEL.drew(&r.tag) && !LINTEL_GLASS.drew(&r.tag))
        .filter(|r| !(OPENING_LINES.drew(&r.tag) && head_axis(r).is_some()))
        .map(|r| Keep::of_row(r, SET))
        .collect();
    for glass in boxes_of(inputs, LINTEL_GLASS) {
        let Some(up) = upright(&axes(glass)) else {
            continue;
        };
        let thick = sizes(glass)[up];
        let underside = glass.centre.z + thick / 2.0;
        for (head, along) in &heads {
            // Out across the edge, level, from the glass toward this face's head line.
            let d = head.centre - glass.centre;
            let toward = Vec3::new(d.x, d.y, 0.0);
            let Ok(out_dir) = (toward - *along * toward.dot(*along)).normalise() else {
                continue;
            };
            let edge = extent(glass, out_dir)[1] + SET;
            let line = extent(head, out_dir)[0] - SET;
            let wide = (line - edge) / COURSES.len() as f64;
            if wide < MIN_THICKNESS {
                continue;
            }
            let [lo, hi] = extent(glass, *along);
            for (n, drop) in COURSES.iter().enumerate() {
                if *drop >= thick {
                    continue;
                }
                // The outer course lies by the head line, the next one in toward the glass.
                let across = line - wide * (n as f64 + 0.5);
                let mid = glass.centre + *along * ((lo + hi) / 2.0 - glass.centre.dot(*along));
                let at = mid + out_dir * (across - mid.dot(out_dir));
                let centre = Vec3::new(at.x, at.y, underside + (SEAT - drop) / 2.0);
                let course = cuboid(centre, *along, out_dir, [hi - lo, wide, drop + SEAT]);
                for solid in cut(&course, Axis::U, wide, &around, inputs.coplanar.tol) {
                    out.push(DetailPart {
                        at: [Item::Lintel.index(), 0, 0],
                        solid,
                        finish: finish.clone(),
                        tag: stone.tag,
                        layer: DetailLayer::LintelStrip,
                        flags: FLAGS,
                        name: None,
                    });
                }
            }
        }
    }
    out
}
