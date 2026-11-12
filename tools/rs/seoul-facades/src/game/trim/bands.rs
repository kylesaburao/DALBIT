//! T8: joint bands on SKY GATE's corner masses and leg ends beside the park and the terraces: level strips of
//! `TowerJoint` across each mass's outer face, one every [`PITCH`] up from [`FROM`] (or the mass's foot) to [`TO`], laid
//! by [`strips`], the one owner of inset strips. A mass's outer face is the one its light line stands on (the show's
//! chamfer line, html line 863): a band runs behind the line, proud of the face by the coplanar set only, which is
//! less than the line stands off it.

use geom::Vec3;

use super::FLAGS;
use super::names::{Item, MASS, MASS_LINE, joint};
use super::rows::{AXES, axes, boxes_of, sizes, upright};
use crate::Result;
use crate::game::strips::{Axis, Face, Host, Lines, StripSpec, strips};
use crate::game::{DetailInputs, DetailPart};
use crate::lower::row::PartRow;

/// The bands' spacing up a mass, studs (the plan's T8: about every 55, about 13 a mass).
pub const PITCH: f64 = 55.0;
/// The lowest height a band may lie at, studs over the street: just under the park's floor.
pub const FROM: f64 = 1690.0;
/// The highest, studs over the street: over the top terrace.
pub const TO: f64 = 2400.0;
/// A band's height on the face, studs: a joint that reads from the park.
pub const WIDTH: f64 = 1.0;
/// How far a band is let into the mass, studs.
pub const SINK: f64 = 0.3;

/// The level direction from `mass` to the nearest of `lines` in plan: out of the mass's outer face.
fn outward(mass: &PartRow, lines: &[&PartRow]) -> Option<Vec3> {
    let level = |r: &PartRow| (r.centre - mass.centre).plan();
    let nearest = lines
        .iter()
        .min_by(|a, b| level(a).length().total_cmp(&level(b).length()))?;
    Some(level(nearest).normalise().ok()?.at_z(0.0))
}

/// The part of `mass` between [`FROM`] and [`TO`] as a strip host with `u` level along its outer face, `v` up and `w`
/// out of that face; `None` when the mass doesn't stand upright, has no light line or lies outside those heights.
fn host(mass: &PartRow, lines: &[&PartRow]) -> Option<Host> {
    let (ax, size) = (axes(mass), sizes(mass));
    let up = upright(&ax)?;
    let out = outward(mass, lines)?;
    // The mass's axis out of its outer face: the level one most along the way to its line.
    let normal = (0..AXES)
        .filter(|k| *k != up)
        .max_by(|a, b| ax[*a].dot(out).abs().total_cmp(&ax[*b].dot(out).abs()))?;
    let run = (0..AXES).find(|k| *k != up && *k != normal)?;
    let w = if ax[normal].dot(out) < 0.0 {
        -ax[normal]
    } else {
        ax[normal]
    };
    let (foot, top) = (mass.centre.z - size[up] / 2.0, mass.centre.z + size[up] / 2.0);
    let (lo, hi) = (foot.max(FROM), top.min(TO));
    (hi > lo).then(|| Host {
        centre: Vec3::new(mass.centre.x, mass.centre.y, (lo + hi) / 2.0),
        axes: [Vec3::Z.cross(w), Vec3::Z, w],
        size: [size[run], hi - lo, size[normal]],
    })
}

/// The joint bands of the inputs' tower; a [`crate::game::strips::StripError`] is the caller's error.
pub fn bands(inputs: &DetailInputs<'_>) -> Result<Vec<DetailPart>> {
    let lines = boxes_of(inputs, MASS_LINE);
    let spec = StripSpec {
        face: Face {
            normal: Axis::W,
            positive: true,
        },
        run: Axis::U,
        lines: Lines::Pitch(PITCH),
        width: WIDTH,
        sink: SINK,
    };
    let mut out = Vec::new();
    let mut hosts = 0;
    for mass in boxes_of(inputs, MASS) {
        let Some(host) = host(mass, &lines) else {
            continue;
        };
        let laid = strips(&host, &spec, inputs.coplanar)?;
        if laid.is_empty() {
            continue;
        }
        out.extend(laid.into_iter().map(|solid| DetailPart {
            at: [Item::Bands.index(), hosts, 0],
            solid,
            finish: joint(),
            tag: mass.tag,
            flags: FLAGS,
            name: None,
        }));
        hosts += 1;
    }
    Ok(out)
}
