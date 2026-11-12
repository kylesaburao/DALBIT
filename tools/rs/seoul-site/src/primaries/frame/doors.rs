//! A service head's door and eaves against the other owners (`seoul_landscape_base.py:540-643`): a face's outward
//! direction and wall side ([`face_out`], [`face_side`]), the door's point, gap, rect and span check ([`door_point`],
//! [`door_gap`], [`face_range`], [`door_rect`], [`span_blocker`], [`head_door_point`]), the roof's overhang
//! ([`eave_strip`]) and the door's face ([`door_face`]): Below's when its door keeps a joint off every owner, else the
//! walled face nearest the yard that does, in that candidate order (design section 5, `fit_head`). The fills (S6)
//! import these.

use geom::Vec2;
use poly::convex::overlap;
use poly::locate::in_poly;

use crate::consts::base::{D_DOOR, D_FRAME, D_WALL};
use crate::facts::{Face, Head, HeadFit, PlanRect};
use crate::primaries::view::{Owner, OwnerKind, closed, poly_center, rect_poly};

/// `FACE_DEFAULT` (`seoul_landscape_base.py:431`): a head's door face when Below gives none.
pub const FACE_DEFAULT: Face = Face::W;

/// The faces in `FACE_SIDE`'s numbering (`seoul_landscape_base.py:552`): side 0 west, 1 south, 2 east, 3 north, as
/// `Site.closed` numbers a box's sides.
pub const FACE_SIDES: [Face; 4] = [Face::W, Face::S, Face::E, Face::N];

/// `FACE_SIDE[face]` (`seoul_landscape_base.py:552`): a door's face to its wall side.
#[must_use]
pub fn face_side(face: Face) -> u8 {
    match face {
        Face::W => 0,
        Face::S => 1,
        Face::E => 2,
        Face::N => 3,
    }
}

/// `FACE_OUT[face]` (`seoul_landscape_base.py:540`): a face's outward direction in plan.
#[must_use]
pub fn face_out(face: Face) -> Vec2 {
    match face {
        Face::W => Vec2::new(-1.0, 0.0),
        Face::S => Vec2::new(0.0, -1.0),
        Face::E => Vec2::new(1.0, 0.0),
        Face::N => Vec2::new(0.0, 1.0),
    }
}

/// Whether the face runs along plan y (a W or E face): its extent is in plan y, else plan x.
#[must_use]
pub fn along_y(face: Face) -> bool {
    matches!(face, Face::W | Face::E)
}

/// The point `out` past the middle of the box's face (`door_point`).
#[must_use]
pub fn door_point(b: &PlanRect, face: Face, out: f64) -> Vec2 {
    let [x0, y0, x1, y1] = *b;
    let d = face_out(face);
    let cx = if d.x > 0.0 {
        x1 + out
    } else if d.x < 0.0 {
        x0 - out
    } else {
        (x0 + x1) / 2.0
    };
    let cy = if d.y > 0.0 {
        y1 + out
    } else if d.y < 0.0 {
        y0 - out
    } else {
        (y0 + y1) / 2.0
    };
    Vec2::new(cx, cy)
}

/// The roof's overhang past the box on `side` (`FACE_SIDE`'s numbering), a wall's thickness out, along the opening
/// (`eave_strip`); `None` for a side past 3.
#[must_use]
pub fn eave_strip(b: &PlanRect, opening: &PlanRect, side: u8) -> Option<PlanRect> {
    let [x0, y0, x1, y1] = *b;
    let [ox0, oy0, ox1, oy1] = *opening;
    let t = D_WALL;
    match side {
        0 => Some([x0 - t, oy0, x0, oy1]),
        1 => Some([ox0, y0 - t, ox1, y0]),
        2 => Some([x1, oy0, x1 + t, oy1]),
        3 => Some([ox0, y1, ox1, y1 + t]),
        _ => None,
    }
}

/// The opening's extent along the face, plan y on W or E, plan x on S or N (`face_range`).
#[must_use]
pub fn face_range(opening: &PlanRect, face: Face) -> [f64; 2] {
    let [ox0, oy0, ox1, oy1] = *opening;
    if along_y(face) { [oy0, oy1] } else { [ox0, ox1] }
}

/// A head's door along its face: `span` when given, else `D["door"]` wide centred on the opening (`door_gap`).
#[must_use]
pub fn door_gap(opening: &PlanRect, face: Face, span: Option<[f64; 2]>) -> [f64; 2] {
    if let Some(s) = span {
        return s;
    }
    let [lo, hi] = face_range(opening, face);
    [(lo + hi - D_DOOR) / 2.0, (lo + hi + D_DOOR) / 2.0]
}

/// A head's door on `face` through its wall, from the opening out over the kerb round the head (`D["frame"]` past the
/// head's box), on its gap ([`door_gap`]) (`door_rect`).
#[must_use]
pub fn door_rect(b: &PlanRect, opening: &PlanRect, face: Face, span: Option<[f64; 2]>) -> PlanRect {
    let [x0, y0, x1, y1] = *b;
    let [ox0, oy0, ox1, oy1] = *opening;
    let f = D_FRAME;
    let [a, c] = door_gap(opening, face, span);
    match face {
        Face::W => [x0 - f, a, ox0, c],
        Face::S => [a, y0 - f, c, oy0],
        Face::E => [ox1, a, x1 + f, c],
        Face::N => [a, oy1, c, y1 + f],
    }
}

/// The point `out` past the middle of a head's door: [`door_point`] on its face, at its span's middle when it has one
/// (`head_door_point`).
#[must_use]
pub fn head_door_point(b: &PlanRect, face: Face, span: Option<[f64; 2]>, out: f64) -> Vec2 {
    let p = door_point(b, face, out);
    match span {
        None => p,
        Some([a, c]) => {
            let m = (a + c) / 2.0;
            if along_y(face) {
                Vec2::new(p.x, m)
            } else {
                Vec2::new(m, p.y)
            }
        }
    }
}

/// The first owner a rect comes within `joint` of, in the owners' order.
fn first_hit(rect: &PlanRect, keep_off: &[Owner], joint: f64) -> Option<OwnerKind> {
    let r = rect_poly(rect);
    keep_off
        .iter()
        .find(|o| overlap(&r, &o.poly, joint))
        .map(|o| o.kind.clone())
}

/// Why a door can't stand on its span (`span_blocker`).
#[derive(Clone, Debug, PartialEq)]
pub enum SpanBlock {
    /// The face has no wall.
    NoWall,
    /// The span runs past the opening's side (lo, hi).
    PastSide([f64; 2]),
    /// The door meets an owner.
    Meets(OwnerKind),
}

/// Why the head's door can't stand on `span` on `face`, or `None` when it can: the face is walled, the span lies
/// along the opening's side, and its [`door_rect`] keeps a joint off every owner in `keep_off` (`span_blocker`).
#[must_use]
pub fn span_blocker(
    b: &PlanRect,
    opening: &PlanRect,
    walls: &[u8],
    face: Face,
    span: [f64; 2],
    keep_off: &[Owner],
    joint: f64,
) -> Option<SpanBlock> {
    if !walls.contains(&face_side(face)) {
        return Some(SpanBlock::NoWall);
    }
    let [lo, hi] = face_range(opening, face);
    if span[0] < lo || span[1] > hi {
        return Some(SpanBlock::PastSide([lo, hi]));
    }
    first_hit(&door_rect(b, opening, face, Some(span)), keep_off, joint).map(SpanBlock::Meets)
}

/// The face a head's door opens on, and the owner that sent it off `given` (`door_face`): `given` when its centred
/// [`door_rect`] keeps a joint off every owner in `keep_off`, else the first walled side (`walls`, [`face_side`]'s
/// numbering) whose door does, the one facing `toward` (the yard's middle) most first; the face is `None` when none
/// does.
#[must_use]
pub fn door_face(
    b: &PlanRect,
    opening: &PlanRect,
    walls: &[u8],
    given: Face,
    keep_off: &[Owner],
    toward: Vec2,
    joint: f64,
) -> (Option<Face>, Option<OwnerKind>) {
    let centre = Vec2::new((opening[0] + opening[2]) / 2.0, (opening[1] + opening[3]) / 2.0);
    let to = Vec2::new(toward.x - centre.x, toward.y - centre.y);
    let mut others: Vec<Face> = FACE_SIDES
        .into_iter()
        .filter(|&f| f != given && walls.contains(&face_side(f)))
        .collect();
    // Python's sort is stable on the key -(out . to); `sort_by` is stable too.
    others.sort_by(|a, c| {
        let ka = -(face_out(*a).x * to.x + face_out(*a).y * to.y);
        let kc = -(face_out(*c).x * to.x + face_out(*c).y * to.y);
        ka.total_cmp(&kc)
    });
    let mut blocker = None;
    for face in std::iter::once(given).chain(others) {
        match first_hit(&door_rect(b, opening, face, None), keep_off, joint) {
            None => return (Some(face), blocker),
            Some(hit) if face == given => blocker = Some(hit),
            Some(_) => {}
        }
    }
    (None, blocker)
}

/// A head's eaves and door against the owners (`Site.fit_head`, `seoul_landscape_base.py:327`): the roof overhangs a
/// walled side no owner closes ([`crate::primaries::view::closed`] on `solids`, the footprints' parts and the columns)
/// and whose [`eave_strip`] meets none of `owners` but those over the opening; the door stands on Below's `span` on
/// `given` when [`span_blocker`] finds nothing, else centred by [`door_face`] toward the yard's middle `toward`, its face
/// `None` (a recorded give-up) when no walled face clears the owners.
#[must_use]
pub fn fit_head(
    head: &Head,
    given: Face,
    span: Option<[f64; 2]>,
    owners: &[Owner],
    solids: &[Vec<Vec2>],
    toward: Vec2,
    joint: f64,
) -> HeadFit {
    let over = rect_poly(&head.opening);
    let keep_off: Vec<Owner> = owners
        .iter()
        .filter(|o| !in_poly(poly_center(&o.poly), &over))
        .cloned()
        .collect();
    let eaves = head
        .walls
        .iter()
        .copied()
        .filter(|&k| !closed(&head.rect, k, solids, joint))
        .filter(|&k| {
            eave_strip(&head.rect, &head.opening, k)
                .is_some_and(|s| !keep_off.iter().any(|o| overlap(&rect_poly(&s), &o.poly, 0.0)))
        })
        .collect();
    let fit = |door, span| HeadFit {
        key: head.key.clone(),
        eaves: Vec::clone(&eaves),
        door,
        span,
    };
    if let Some(s) = span
        && span_blocker(&head.rect, &head.opening, &head.walls, given, s, &keep_off, joint).is_none()
    {
        return fit(Some(given), Some(s));
    }
    let (face, _) = door_face(&head.rect, &head.opening, &head.walls, given, &keep_off, toward, joint);
    fit(face, None)
}
