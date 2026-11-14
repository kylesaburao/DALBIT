//! The page's parts as Roblox parts ([`made`]), each a solid in the plan with its finish, its flags and its layer:
//!
//! - **a box** is a Block on the frame's axes, **a turned box** a Block on its turned axes (three.js's XYZ Euler, as the
//!   page turns it), each read with its up as the row's up;
//! - **a cylinder** is Roblox's Cylinder along its axis;
//! - **a taper** (a member level on top, its depth running from one end to the other) is a Block, its least depth
//!   deep, over a WedgePart, as the page counts it;
//! - **a ring** lying on a deck is one ring part ([`Shape::Ring`]): the page draws it flat, so the build gives it the
//!   lesser of its radial width and twice its height over the deck as its thickness (the builder's value: it sits on
//!   the deck as drawn, and a ring off the deck, a stool's foot ring, is as thick as it is wide);
//! - **text** makes no part: it is a sign on its plate (`super::marks`).
//!
//! A part the page cuts round what passes through it (a roof post, a brace) is cut round each keep-out it meets
//! ([`super::keep`]): the slab parted into the pieces either side, none entering it.
//!
//! **Flags** (the builder's, which the page does not draw): a ring, a pad light, a lamp, a light line and a paving joint
//! are decor; everything else collides. A flat cushion (lower than it is wide and deep) is a Seat; a stool's leather
//! top collides as a part, its Seat an invisible box in it (`super::marks`), since a Cylinder stood upright turns its
//! up sideways. Lamps and lights cast no shadow.
//!
//! **Layers** (`game::layers`, ranked by [`RANKING`]): five, by finish, the thinnest nearest a shared plane, so the
//! page's fine proud and inset pieces keep their depth and no step is more than a few sets: the joints, light lines and
//! tableware; the metal trim and rails; the glass; the timber and furnishings; the stone, steel and soffits, thick
//! enough to step.

use geom::{Mat3, Vec3};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape as RowShape;

use super::frame::Bay;
use super::keep::{KeepOut, cut};
use super::table::{Axis, Finish, Part, Shape};
use crate::game::RowFlags;
use crate::game::layers::DetailLayer;
use crate::game::park::{DECOR, DECOR_DARK, WALK_FLAGS};
use crate::lower::Placement;
use crate::lower::solid::{Solid, wedge};
use crate::{FacadeError, Result};

/// The bays' ranking of their layers (`game::layers::place_ranked`; module doc).
pub const RANKING: [DetailLayer; 5] = [
    DetailLayer::HallJoint,
    DetailLayer::HallFrame,
    DetailLayer::HallGuard,
    DetailLayer::Fitting,
    DetailLayer::HallDeck,
];
/// A Seat that collides.
const SEAT: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: true,
};
/// Why [`made`] fails on a taper whose run or depths make no wedge.
const NO_WEDGE: &str = "a bay's tapered member makes no wedge";

/// Why [`made`] fails on a ring lying in the deck's own plane, which leaves it no thickness.
const FLAT_RING: &str = "a bay's ring lies in its deck's plane";

/// A taper's point at a distance along its run and a height, on one side of it (`taper`).
type PointAt = fn([f64; 2], f64, f64) -> [f64; 3];

/// The page's axes: x, up and z.
const X: [f64; 3] = [1.0, 0.0, 0.0];
const Y: [f64; 3] = [0.0, 1.0, 0.0];
const Z: [f64; 3] = [0.0, 0.0, 1.0];

/// One Roblox part a page part makes.
#[derive(Clone, Debug, PartialEq)]
pub struct Made {
    /// The page part's index in its bay.
    pub source: usize,
    /// The solid in the plan.
    pub solid: Solid,
    /// A ring's bore, its inner diameter.
    pub bore: Option<f64>,
    /// The finish.
    pub finish: FinishKey,
    /// The flags.
    pub flags: RowFlags,
    /// The layer.
    pub layer: DetailLayer,
}

/// A finish's key: a tower finish's in `Kit.SeoulTowers.Finish`, a house swatch's in `Kit.Palette`.
pub fn finish_key(f: Finish) -> Result<FinishKey> {
    let name = format!("{f:?}");
    let text = if is_tower(f) {
        format!("K:SeoulTowers.{name}")
    } else {
        format!("P:{name}")
    };
    FinishKey::parse(&text).map_err(|_| FacadeError::UnknownKey {
        table: "Finish",
        key: text,
    })
}

/// Whether a finish is one of `Kit.SeoulTowers.Finish`'s.
const fn is_tower(f: Finish) -> bool {
    matches!(
        f,
        Finish::TowerSteel
            | Finish::TowerAccentMetalGust
            | Finish::TowerAccentMetalSkyGate
            | Finish::TowerClearGlass
            | Finish::TowerGuardGlass
            | Finish::TowerConcrete
            | Finish::TowerJoint
            | Finish::TowerOak
            | Finish::TowerSoffit
            | Finish::TowerStone
            | Finish::TowerPave
            | Finish::TowerBronze
            | Finish::TowerRail
            | Finish::TowerLeaf
    )
}

/// A finish's layer (module doc).
pub const fn layer(f: Finish) -> DetailLayer {
    match f {
        Finish::TowerJoint | Finish::Glow | Finish::Ceramic | Finish::SojuGlass => DetailLayer::HallJoint,
        Finish::TowerAccentMetalGust
        | Finish::TowerAccentMetalSkyGate
        | Finish::Brass
        | Finish::Stainless
        | Finish::TowerRail => DetailLayer::HallFrame,
        Finish::TowerClearGlass | Finish::TowerGuardGlass | Finish::Glass => DetailLayer::HallGuard,
        Finish::TowerOak
        | Finish::Walnut
        | Finish::Black
        | Finish::BlackStone
        | Finish::Hood
        | Finish::OatmealLinen
        | Finish::CognacLeather
        | Finish::TowerLeaf => DetailLayer::Fitting,
        Finish::TowerConcrete
        | Finish::TowerStone
        | Finish::TowerPave
        | Finish::TowerSoffit
        | Finish::TowerSteel
        | Finish::TowerBronze => DetailLayer::HallDeck,
    }
}

/// A part's flags (module doc).
fn flags(p: &Part) -> RowFlags {
    let flat = match &p.shape {
        Shape::Box { s, .. } => s[1] < s[0] && s[1] < s[2],
        _ => false,
    };
    if p.lamp || p.pad_light || p.finish == Finish::Glow {
        DECOR_DARK
    } else if matches!(p.shape, Shape::Ring { .. }) || p.finish == Finish::TowerJoint {
        DECOR
    } else if p.finish == Finish::OatmealLinen && flat {
        SEAT
    } else {
        WALK_FLAGS
    }
}

/// How near a seat's back must stand to its cushion's top for the back to be that cushion's (the builder's: the page
/// draws the back's foot on the cushion's top, so any real gap is a different piece).
const BACK_TOUCH: f64 = 0.05;

/// The level direction (the page's) a flat cushion's sitter looks, when the page draws a back on it: an upright
/// oatmeal box of its group standing on its top and over it in plan, its thin side the back's face. The sitter looks
/// away from that back, so a chair faces the way its body does. `None` for a part that is no cushion or has no back.
fn seat_look(parts: &[Part], p: &Part) -> Option<[f64; 3]> {
    let (c, s) = match p.shape {
        Shape::Box { c, s } if p.finish == Finish::OatmealLinen && s[1] < s[0] && s[1] < s[2] => (c, s),
        _ => return None,
    };
    let top = c[1] + s[1] / 2.0;
    parts.iter().find_map(|q| {
        let Shape::Box { c: qc, s: qs } = q.shape else {
            return None;
        };
        let upright = q.finish == Finish::OatmealLinen && q.group == p.group && qs[1] > qs[0].min(qs[2]);
        let on_top = (qc[1] - qs[1] / 2.0 - top).abs() < BACK_TOUCH;
        let over = [0, 2]
            .iter()
            .all(|&k| (qc[k] - c[k]).abs() < (qs[k] + s[k]) / 2.0 - BACK_TOUCH);
        if !(upright && on_top && over) {
            return None;
        }
        let k = if qs[0] < qs[2] { 0 } else { 2 };
        let mut look = [0.0; 3];
        look[k] = if qc[k] > c[k] { -1.0 } else { 1.0 };
        Some(look)
    })
}

/// A box in the page's frame at `c` of sizes `s` (the page's x, up, z) looking along the level `look`: its `u` across
/// the look, its `v` the look (a Seat's sitter faces it) and `w` up.
fn facing(bay: Bay, place: &Placement, c: [f64; 3], s: [f64; 3], look: [f64; 3]) -> Solid {
    let l = v(look);
    let map = |a: Vec3| bay.vector(place, a.to_array());
    let along_x = look[0] != 0.0;
    let (across, deep) = if along_x { (s[2], s[0]) } else { (s[0], s[2]) };
    Solid {
        shape: RowShape::Box,
        centre: bay.point(place, c),
        axes: [map(l.cross(v(Y))), map(l), map(v(Y))],
        size: [across, deep, s[1]],
    }
}

/// A frame of the page: an axis of it as a vector.
fn v(a: [f64; 3]) -> Vec3 {
    Vec3::new(a[0], a[1], a[2])
}

/// A box in the page's frame on axes `x`, `up` and `z` (each the page's direction of that size), read with its up as
/// the row's up: `u` along x, `v` along -z, `w` up.
fn block(bay: Bay, place: &Placement, c: [f64; 3], s: [f64; 3], axes: [Vec3; 3]) -> Solid {
    let [x, up, z] = axes;
    let map = |a: Vec3| bay.vector(place, a.to_array());
    Solid {
        shape: RowShape::Box,
        centre: bay.point(place, c),
        axes: [map(x), map(-z), map(up)],
        size: [s[0], s[2], s[1]],
    }
}

/// A Cylinder (or a ring) along `axis` in the page's frame, `len` long and `d` across.
fn round(bay: Bay, place: &Placement, shape: RowShape, c: [f64; 3], axis: Axis, len: f64, d: f64) -> Solid {
    // u the axis; v, w square to it with u x v = w, in the page's right-handed (x, up, z).
    let (u, w) = match axis {
        Axis::X => (v(X), v(Y)),
        Axis::Y => (v(Y), -v(X)),
        Axis::Z => (v(Z), v(Y)),
    };
    let vv = w.cross(u);
    let map = |a: Vec3| bay.vector(place, a.to_array());
    Solid {
        shape,
        centre: bay.point(place, c),
        axes: [map(u), map(vv), map(w)],
        size: [len, d, d],
    }
}

/// three.js's turn of Euler angles `rot` in the XYZ order: its columns, the turned x, up and z.
fn turned(rot: [f64; 3]) -> [Vec3; 3] {
    let (sa, ca) = rot[0].sin_cos();
    let (sb, cb) = rot[1].sin_cos();
    let (sc, cc) = rot[2].sin_cos();
    let rx = Mat3::from_columns(v(X), Vec3::new(0.0, ca, sa), Vec3::new(0.0, -sa, ca));
    let ry = Mat3::from_columns(Vec3::new(cb, 0.0, -sb), v(Y), Vec3::new(sb, 0.0, cb));
    let rz = Mat3::from_columns(Vec3::new(cc, sc, 0.0), Vec3::new(-sc, cc, 0.0), v(Z));
    let r = rx * ry * rz;
    [r.column(0), r.column(1), r.column(2)]
}

/// A taper's two solids (module doc): the Block, its least depth deep, over the Wedge from the deep end's foot to the
/// shallow end, square across the run from `b[0]` to `b[1]`.
fn taper(
    bay: Bay,
    place: &Placement,
    axis: Axis,
    a: [f64; 2],
    b: [f64; 2],
    y_top: f64,
    d: [f64; 2],
) -> Result<[Solid; 2]> {
    let (lo, hi) = (d[0].min(d[1]), d[0].max(d[1]));
    let (deep, shallow) = if d[0] >= d[1] { (a[0], a[1]) } else { (a[1], a[0]) };
    let (run, width, mid_a, mid_b) = (
        (a[1] - a[0]).abs(),
        b[1] - b[0],
        (a[0] + a[1]) / 2.0,
        (b[0] + b[1]) / 2.0,
    );
    // A point at `s` along the run and height `y`, on the side `b[0]`; the across axis; the Block's centre and sizes.
    let (at, across, c, size): (PointAt, [f64; 3], [f64; 3], [f64; 3]) = match axis {
        Axis::Z => (
            |b, s, y| [b[0], y, s],
            X,
            [mid_b, y_top - lo / 2.0, mid_a],
            [width, lo, run],
        ),
        Axis::X | Axis::Y => (
            |b, s, y| [s, y, b[0]],
            Z,
            [mid_a, y_top - lo / 2.0, mid_b],
            [run, lo, width],
        ),
    };
    let top = block(bay, place, c, size, [v(X), v(Y), v(Z)]);
    let r = bay.point(place, at(b, deep, y_top - lo));
    let p = bay.point(place, at(b, deep, y_top - hi));
    let q = bay.point(place, at(b, shallow, y_top - lo));
    let wedge = wedge(r, p, q, bay.vector(place, across), [0.0, width]).ok_or(FacadeError::SkyCar(NO_WEDGE))?;
    Ok([top, wedge])
}

/// What every part of one bay is made with ([`made`]).
#[derive(Clone, Copy)]
pub struct Making<'a> {
    /// The bay.
    pub bay: Bay,
    /// Its placement.
    pub place: &'a Placement,
    /// The bay's deck top, the page's y, for a ring's thickness.
    pub deck: f64,
    /// Every part of the bay, which a seat's back is looked up in ([`seat_look`]).
    pub parts: &'a [Part],
    /// The thinnest part the bays make: a box drawn thinner is made this thick about its middle (the builder's: the
    /// page draws its fridge door trim 0.01 thick).
    pub min: f64,
}

/// The parts the page part `p` (its index `source`) makes with `at` (its bay, placement, deck and thinnest part,
/// [`Making`]), cut round `keep` when the page cuts it, a joint round what `cover`s it (`super::keep::covers`). Text
/// makes none.
pub fn made(at: &Making<'_>, source: usize, p: &Part, keep: &[KeepOut], cover: &[KeepOut]) -> Result<Vec<Made>> {
    let Making {
        bay,
        place,
        deck,
        parts,
        min,
    } = *at;
    let one = |solid: Solid, bore: Option<f64>| -> Result<Made> {
        Ok(Made {
            source,
            solid,
            bore,
            finish: finish_key(p.finish)?,
            flags: flags(p),
            layer: layer(p.finish),
        })
    };
    let axes = [v(X), v(Y), v(Z)];
    Ok(match &p.shape {
        Shape::Box { c, s } if !cover.is_empty() => cut(*c, *s, cover)
            .into_iter()
            .map(|(c, s)| one(block(bay, place, c, s, axes), None))
            .collect::<Result<Vec<_>>>()?,
        Shape::Box { c, s } if p.cut => cut(*c, *s, keep)
            .into_iter()
            .map(|(c, s)| one(block(bay, place, c, s, axes), None))
            .collect::<Result<Vec<_>>>()?,
        Shape::Box { c, s } => match seat_look(parts, p) {
            Some(look) => vec![one(facing(bay, place, *c, *s, look), None)?],
            None => vec![one(block(bay, place, *c, s.map(|v| v.max(min)), axes), None)?],
        },
        Shape::Turned { c, s, rot } => vec![one(block(bay, place, *c, *s, turned(*rot)), None)?],
        Shape::Cyl { c, d, len, axis } => vec![one(round(bay, place, RowShape::Cyl, *c, *axis, *len, *d), None)?],
        Shape::Taper { axis, a, b, y_top, d } => taper(bay, place, *axis, *a, *b, *y_top, *d)?
            .into_iter()
            .map(|s| one(s, None))
            .collect::<Result<Vec<_>>>()?,
        Shape::Ring { c, ro, ri } => {
            let thick = (ro - ri).min(2.0 * (c[1] - deck).abs());
            if thick <= 0.0 {
                return Err(FacadeError::SkyCar(FLAT_RING));
            }
            let solid = round(bay, place, RowShape::Ring, *c, Axis::Y, thick, 2.0 * ro);
            vec![one(solid, Some(2.0 * ri))?]
        }
        Shape::Text { .. } => Vec::new(),
    })
}
