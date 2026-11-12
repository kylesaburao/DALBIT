//! `roof.trusses.main`'s rule (`seoul_roof.trusses`, `seoul_roof.py:333`): the radial trusses from the archive's
//! chords (`ARCHIVE_CHORD`), grouped by their middles' bearings rounded to whole degrees, each line from the stage's
//! centre through its chords with its centre height and its width and depth over them. The groups keep the order their
//! first chords come in (the archive's id order).

use geom::Vec2;
use geom::pymath::{degrees, dist, py_mod, pyround};
use seoul_core::archive::Object;
use seoul_core::facts::Truss;
use seoul_core::frames::{FULL_TURN, Frames, PlanBeam};

use crate::primaries::error::Result;

/// The bearing of plan point `p` about the root (`_bearing`).
fn bearing(f: &Frames, p: Vec2) -> f64 {
    (p.y - f.root.y).atan2(p.x - f.root.x)
}

/// One truss from its chords (`trusses`' second loop).
fn truss(f: &Frames, chords: &[PlanBeam]) -> Truss {
    let root = Vec2::new(f.root.x, f.root.y);
    let mut z0 = f64::INFINITY;
    let mut z1 = f64::NEG_INFINITY;
    let mut w = f64::NEG_INFINITY;
    let mut far: Option<(f64, Vec2)> = None;
    for c in chords {
        z0 = z0.min(c.start.z.min(c.end.z) - c.height / 2.0);
        z1 = z1.max(c.start.z.max(c.end.z) + c.height / 2.0);
        w = w.max(c.width);
        for p in [c.start.plan(), c.end.plan()] {
            let d = dist(p, root);
            if far.is_none_or(|(b, _)| d > b) {
                far = Some((d, p));
            }
        }
    }
    Truss {
        angle: far.map_or(0.0, |(_, p)| bearing(f, p)),
        z: (z0 + z1) / 2.0,
        w,
        h: z1 - z0,
    }
}

/// The trusses from the chord objects, in the archive's order.
pub fn trusses(f: &Frames, chords: &[Object]) -> Result<Vec<Truss>> {
    let mut groups: Vec<(i64, Vec<PlanBeam>)> = Vec::new();
    for obj in chords {
        let c = f.beam(obj)?;
        let mid = Vec2::new((c.start.x + c.end.x) / 2.0, (c.start.y + c.end.y) / 2.0);
        // A whole number of degrees in [0, 360): the cast is exact.
        #[allow(clippy::cast_possible_truncation)]
        let key = py_mod(pyround(degrees(bearing(f, mid)), 0), FULL_TURN) as i64;
        match groups.iter_mut().find(|(k, _)| *k == key) {
            Some((_, list)) => list.push(c),
            None => groups.push((key, vec![c])),
        }
    }
    Ok(groups.iter().map(|(_, list)| truss(f, list)).collect())
}
