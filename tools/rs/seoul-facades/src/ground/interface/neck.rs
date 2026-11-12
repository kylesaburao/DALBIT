//! The drum-side passage (`seoul_towers_lobby_hall.hall_plan`, `seoul_stadium_joint_block.opening`): the collar's
//! opening over the drum span, from the street to the drum's top, and the neck's two glass end walls
//! (`seoul_towers_lobby_design.neck_walls`), from the floor to the passage's head along the joint's end rays.
//!
//! - The bearing is the joint opening's (`_shared`: the mean of its two seam edges' plan angles about the root); the
//!   end rays lie the opening's half-angle either side of it (`end_rays`; the hall holds them to the joint block's).
//! - The opening ([`Passage`]): where each end ray first crosses the collar's outline at grade (`collar_hit`), both on
//!   one edge, and where it enters the shaft's outline at grade. The joint block (the Stadium's rows) fills it over the
//!   neck's roof and the passage runs under it, so it is the band's void as a keep-out, not rows.
//! - Each end wall runs from the ray's far crossing of the seam (`seoul_towers_drum_line.seam_line`) to the opening's
//!   corner on the collar's face, `GLASS_T` thick, its middle `GLASS_T / 2 + SET` off the ray on the side toward the
//!   point where the bearing's ray leaves the seam (`_ray_far`).

use geom::pymath::{dist, radians};
use geom::solid::Prism;
use geom::{Solid, Vec2};
use seoul_core::consts::stadium::DRUM_TOP;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::JointRecord;
use seoul_core::frames::Frames;
use seoul_towers::drum_line::{angle_of, ray_hits, seam_line, wrap};
use seoul_towers::form_query::Form;
use seoul_towers::kit_form::GRADE_Z;

use super::InterfaceKit;
use super::error::{InterfaceError, Result};
use super::plumb::PlumbBox;

/// `seoul_stadium_dims.SLAB_TOP` (`:12`), metres: the street and the audience floor meet at the archive datum, the
/// passage's floor.
pub const SLAB_TOP: f64 = 0.0;
/// `seoul_stadium_dims.CONCOURSE_CLEAR` (`:30`), metres: the concourse hall's clear height, the joint's head
/// (`JOINT_HEAD`, `:48`) and the neck's glass walls' top.
pub const CONCOURSE_CLEAR: f64 = 8.0;
/// `seoul_stadium_joint_block.PARALLEL` (`:86`): a ray and an edge whose cross product is under this are parallel.
pub const PARALLEL: f64 = 1e-12;
/// Halves a length.
const HALF: f64 = 2.0;
/// The two end rays' sides about the bearing, lo then hi (`end_rays`).
const SIDES: [f64; 2] = [-1.0, 1.0];

/// The passage's opening: the collar's face corners and the shaft's on the lo and hi end rays (`Quad`), from `z0` to
/// `z1`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Passage {
    /// The collar's face on the lo ray, then on the hi ray.
    pub face: [Vec2; 2],
    /// The shaft's face on the lo ray, then on the hi ray.
    pub shaft: [Vec2; 2],
    /// The street.
    pub z0: f64,
    /// The drum's top.
    pub z1: f64,
}

impl Passage {
    /// Its plan quad, counter-clockwise (`quad_poly`).
    #[must_use]
    pub fn poly(&self) -> Vec<Vec2> {
        ccw(vec![self.face[0], self.face[1], self.shaft[1], self.shaft[0]])
    }

    /// Its volume.
    pub fn solid(&self) -> Result<Solid> {
        Ok(Solid::Prism(Prism::new(&self.poly(), self.z0, self.z1)?))
    }
}

/// The passage and the neck's glass end walls (lo, then hi).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Neck {
    /// The opening.
    pub passage: Passage,
    /// The end walls.
    pub walls: [PlumbBox; 2],
}

/// `tower`'s neck (module doc) from its placed form, its joint record and the frames.
pub fn neck(
    tower: &'static str,
    frames: &Frames,
    form: &PlacedForm,
    joint: &JointRecord,
    kit: &InterfaceKit,
) -> Result<Neck> {
    let root = frames.root.plan();
    let [e0, e1] = joint.opening.edges;
    let a0 = angle_of(frames, e0);
    let bearing = wrap(a0 + wrap(angle_of(frames, e1) - a0) / HALF);
    let half = joint.opening.half_deg;
    let collar = ccw(one(
        tower,
        "the collar's outline at grade",
        form.collar_outline.clone(),
    )?);
    let grade = Form {
        blocks: form.blocks.clone(),
    }
    .outlines_at(GRADE_Z);
    let base = ccw(one(tower, "the shaft's outline at grade", grade)?);
    let seam = seam_line(frames);
    let far = |deg: f64| -> Result<Vec2> {
        let (_, out) = ray_hits(&seam, root, deg)
            .ok_or_else(|| InterfaceError::input(tower, "the seam line", format!("the ray at {deg} misses it")))?;
        Ok(at(root, deg, out))
    };
    let opening = far(bearing)?;
    let (floor, head) = (frames.z(SLAB_TOP), frames.z(CONCOURSE_CLEAR));
    let mut faces = [Vec2::new(0.0, 0.0); 2];
    let mut shafts = faces;
    let mut edges = [0usize; 2];
    let mut walls = Vec::with_capacity(SIDES.len());
    for (i, side) in SIDES.into_iter().enumerate() {
        let deg = bearing + side * half;
        let (t, k) = collar_hit(tower, &collar, root, deg)?;
        let (enter, _) = ray_hits(&base, root, deg)
            .ok_or_else(|| InterfaceError::input(tower, "the shaft", format!("the ray at {deg} misses it")))?;
        faces[i] = at(root, deg, t);
        shafts[i] = at(root, deg, enter);
        edges[i] = k;
        walls.push(wall(tower, far(deg)?, faces[i], opening, floor, head, kit)?);
    }
    if edges[0] != edges[1] {
        return Err(InterfaceError::input(
            tower,
            "the collar's opening",
            format!("the end rays cross the collar's face on edges {edges:?}, not one edge"),
        ));
    }
    let walls =
        <[PlumbBox; 2]>::try_from(walls).map_err(|_| InterfaceError::input(tower, "the neck's walls", "not two"))?;
    Ok(Neck {
        passage: Passage {
            face: faces,
            shaft: shafts,
            z0: floor,
            z1: frames.z(DRUM_TOP),
        },
        walls,
    })
}

/// One end wall from the seam's edge `e` to the collar's corner `p` (`neck_walls`).
fn wall(
    tower: &'static str,
    e: Vec2,
    p: Vec2,
    opening: Vec2,
    floor: f64,
    head: f64,
    kit: &InterfaceKit,
) -> Result<PlumbBox> {
    let t = (p - e)
        .normalise()
        .map_err(|_| InterfaceError::input(tower, "a neck wall", "its ends coincide"))?;
    let mut n = Vec2::new(-t.y, t.x);
    if n.dot(opening - e) < 0.0 {
        n = -n;
    }
    let mid = e.lerp(p, 1.0 / HALF);
    let off = kit.glass_t / HALF + kit.set;
    let centre = Vec2::new(mid.x + n.x * off, mid.y + n.y * off);
    Ok(PlumbBox::along_dir(centre, t, dist(e, p), kit.glass_t, floor, head))
}

/// `collar_hit(collar, origin, deg)`: the distance along the ray from `origin` at `deg` to where it first crosses the
/// polygon's boundary, and that edge's index.
fn collar_hit(tower: &'static str, collar: &[Vec2], origin: Vec2, deg: f64) -> Result<(f64, usize)> {
    let a = radians(deg);
    let d = Vec2::new(a.cos(), a.sin());
    let n = collar.len();
    let mut best: Option<(f64, usize)> = None;
    for k in 0..n {
        let (p, q) = (collar[k], collar[(k + 1) % n]);
        let e = Vec2::new(q.x - p.x, q.y - p.y);
        let den = d.x * e.y - d.y * e.x;
        if den.abs() < PARALLEL {
            continue;
        }
        let w = Vec2::new(p.x - origin.x, p.y - origin.y);
        let t = (w.x * e.y - w.y * e.x) / den;
        let u = (w.x * d.y - w.y * d.x) / den;
        if t >= 0.0 && (0.0..=1.0).contains(&u) && best.is_none_or(|(bt, _)| t < bt) {
            best = Some((t, k));
        }
    }
    best.ok_or_else(|| InterfaceError::input(tower, "the collar", format!("the ray at {deg} misses it")))
}

/// `_at(root, deg, r)`: the point `r` from `root` at plan `deg`.
fn at(root: Vec2, deg: f64, r: f64) -> Vec2 {
    let a = radians(deg);
    Vec2::new(root.x + r * a.cos(), root.y + r * a.sin())
}

/// The one outline of `list` (`seoul_towers_kit._one`), an error for none or several.
fn one(tower: &'static str, what: &'static str, list: Vec<Vec<Vec2>>) -> Result<Vec<Vec2>> {
    let count = list.len();
    <[Vec<Vec2>; 1]>::try_from(list)
        .map(|[o]| o)
        .map_err(|_| InterfaceError::input(tower, what, format!("{count} outlines, not one")))
}

/// `seoul_towers_layout.ccw`: the polygon counter-clockwise (reversed when its signed area isn't positive).
fn ccw(mut poly: Vec<Vec2>) -> Vec<Vec2> {
    let n = poly.len();
    let twice: f64 = (0..n).map(|k| poly[k].cross(poly[(k + 1) % n])).sum();
    if twice <= 0.0 {
        poly.reverse();
    }
    poly
}
