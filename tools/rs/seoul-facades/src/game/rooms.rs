//! L3: the lit rooms behind the glass and the dark backing behind each glass face (the plan's section 6 item 1).
//!
//! [`rooms`] takes one tower's primitive records and reads its glass prisms, the tier glass whose side faces carry the
//! lit-room texture ([`Prim::glass_faces`]); the collar's glass (a direct `quad`, the lobby hall's glazing) and any
//! other record get no rooms, and clear glass ([`clear`]: NEEDLE's sky stop, a room players see out of) gets neither
//! rooms nor backing. Per glass face it gives, in the element of the prism's tag and the face's side:
//!
//! - **the backing:** one `P:Hood` panel the size of the face, [`BACKING_SET`] behind the glass plane, so unlit glass
//!   reads dark;
//! - **the rooms:** one panel per lit rectangle the face shows ([`face_rooms`]), the rectangle's size, [`ROOM_SET`]
//!   behind the glass plane, finished in its tone's `TowerRoom` entry ([`tone`]); the dark gaps, floor lines and
//!   blinds between them have no part.
//!
//! Each panel is [`PANEL_DEPTH`] deep, its front face at its set distance behind the glass plane, on the side of the
//! face the prism's outline lies (the tower's inside, from the outline's orientation, whatever the study's winding).
//! A panel runs its face's whole width, so at a corner its end lies in the neighbouring face's glass plane and its top
//! in the neighbouring rooms' or a slab's: every panel takes the lowering's set-back
//! ([`crate::lower::set_back::set_back_against`]) against the tower's lowered rows, which stay, and the other panels.
//! None collides; the rooms cast no shadow and carry no name, so CityLights' floor switching (which finds its panels by
//! name) leaves them lit by day as the study draws them. A rectangle thinner than the part limit
//! ([`MIN_THICKNESS`]) can't be a part: it is counted in the [`RoomReport`] with its size, never dropped unsaid.

pub mod clear;
pub mod tone;

use geom::Vec3;
use seoul_core::finishes::FinishKey;

use crate::Result;
use crate::game::ground::StopVolume;
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::error::LowerError;
use crate::lower::limits::{EPS, MIN_THICKNESS, PANEL_DEPTH};
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::lower::set_back::{Coplanar, Placed, set_back_against};
use crate::lower::solid::{Solid, cuboid};
use crate::names::ElementId;
use crate::study::rooms::RoomGrid;
use crate::study::rooms::faces::{GlassFace, face_rooms};
use crate::study::{PieceTag, Prim};

/// A room panel's front face behind the glass plane, studs (brief 64 item 31.3.3, "deeper lit rooms"): the panel's
/// back stays in front of the backing ([`BACKING_SET`]), and the depth between the glass and the panel is
/// [`crate::game::glazing`]'s to fill.
pub const ROOM_SET: f64 = 3.0;

/// The backing panel's front face behind the glass plane, studs: today's towers' `P:Hood` backing, measured on today's
/// rows 4.65 studs behind its glass panel (b6's part-count comparison for brief 64, its "Glass backing" row).
pub const BACKING_SET: f64 = 4.65;

/// The backing's finish (the plan's section 6 item 1, "`P:Hood`, as today's").
pub const BACKING_FINISH: &str = "P:Hood";

/// A room's flags: decor (the plan's section 6 item 5), no shadow.
const ROOM_FLAGS: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: false,
};

/// The backing's flags: decor behind the glass, casting a shadow as today's backing does (its rows' flags are `d`,
/// without `n`).
const BACKING_FLAGS: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: true,
};

/// Panels too thin to be parts: how many, and the thinnest size among them.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Under {
    /// How many.
    pub count: usize,
    /// The thinnest size among them, studs (`None` when there are none).
    pub thinnest: Option<f64>,
}

impl Under {
    /// Counts one panel `size` studs at its thinnest.
    fn add(&mut self, size: f64) {
        self.count += 1;
        self.thinnest = Some(self.thinnest.map_or(size, |t| t.min(size)));
    }
}

/// What [`rooms`] made of a tower's glass.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct RoomReport {
    /// The glass faces with the lit-room texture, clear glass's included.
    pub faces: usize,
    /// The faces of clear glass ([`clear`]), with no rows.
    pub clear: usize,
    /// The lit rectangles they show ([`face_rooms`]).
    pub lit: usize,
    /// The room rows: `lit` less the thin ones.
    pub rooms: usize,
    /// The backing rows: `faces` less the clear and the thin ones.
    pub backings: usize,
    /// Lit rectangles thinner than the part limit, with no row.
    pub thin_rooms: Under,
    /// Glass faces thinner than the part limit, with no backing.
    pub thin_backings: Under,
    /// Lit rectangles whose panel's centre lies in a stop's reserved volume, with no row.
    pub stopped_rooms: usize,
    /// Glass faces whose backing's centre lies in a stop's reserved volume, with no backing.
    pub stopped_backings: usize,
}

/// A tower's room and backing rows and their report.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Rooms {
    /// The rows, by the element of each glass prism's tag.
    pub out: GameOut,
    /// The counts.
    pub report: RoomReport,
}

/// A glass face's frame in plan space: along its bottom edge, and into the tower.
pub(crate) struct FaceFrame {
    /// The bottom edge's length, studs.
    pub(crate) len: f64,
    /// The unit direction from the face's first point to its second.
    pub(crate) along: Vec3,
    /// The unit horizontal direction square to the face, toward the outline's inside.
    pub(crate) inward: Vec3,
}

/// The frame of `face` of a prism whose outline turns with `sense` (the sign of its signed area in the study's
/// `(x, z)`), or `None` when its bottom edge has no length.
pub(crate) fn face_frame(face: &GlassFace, sense: f64, place: &Placement) -> Option<FaceFrame> {
    let (dx, dz) = (face.b[0] - face.a[0], face.b[1] - face.a[1]);
    let len = dx.hypot(dz);
    if len <= EPS {
        return None;
    }
    // The left of the edge in (x, z) is the inside of an outline with positive area.
    let (ix, iz) = (-dz * sense / len, dx * sense / len);
    Some(FaceFrame {
        len,
        along: place.vector([dx / len, 0.0, dz / len]),
        inward: place.vector([ix, 0.0, iz]),
    })
}

/// The sign of an outline's signed area in the study's `(x, z)`: 1 counterclockwise there, -1 clockwise, 0 for none.
pub(crate) fn outline_sense(pb: &[[f64; 2]]) -> f64 {
    let n = pb.len();
    let twice: f64 = (0..n)
        .map(|i| {
            let (p, q) = (pb[i], pb[(i + 1) % n]);
            p[0] * q[1] - q[0] * p[1]
        })
        .sum();
    if twice.abs() <= EPS { 0.0 } else { twice.signum() }
}

/// A panel `width` along the face by `height`, centred on `on_face` (a point of the glass plane, plan), its front face
/// `set` behind the glass plane.
fn panel(frame: &FaceFrame, on_face: Vec3, width: f64, height: f64, set: f64) -> Solid {
    let centre = on_face + frame.inward * (set + PANEL_DEPTH / 2.0);
    cuboid(centre, frame.inward, frame.along, [PANEL_DEPTH, width, height])
}

/// The midpoint of two study points, in plan space.
pub(crate) fn mid(place: &Placement, p: [f64; 3], q: [f64; 3]) -> Vec3 {
    place.point([(p[0] + q[0]) / 2.0, (p[1] + q[1]) / 2.0, (p[2] + q[2]) / 2.0])
}

/// The lit rooms and glass backings of one tower's glass prisms in `prims`, mapped onto the lit-room `grids`
/// ([`crate::study::rooms::lit_textures`]) and placed by `place`, each row in the element `element_of` gives its
/// prism's tag and the face's side (its index in the prism's outline); a room or backing whose panel's centre lies in
/// one of the `stops`' reserved volumes (the ground level's, `game::ground::StopVolume`) gets no row. The panels take
/// the set-back at `coplanar` against the `lowered` rows (module doc). A face with no edge, an outline with no area or
/// a panel past the part limits is an error; a panel thinner than [`MIN_THICKNESS`] is counted in the report.
pub fn rooms(
    prims: &[Prim],
    grids: &[RoomGrid; 3],
    place: &Placement,
    element_of: &dyn Fn(&PieceTag, usize) -> Result<ElementId>,
    stops: &[StopVolume],
    lowered: &[&PartRow],
    coplanar: Coplanar,
) -> Result<Rooms> {
    let stopped = |frame: &FaceFrame, on_face: Vec3, set: f64| {
        let centre = on_face + frame.inward * (set + PANEL_DEPTH / 2.0);
        stops.iter().any(|s| s.holds(centre))
    };
    let finishes = tone::tone_finishes();
    let backing_finish = FinishKey::parse(BACKING_FINISH);
    let mut done = Rooms::default();
    let mut panels: Vec<(Placed, RowFlags)> = Vec::new();
    let report = &mut done.report;
    for prim in prims {
        let Prim::Prism { pb, tag, .. } = prim else {
            continue;
        };
        let faces = prim.glass_faces();
        if faces.is_empty() {
            continue;
        }
        let tag = *tag;
        if clear::is_clear(&tag) {
            report.faces += faces.len();
            report.clear += faces.len();
            continue;
        }
        let unmapped = |why| LowerError::Unmapped { tag, why };
        let degenerate = |what| LowerError::Degenerate { tag, what };
        let sense = outline_sense(pb);
        if sense == 0.0 {
            return Err(degenerate("a glass prism's outline").into());
        }
        let backing_finish = backing_finish
            .as_ref()
            .map_err(|_| unmapped("the backing's finish key"))?;
        for (side, face) in faces.iter().enumerate() {
            let mut panel_of = |solid: Solid, finish: &FinishKey, flags: RowFlags| -> Result<()> {
                let placed = Placed {
                    element: element_of(&tag, side)?,
                    solid,
                    finish: finish.clone(),
                    tag,
                };
                panels.push((placed, flags));
                Ok(())
            };
            let frame = face_frame(face, sense, place).ok_or_else(|| degenerate("a glass face's bottom edge"))?;
            report.faces += 1;
            let height = face.y1 - face.y0;
            let thinnest = frame.len.min(height);
            if thinnest < MIN_THICKNESS {
                report.thin_backings.add(thinnest);
            } else if stopped(
                &frame,
                mid(place, [face.a[0], face.y0, face.a[1]], [face.b[0], face.y1, face.b[1]]),
                BACKING_SET,
            ) {
                report.stopped_backings += 1;
            } else {
                let on_face = mid(place, [face.a[0], face.y0, face.a[1]], [face.b[0], face.y1, face.b[1]]);
                panel_of(
                    panel(&frame, on_face, frame.len, height, BACKING_SET),
                    backing_finish,
                    BACKING_FLAGS,
                )?;
                report.backings += 1;
            }
            for room in face_rooms(face, grids) {
                report.lit += 1;
                let (width, height) = (room.s[1] - room.s[0], room.y[1] - room.y[0]);
                let thinnest = width.min(height);
                if thinnest < MIN_THICKNESS {
                    report.thin_rooms.add(thinnest);
                    continue;
                }
                let finish = finishes
                    .as_ref()
                    .and_then(|f| f.get(room.tex.index())?.get(room.tone))
                    .ok_or_else(|| unmapped("a lit room's tone has no finish"))?;
                let on_face = mid(place, room.corners[0], room.corners[2]);
                if stopped(&frame, on_face, ROOM_SET) {
                    report.stopped_rooms += 1;
                    continue;
                }
                panel_of(panel(&frame, on_face, width, height, ROOM_SET), finish, ROOM_FLAGS)?;
                report.rooms += 1;
            }
        }
    }
    let (mut placed, flags): (Vec<Placed>, Vec<RowFlags>) = panels.into_iter().unzip();
    set_back_against(&mut placed, lowered, coplanar)?;
    for (p, flags) in placed.iter().zip(flags) {
        let row = GameRow {
            part: PartRow::of(&p.solid, &p.finish, p.tag)?,
            flags,
            name: None,
        };
        done.out.rows.entry(p.element).or_default().push(row);
    }
    Ok(done)
}
