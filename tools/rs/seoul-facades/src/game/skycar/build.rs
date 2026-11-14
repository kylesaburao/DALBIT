//! The bays built ([`bays`]): the bay of the inputs' tower (`frame::Bay::of_tower`), its page parts made
//! (`super::parts`; the Sky Garden's gate stone filled level to the observation deck, `gate_filled`), cut round the
//! keep-outs reserved first and asserted clear of them (`super::keep`), placed once by their layers against every row
//! made before the package, standing on the deck (`game::layers::place_ranked`), then the markers, the stand box, the
//! lights, the signs, the bar stools' Seats and the tablet place (`super::marks`).
//!
//! **Elements:** each of the page's groups is its own `Detail` element of the bay's tower (`names::DetailOwner::SkyCar`:
//! `b` the bay's, `f` one past the group's place in the page's order, `t` the junction's), so one group's fingerprint
//! changes alone. An element's rows are its parts in the page's order, then its markers and its stand box; a light's
//! part index reads them.

use std::collections::BTreeMap;

use geom::solid::polyhedron::NORMAL_DOT;
use geom::{Milli, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::AttrValue;

use super::frame::Bay;
use super::keep::{self, KeepOut};
use super::marks::{BAR_STOOLS, LightMark, Mark, Marks, PAD_LIGHT, SIGN_FONT, SIGN_STYLE, Tablet, lamp_kind};
use super::parts::{self, Made, RANKING};
use super::table::{self, Finish, HOME_PADS, Part, Shape, group};
use super::values::Values;
use crate::game::garden_fit::{SEAT, seat_finish};
use crate::game::hall::lift::MARKER;
use crate::game::junction::{ELEMENT_KIND, ELEMENT_T, Switch};
use crate::game::layers::{self, Seat};
use crate::game::park::{DECOR_DARK, ParkBox, park_boxes};
use crate::game::{GameLight, GameOut, GameRow, GameSign, RowFlags};
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::{Builder, DetailOwner, ElementId, Helper, detail_b};
use crate::study::park::site;
use crate::study::{PieceTag, Tower};
use crate::{FacadeError, Result};
use seoul_core::rows::names::LIGHT_KIT;

/// How many times longer than thick a guard run's piece is at least (`guard_inside`): a pane, rail or shoe is, a clip
/// at a pane joint (about as long as thick) is not.
const RUN_ASPECT: f64 = 4.0;
/// Why [`bays`] fails with the switch on and no values read.
pub const NO_VALUES: &str = "the bays' switch is on but their names were not read";
/// Why [`bays`] fails when a part the runtime's names hang on is not on the page.
pub const NO_HOST: &str = "a bay's stand, counter, fridge, tablet, stools or deck guard is not on the page";
/// Why a bay's value fails to go on the lattice.
pub const OFF_LATTICE: &str = "a bay's value is not a finite number on the lattice";
/// The study site a bay's part's source names: none of the study's (its call is the page part's index).
pub const SKYCAR_SITE: u32 = 0;
/// A marker's attachment: its tag (and name), its attributes and its offset from the marker's centre.
type MarkAt = (String, Vec<(String, AttrValue)>, [Milli; 3]);
/// The page's direction from the bar's stools to its counter: the counter stands at +x of them, so a stool's sitter
/// looks along it and the bar's post and tablet place look back along its opposite.
const TO_COUNTER: [f64; 3] = [1.0, 0.0, 0.0];

/// What the package reads.
#[derive(Clone, Copy)]
pub struct BaysInputs<'a> {
    /// The sky car's switch.
    pub bays: Switch,
    /// The tower as the study built it.
    pub t: &'a Tower,
    /// Its key.
    pub tower: TowerKey,
    /// Its placement.
    pub place: &'a Placement,
    /// Every row made before the package, which never moves.
    pub fixed: &'a [&'a PartRow],
    /// The coplanar set-back's Kit values; its set is the thinnest part the bays make.
    pub coplanar: Coplanar,
    /// The runtime's names, read with the switch on.
    pub values: Option<&'a Values>,
}

/// The package's rows, lights and signs, each element's marks and the bar's tablet place.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct BaysOut {
    /// The rows, lights and signs.
    pub out: GameOut,
    /// Each element's marks.
    pub marks: BTreeMap<ElementId, Marks>,
    /// The bar's tablet place, on its element.
    pub tablet: Option<(ElementId, Tablet)>,
}

/// The element of `bay`'s group at `at` in the page's order (module doc).
pub fn element(bay: Bay, at: usize) -> Result<ElementId> {
    let b = Bay::ALL
        .iter()
        .position(|x| *x == bay)
        .and_then(|i| u32::try_from(i).ok());
    let b = b.and_then(|i| detail_b(DetailOwner::SkyCar, i));
    let f = u32::try_from(at + 1).ok();
    match (b, f) {
        (Some(b), Some(f)) => Ok(ElementId::new(bay.tower(), ELEMENT_KIND, b, f, ELEMENT_T)),
        _ => Err(FacadeError::SkyCar(NO_HOST)),
    }
}

/// `v` on the lattice.
fn lattice(v: f64) -> Result<Milli> {
    Milli::from_f64(v).map_err(|_| FacadeError::SkyCar(OFF_LATTICE))
}

/// The source of a bay's part: its page index.
fn tag(bay: Bay, source: usize) -> PieceTag {
    PieceTag {
        builder: match bay {
            Bay::Moonlight => Builder::Gust,
            Bay::SkyGarden => Builder::Park,
        },
        helper: Helper::Inline,
        site: SKYCAR_SITE,
        call: u32::try_from(source).unwrap_or(u32::MAX),
    }
}

/// The face of `s` that looks along the plan direction `d`, as an `Enum.NormalId` name (rows.md: x along sx is Right,
/// y along sy is Front, z up is Top).
fn face_toward(s: &Solid, d: Vec3) -> &'static str {
    const FACES: [[&str; 2]; 3] = [["Right", "Left"], ["Front", "Back"], ["Top", "Bottom"]];
    let (k, dot) = s
        .axes
        .iter()
        .map(|a| a.dot(d))
        .enumerate()
        .max_by(|a, b| a.1.abs().total_cmp(&b.1.abs()))
        .unwrap_or((2, 1.0));
    FACES[k][usize::from(dot < 0.0)]
}

/// A page direction of a text's face.
fn face_dir(face: table::Face) -> [f64; 3] {
    match face {
        table::Face::North => [0.0, 0.0, -1.0],
        table::Face::South => [0.0, 0.0, 1.0],
        table::Face::West => [-1.0, 0.0, 0.0],
        table::Face::East => [1.0, 0.0, 0.0],
    }
}

/// A box part's centre and sizes on the page; `None` for any other.
fn boxed(p: &Part) -> Option<([f64; 3], [f64; 3])> {
    match &p.shape {
        Shape::Box { c, s } | Shape::Turned { c, s, .. } => Some((*c, *s)),
        _ => None,
    }
}

/// The first part of `group` in `finish` that is a box, with its index.
fn first(parts: &[Part], group: &str, finish: Finish) -> Result<(usize, [f64; 3], [f64; 3])> {
    parts
        .iter()
        .enumerate()
        .filter(|(_, p)| p.group == group && p.finish == finish)
        .find_map(|(i, p)| boxed(p).map(|(c, s)| (i, c, s)))
        .ok_or(FacadeError::SkyCar(NO_HOST))
}

/// An upright box at `c` (the page) looking along the level `look`, its sizes across the look, along it and up: its `v`
/// is the look, Roblox's LookVector, the way a Seat's sitter faces.
fn facing(bay: Bay, place: &Placement, c: [f64; 3], size: [f64; 3], look: [f64; 3]) -> Solid {
    let l = Vec3::new(look[0], look[1], look[2]);
    let up = Vec3::Y;
    let u = l.cross(up);
    let map = |a: Vec3| bay.vector(place, a.to_array());
    Solid {
        shape: seoul_core::rows::Shape::Box,
        centre: bay.point(place, c),
        axes: [map(u), map(l), map(up)],
        size,
    }
}

/// A marker (module doc of `super::marks`): an invisible cube standing on `foot` (the page), looking along `look`.
fn marker(bay: Bay, place: &Placement, foot: [f64; 3], look: [f64; 3]) -> Solid {
    let c = [foot[0], foot[1] + MARKER / 2.0, foot[2]];
    facing(bay, place, c, [MARKER; 3], look)
}

/// A bar stool's Seat (module doc of `super::marks`): for the page's leather top `p`, an upright cushion with its axis
/// up, an invisible box `seat_t` thick (`Kit.Detail.SEAT_T`) with its top on the top's, the top's diameter square,
/// looking at the counter ([`TO_COUNTER`]).
fn stool_seat(bay: Bay, place: &Placement, p: &Part, seat_t: f64) -> Result<Solid> {
    let Shape::Cyl {
        c,
        d,
        len,
        axis: table::Axis::Y,
    } = p.shape
    else {
        return Err(FacadeError::SkyCar(NO_HOST));
    };
    let top = c[1] + len / 2.0;
    Ok(facing(
        bay,
        place,
        [c[0], top - seat_t / 2.0, c[2]],
        [d, d, seat_t],
        TO_COUNTER,
    ))
}

/// One bay's page, its deck's top (the page's y) and its names in `v`.
fn page_of(bay: Bay, v: Option<&Values>) -> Result<(&'static table::Bay, f64, Option<&super::values::BayNames>)> {
    let t = table::table()?;
    Ok(match bay {
        Bay::Moonlight => (&t.moonlight, t.k.f, v.map(|v| &v.moonlight)),
        Bay::SkyGarden => (&t.sky_garden, t.k.rise, v.map(|v| &v.sky_garden)),
    })
}

/// The page's groups in its order.
fn groups(page: &table::Bay) -> Vec<&str> {
    page.parts.iter().fold(Vec::new(), |mut g, p| {
        if !g.contains(&p.group.as_str()) {
            g.push(p.group.as_str());
        }
        g
    })
}

/// Every page part's parts in its group's element, cut round the keep-outs and asserted clear of them, each joint
/// parted round what covers it (module doc).
fn made_parts(bay: Bay, i: &BaysInputs<'_>, page: &table::Bay, deck: f64) -> Result<Vec<(ElementId, Made)>> {
    let keep: Vec<KeepOut> = keep::keep_outs(i.t, bay);
    let groups = groups(page);
    let parts = match bay {
        Bay::Moonlight => page.parts.clone(),
        Bay::SkyGarden => gate_filled(&page.parts, &park_boxes(i.t)),
    };
    let not_joints: Vec<([f64; 3], [f64; 3])> = parts
        .iter()
        .filter(|p| p.finish != Finish::TowerJoint && matches!(p.shape, Shape::Box { .. }))
        .filter_map(boxed)
        .collect();
    let making = parts::Making {
        bay,
        place: i.place,
        deck,
        parts: &parts,
        min: i.coplanar.set,
    };
    let mut made: Vec<(ElementId, Made)> = Vec::new();
    for (source, p) in parts.iter().enumerate() {
        if let (Some((c, s)), false, false) = (boxed(p), p.cut, p.collar)
            && matches!(p.shape, Shape::Box { .. })
        {
            keep::clear(c, s, &keep, i.coplanar.tol)?;
        }
        let cover = match (p.finish, &p.shape) {
            (Finish::TowerJoint, Shape::Box { c, s }) => keep::covers(*c, *s, &not_joints),
            _ => Vec::new(),
        };
        let at = groups
            .iter()
            .position(|g| *g == p.group)
            .ok_or(FacadeError::SkyCar(NO_HOST))?;
        let id = element(bay, at)?;
        for m in parts::made(&making, source, p, &keep, &cover)? {
            made.push((id, m));
        }
    }
    Ok(made)
}

/// The Sky Garden's page parts with the gate's stone filled level (brief 68 item 87, "Fill it level"): the page leaves
/// a strip at the ledge between the observation deck's oak edge and the gate's blocks and threshold, so each of the
/// gate's stone boxes reaches back across it to that edge at its own height, the deck's, and the walk through the gate
/// has no step. The edge is the nearest of the park's deck boxes (`study::park::site::DECK`) in front of the stone
/// across its width; a stone with none in front stays as drawn.
fn gate_filled(parts: &[Part], park: &[ParkBox]) -> Vec<Part> {
    parts
        .iter()
        .map(|p| {
            let mut p = p.clone();
            if p.group != group::GATE || p.finish != Finish::TowerStone {
                return p;
            }
            if let Shape::Box { c, s } = &mut p.shape {
                let (x0, x1, z0, z1) = (
                    c[0] - s[0] / 2.0,
                    c[0] + s[0] / 2.0,
                    c[2] - s[2] / 2.0,
                    c[2] + s[2] / 2.0,
                );
                let edge = park
                    .iter()
                    .filter(|b| b.site() == site::DECK && b.lo[0] < x1 && b.hi[0] > x0 && b.hi[2] <= z0)
                    .map(|b| b.hi[2])
                    .fold(f64::NEG_INFINITY, f64::max);
                if edge.is_finite() {
                    c[2] = (edge + z1) / 2.0;
                    s[2] = z1 - edge;
                }
            }
            p
        })
        .collect()
}

/// The floors the bay's parts stand on (`game::layers::Seat`): the deck's top, and the top face of each of its box
/// and upright parts, so a part's foot on another's top (a book stand on the stand, a cup on its coaster) is on that
/// floor, hidden, and neither steps nor counts in `towers.coplanar`; a face facing up stays as it is.
fn floors(bay: Bay, place: &Placement, deck: f64, made: &[(ElementId, Made)]) -> Vec<Seat> {
    let down = bay.vector(place, [0.0, -1.0, 0.0]);
    let seat = |at: Vec3| Seat {
        normal: down,
        offset: down.dot(at),
    };
    let mut out = vec![seat(bay.point(place, [0.0, deck, 0.0]))];
    for (_, m) in made {
        let s = &m.solid;
        if s.shape == seoul_core::rows::Shape::Wedge {
            continue;
        }
        for (k, axis) in s.axes.iter().enumerate() {
            let along = axis.dot(-down);
            if along.abs() >= NORMAL_DOT {
                out.push(seat(s.centre + *axis * (along.signum() * s.size[k] / 2.0)));
            }
        }
    }
    out
}

/// The floors each of the bay's elements stands on, for `towers.coplanar` (`checks::coplanar::coplanar_seated`), as
/// [`bays`] places them; none with the switch off or on a tower with no bay.
pub fn seats(i: &BaysInputs<'_>) -> Result<BTreeMap<ElementId, Vec<Seat>>> {
    let Some(bay) = Bay::of_tower(i.tower).filter(|_| i.bays.is_on()) else {
        return Ok(BTreeMap::new());
    };
    let (page, deck, _) = page_of(bay, i.values)?;
    let made = made_parts(bay, i, page, deck)?;
    let floors = floors(bay, i.place, deck, &made);
    Ok(made.iter().map(|(id, _)| (*id, floors.clone())).collect())
}

/// The bays of the inputs' tower (module doc); none with the switch off or on a tower with no bay.
pub fn bays(i: &BaysInputs<'_>) -> Result<BaysOut> {
    let Some(bay) = Bay::of_tower(i.tower).filter(|_| i.bays.is_on()) else {
        return Ok(BaysOut::default());
    };
    let v = i.values.ok_or(FacadeError::SkyCar(NO_VALUES))?;
    let (page, deck, names) = page_of(bay, Some(v))?;
    let names = names.ok_or(FacadeError::SkyCar(NO_VALUES))?;
    let groups = groups(page);
    let element_of = |name: &str| -> Result<ElementId> {
        let at = groups
            .iter()
            .position(|g| *g == name)
            .ok_or(FacadeError::SkyCar(NO_HOST))?;
        element(bay, at)
    };
    let made = made_parts(bay, i, page, deck)?;
    // Placed once by their layers, standing on the deck and on one another as the page lays them.
    let seats = floors(bay, i.place, deck, &made);
    let mut placed: Vec<Placed> = made
        .iter()
        .map(|(id, m)| Placed {
            element: *id,
            solid: m.solid,
            finish: m.finish.clone(),
            tag: tag(bay, m.source),
        })
        .collect();
    let set = i.coplanar.set;
    // A taper's wedge has no axis its sloped face could step along (`game::layers`), and a part the page sets another
    // into, outermost (`hosts`), holds it: each stands as made, and the rest, the parts set into them among them, are
    // placed against them as against the rows made before the package.
    let hosts = hosts(&page.parts, i.coplanar.tol);
    let is_wedge = |p: &Placed| p.solid.shape == seoul_core::rows::Shape::Wedge || hosts[p.tag.call as usize];
    let wedges: Vec<PartRow> = placed
        .iter()
        .filter(|p| is_wedge(p))
        .map(|p| PartRow::of_min(&p.solid, &p.finish, p.tag, set))
        .collect::<std::result::Result<_, _>>()?;
    let fixed: Vec<&PartRow> = i.fixed.iter().copied().chain(&wedges).collect();
    let (mut rest, at): (Vec<Placed>, Vec<usize>) = placed
        .iter()
        .enumerate()
        .filter(|(_, p)| !is_wedge(p))
        .map(|(k, p)| (p.clone(), k))
        .unzip();
    let layers: Vec<_> = at.iter().map(|k| made[*k].1.layer).collect();
    layers::place_ranked(&mut rest, &layers, &fixed, i.coplanar, &seats, &RANKING, set)?;
    for (p, k) in rest.into_iter().zip(at) {
        placed[k] = p;
    }
    let mut out = BaysOut::default();
    // Each page part's first row in its element, and the solids as placed.
    let mut row_of: Vec<Option<(ElementId, usize)>> = vec![None; page.parts.len()];
    for (p, (id, m)) in placed.iter().zip(&made) {
        let rows = out.out.rows.entry(*id).or_default();
        row_of[m.source].get_or_insert((*id, rows.len()));
        if let Some(bore) = m.bore {
            out.marks
                .entry(*id)
                .or_default()
                .bores
                .push((rows.len(), lattice(bore)?));
        }
        rows.push(GameRow {
            part: PartRow::of_min(&p.solid, &p.finish, p.tag, set)?,
            flags: m.flags,
            name: None,
        });
    }
    lights_and_signs(&mut out, bay, i, page, &row_of, &placed, &made, names, v)?;
    runtime_marks(&mut out, bay, i, page, &row_of, deck, names, v, &element_of)?;
    Ok(out)
}

/// The page's plan box of a part: a box's, a turned box's unturned, a cylinder's or a ring's; `None` for text or a
/// taper.
fn extent(p: &Part) -> Option<([f64; 3], [f64; 3])> {
    match &p.shape {
        Shape::Box { c, s } | Shape::Turned { c, s, .. } => Some((*c, *s)),
        Shape::Cyl { c, d, len, axis } => {
            let mut s = [*d; 3];
            s[*axis as usize] = *len;
            Some((*c, s))
        }
        Shape::Ring { c, ro, .. } => Some((*c, [2.0 * ro, 0.0, 2.0 * ro])),
        Shape::Taper { .. } | Shape::Text { .. } => None,
    }
}

/// Which of the page's parts stand as made because others of another finish are set into them (a paving round its
/// joints, a shelf round its bottles, a stand's book tray round a cup): their boxes overlap by more than `tol` every
/// way, and this one is the larger (by volume; of two alike, the earlier). Only an outermost host stands: a part that
/// is itself set into a larger one (a joint in its paving, with a pad light set into it) is placed by its layer like
/// any part set into another, so its ends leave its host's faces.
fn hosts(parts: &[Part], tol: f64) -> Vec<bool> {
    let boxes: Vec<Option<([f64; 3], [f64; 3])>> = parts.iter().map(extent).collect();
    let deep = |a: &([f64; 3], [f64; 3]), b: &([f64; 3], [f64; 3])| {
        (0..3).all(|k| {
            let (a0, a1) = (a.0[k] - a.1[k] / 2.0, a.0[k] + a.1[k] / 2.0);
            let (b0, b1) = (b.0[k] - b.1[k] / 2.0, b.0[k] + b.1[k] / 2.0);
            a1.min(b1) - a0.max(b0) > tol
        })
    };
    let volume = |b: &([f64; 3], [f64; 3])| b.1[0] * b.1[1] * b.1[2];
    // Whether the part at `k` holds the part at `j`: set into each other, of different finishes, `k` the larger.
    let holds = |k: usize, j: usize| match (boxes[k], boxes[j]) {
        (Some(a), Some(b)) => {
            k != j
                && parts[k].finish != parts[j].finish
                && deep(&a, &b)
                && (volume(&a) > volume(&b) || (volume(&a) == volume(&b) && k < j))
        }
        _ => false,
    };
    (0..parts.len())
        .map(|k| (0..parts.len()).any(|j| holds(k, j)) && !(0..parts.len()).any(|j| holds(j, k)))
        .collect()
}

/// The pads' edge lights with their marks, the lamps and the signs (module doc of `super::marks`).
#[allow(clippy::too_many_arguments)]
fn lights_and_signs(
    out: &mut BaysOut,
    bay: Bay,
    i: &BaysInputs<'_>,
    page: &table::Bay,
    row_of: &[Option<(ElementId, usize)>],
    placed: &[Placed],
    made: &[(ElementId, Made)],
    names: &super::values::BayNames,
    v: &Values,
) -> Result<()> {
    let solid_of = |source: usize| {
        made.iter()
            .position(|(_, m)| m.source == source)
            .map(|k| placed[k].solid)
    };
    let up = bay.vector(i.place, [0.0, 1.0, 0.0]);
    for (source, p) in page.parts.iter().enumerate() {
        let Some((id, row)) = row_of[source] else {
            if let Shape::Text { words, face, plate, .. } = &p.shape {
                let (Some((id, row)), Some(s)) = (row_of[*plate], solid_of(*plate)) else {
                    return Err(FacadeError::SkyCar(NO_HOST));
                };
                let dir = bay.vector(i.place, face_dir(*face));
                out.out.signs.entry(id).or_default().push(GameSign {
                    part: row,
                    face: face_toward(&s, dir).to_owned(),
                    text: words.clone(),
                    font: SIGN_FONT.to_owned(),
                    colour: parts::finish_key(p.finish)?.to_string(),
                    style: SIGN_STYLE.to_owned(),
                });
            }
            continue;
        };
        let kind = if p.pad_light {
            Some(PAD_LIGHT)
        } else if p.lamp {
            lamp_kind(&p.group)
        } else {
            None
        };
        let Some(kind) = kind else {
            continue;
        };
        let s = solid_of(source).ok_or(FacadeError::SkyCar(NO_HOST))?;
        // A LED wash shines up from its lens or line; every other kind from its Kit face.
        let face = if kind == PAD_LIGHT { face_toward(&s, up) } else { "" };
        let lights = out.out.lights.entry(id).or_default();
        if p.pad_light {
            let c = match &p.shape {
                Shape::Cyl { c, .. } => *c,
                _ => return Err(FacadeError::SkyCar(NO_HOST)),
            };
            let pad = nearest_pad(&page.opt.pads, c);
            let role = if pad < HOME_PADS { &v.home } else { &v.arrival };
            let attrs = vec![
                (v.bay_attr.clone(), AttrValue::Str(names.key.clone())),
                (v.role_attr.clone(), AttrValue::Str(role.clone())),
                (v.pad_attr.clone(), AttrValue::Number(lattice((pad + 1) as f64)?)),
            ];
            out.marks.entry(id).or_default().lights.push(LightMark {
                light: lights.len(),
                tags: vec![v.pad_light_tag.clone()],
                attrs,
            });
        }
        lights.push(GameLight {
            class: format!("{LIGHT_KIT}{kind}"),
            part: row,
            face: face.to_owned(),
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: String::new(),
            shadows: false,
            enabled: true,
            at: s.centre,
        });
    }
    Ok(())
}

/// The pad nearest the page point `c` (x, z), its index in the page's order.
fn nearest_pad(pads: &[[f64; 2]], c: [f64; 3]) -> usize {
    pads.iter()
        .enumerate()
        .min_by(|a, b| {
            let d = |p: &[f64; 2]| (p[0] - c[0]).hypot(p[1] - c[2]);
            d(a.1).total_cmp(&d(b.1))
        })
        .map_or(0, |(k, _)| k)
}

/// The markers, the stand box, the bar stools' Seats and the tablet place (module doc of `super::marks`).
#[allow(clippy::too_many_arguments)]
fn runtime_marks(
    out: &mut BaysOut,
    bay: Bay,
    i: &BaysInputs<'_>,
    page: &table::Bay,
    row_of: &[Option<(ElementId, usize)>],
    deck: f64,
    names: &super::values::BayNames,
    v: &Values,
    element_of: &dyn Fn(&str) -> Result<ElementId>,
) -> Result<()> {
    let invisible = seat_finish()?;
    let src = tag(bay, page.parts.len());
    let bay_attrs = |role: &str| -> Vec<(String, AttrValue)> {
        vec![
            (v.bay_attr.clone(), AttrValue::Str(names.key.clone())),
            (v.role_attr.clone(), AttrValue::Str(role.to_owned())),
        ]
    };
    let foot = [lattice(0.0)?, lattice(0.0)?, lattice(-MARKER / 2.0)?];
    let put =
        |out: &mut BaysOut, id: ElementId, solid: Solid, flags: RowFlags, mark: Option<MarkAt>| -> Result<usize> {
            let rows = out.out.rows.entry(id).or_default();
            let row = rows.len();
            rows.push(GameRow {
                part: PartRow::of_min(&solid, &invisible, src, i.coplanar.set)?,
                flags,
                name: None,
            });
            if let Some((tag, attrs, offset)) = mark {
                out.marks.entry(id).or_default().attachments.push(Mark {
                    row,
                    name: tag.clone(),
                    offset,
                    tags: vec![tag],
                    attrs,
                });
            }
            Ok(row)
        };
    // The pads: two Home pads, then the Arrival pad, each looking out (+z).
    let pads = element_of(group::PADS)?;
    for (k, p) in page.opt.pads.iter().enumerate() {
        let role = if k < HOME_PADS { &v.home } else { &v.arrival };
        let mut attrs = bay_attrs(role);
        attrs.push((v.bay_name_attr.clone(), AttrValue::Str(names.name.clone())));
        let solid = marker(bay, i.place, [p[0], deck, p[1]], [0.0, 0.0, 1.0]);
        put(out, pads, solid, DECOR_DARK, Some((v.pad_tag.clone(), attrs, foot)))?;
    }
    // MOONLIGHT's stand, its desk site and its post, and the bar's post and tablet place.
    if bay == Bay::Moonlight {
        let stand = element_of(group::STAND)?;
        let (_, c, s) = largest(&page.parts, group::STAND, Finish::BlackStone)?;
        let post = [c[0], deck, c[2] - s[2] / 2.0 - v.aisle_gap];
        let solid = marker(bay, i.place, post, [0.0, 0.0, 1.0]);
        put(
            out,
            stand,
            solid,
            DECOR_DARK,
            Some((v.post_tag.clone(), bay_attrs(&v.stand_role), foot)),
        )?;
        let tablet = page
            .parts
            .iter()
            .find(|p| p.group == group::STAND && p.finish == Finish::Hood && matches!(p.shape, Shape::Turned { .. }))
            .and_then(boxed)
            .ok_or(FacadeError::SkyCar(NO_HOST))?;
        let solid = marker(
            bay,
            i.place,
            [tablet.0[0], tablet.0[1] - MARKER / 2.0, tablet.0[2]],
            [0.0, 0.0, 1.0],
        );
        let desk = vec![(v.desk_attr.clone(), AttrValue::Str(v.desk_key.clone()))];
        put(
            out,
            stand,
            solid,
            DECOR_DARK,
            Some((v.desk_tag.clone(), desk, [lattice(0.0)?; 3])),
        )?;
        let bar = element_of(group::BAR)?;
        let (top, tc, ts) = first(&page.parts, group::BAR, Finish::BlackStone)?;
        let (_, gc, gs) = first(&page.parts, group::BAR, Finish::Glass)?;
        let post = [(tc[0] + ts[0] / 2.0 + gc[0] - gs[0] / 2.0) / 2.0, deck, tc[2]];
        let solid = marker(bay, i.place, post, TO_COUNTER.map(|a| -a));
        put(
            out,
            bar,
            solid,
            DECOR_DARK,
            Some((v.post_tag.clone(), bay_attrs(&v.bar_role), foot)),
        )?;
        // The stools' Seats, one in each leather top, in the page's order.
        let mut stools = Vec::new();
        for p in page
            .parts
            .iter()
            .filter(|p| p.group == group::BAR && p.finish == Finish::CognacLeather)
        {
            let solid = stool_seat(bay, i.place, p, v.seat_t)?;
            stools.push(put(out, bar, solid, SEAT, None)?);
        }
        let tablet = bar_tablet(bay, i, page, row_of, top, tc, ts, v, stools)?;
        if let Some(rows) = out.out.rows.get_mut(&bar) {
            for (row, name) in &tablet.seats {
                rows[*row].name = Some(name);
            }
        }
        out.tablet = Some((bar, tablet));
    }
    // The stand box: the deck's walking top inside its guard (module doc of `super::marks`).
    let deck_id = element_of(group::DECK)?;
    let gate = super::park_gate(Switch::On)?.ok_or(FacadeError::SkyCar(NO_HOST))?;
    let inner = match bay {
        Bay::Moonlight => table::table()?.k.front,
        Bay::SkyGarden => park_boxes(i.t)
            .iter()
            .filter(|b| b.site() == site::GUARDS && gate.on_line(b.centre()[2]))
            .map(|b| b.centre()[2])
            .next()
            .ok_or(FacadeError::SkyCar(NO_HOST))?,
    };
    let [x0, x1, z1] = guard_inside(&page.parts)?;
    let c = [(x0 + x1) / 2.0, deck - MARKER / 2.0, (inner + z1) / 2.0];
    let s = [x1 - x0, MARKER, z1 - inner];
    let solid = Solid {
        shape: seoul_core::rows::Shape::Box,
        centre: bay.point(i.place, c),
        axes: [Vec3::X, -Vec3::Z, Vec3::Y].map(|a| bay.vector(i.place, a.to_array())),
        size: [s[0], s[2], s[1]],
    };
    let row = put(out, deck_id, solid, DECOR_DARK, None)?;
    out.marks
        .entry(deck_id)
        .or_default()
        .part_tags
        .push((row, v.stand_tag.clone()));
    Ok(())
}

/// The largest box of `group` in `finish`.
fn largest(parts: &[Part], group: &str, finish: Finish) -> Result<(usize, [f64; 3], [f64; 3])> {
    parts
        .iter()
        .enumerate()
        .filter(|(_, p)| p.group == group && p.finish == finish)
        .filter_map(|(i, p)| boxed(p).map(|(c, s)| (i, c, s)))
        .max_by(|a, b| (a.2[0] * a.2[1] * a.2[2]).total_cmp(&(b.2[0] * b.2[1] * b.2[2])))
        .ok_or(FacadeError::SkyCar(NO_HOST))
}

/// The deck's walking top inside its guard: the inner faces of its side guards (x) and of its front guard (z), from
/// the Guard group's boxes.
fn guard_inside(parts: &[Part]) -> Result<[f64; 3]> {
    let guards: Vec<([f64; 3], [f64; 3])> = parts
        .iter()
        .filter(|p| p.group == group::GUARD)
        .filter_map(boxed)
        .collect();
    let lo = |k: usize, c: &[f64; 3], s: &[f64; 3]| c[k] - s[k] / 2.0;
    let hi = |k: usize, c: &[f64; 3], s: &[f64; 3]| c[k] + s[k] / 2.0;
    let (gx0, gx1) = guards.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |a, (c, s)| {
        (a.0.min(lo(0, c, s)), a.1.max(hi(0, c, s)))
    });
    // A run's piece (a pane, a rail, a shoe; not a clip at a pane joint) is long one way: a side guard's along z, the
    // front guard's along x; the front guard is the one at the deck's far edge.
    let along = |s: &[f64; 3], k: usize| s[k] >= RUN_ASPECT * s[2 - k];
    let mid = (gx0 + gx1) / 2.0;
    let west = guards.iter().filter(|(c, s)| along(s, 2) && c[0] < mid);
    let east = guards.iter().filter(|(c, s)| along(s, 2) && c[0] > mid);
    let far = guards
        .iter()
        .filter(|(_, s)| along(s, 0))
        .map(|(c, s)| hi(2, c, s))
        .fold(f64::NEG_INFINITY, f64::max);
    let front = guards.iter().filter(|(c, s)| along(s, 0) && hi(2, c, s) >= far - s[2]);
    let x0 = west.map(|(c, s)| hi(0, c, s)).fold(f64::NEG_INFINITY, f64::max);
    let x1 = east.map(|(c, s)| lo(0, c, s)).fold(f64::INFINITY, f64::min);
    let z1 = front.map(|(c, s)| lo(2, c, s)).fold(f64::INFINITY, f64::min);
    if [x0, x1, z1].iter().all(|v| v.is_finite()) && x0 < x1 {
        Ok([x0, x1, z1])
    } else {
        Err(FacadeError::SkyCar(NO_HOST))
    }
}

/// The bar's tablet place (module doc of `super::marks`): on the counter top (the page part `top`) at the page's
/// tablet, its side toward the stools, its seats the stools' Seats (`stools`, their rows in the bar's element), each
/// named.
#[allow(clippy::too_many_arguments)]
fn bar_tablet(
    bay: Bay,
    i: &BaysInputs<'_>,
    page: &table::Bay,
    row_of: &[Option<(ElementId, usize)>],
    top: usize,
    tc: [f64; 3],
    ts: [f64; 3],
    v: &Values,
    stools: Vec<usize>,
) -> Result<Tablet> {
    let tablet = page
        .parts
        .iter()
        .find(|p| p.group == group::BAR && p.finish == Finish::Hood && matches!(p.shape, Shape::Turned { .. }))
        .and_then(boxed)
        .ok_or(FacadeError::SkyCar(NO_HOST))?;
    let row = |k: usize| row_of[k].map(|(_, r)| r).ok_or(FacadeError::SkyCar(NO_HOST));
    if stools.len() != BAR_STOOLS.len() {
        return Err(FacadeError::SkyCar(NO_HOST));
    }
    Ok(Tablet {
        table: row(top)?,
        out: bay.vector(i.place, TO_COUNTER.map(|a| -a)),
        inset: tablet.0[0] - (tc[0] - ts[0] / 2.0),
        place: v.bar_place.clone(),
        key: v.bar_key.clone(),
        title: v.bar_title.clone(),
        seats: stools.into_iter().zip(BAR_STOOLS).collect(),
    })
}
