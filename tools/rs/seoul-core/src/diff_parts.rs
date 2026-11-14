//! A Seoul row as the diff report's part (`plandiff::Part`): the one adapter every Seoul section's diff report shares.
//! The caller names the element (a tower's Model, a Site page key); the part keeps the row's shape, centre, size,
//! angles, finish key and flags as they are.

use geom::{Milli, RowAngles, Vec3};

use crate::rows::{Part, Shape};

/// The diff's shape of a row's shape.
#[must_use]
pub fn shape(s: Shape) -> plandiff::Shape {
    match s {
        Shape::Box => plandiff::Shape::Block,
        Shape::Wedge => plandiff::Shape::Wedge,
        Shape::Cyl => plandiff::Shape::Cylinder,
        Shape::Ball => plandiff::Shape::Ball,
        Shape::Ring => plandiff::Shape::Ring,
    }
}

/// A row's three lattice values as a vector.
#[must_use]
pub fn vec3(m: [Milli; 3]) -> Vec3 {
    Vec3::new(m[0].to_f64(), m[1].to_f64(), m[2].to_f64())
}

/// Row `p` as the diff's part in `element`.
#[must_use]
pub fn part(element: impl Into<String>, p: &Part) -> plandiff::Part {
    let [yaw, pitch, roll] = p.angles.map(Milli::to_f64);
    plandiff::Part::from_row(
        element,
        shape(p.shape),
        vec3(p.centre),
        vec3(p.size),
        RowAngles { yaw, pitch, roll },
        p.finish.as_str(),
        p.flags.as_str(),
    )
}
