//! The court ceiling's hidden lights (b7's design, `docs/detail-notes/66/facade-detail.md` section 4): each of the
//! table's `lights` ([`TableLight`], a `kit:Soffit`) hung on the ceiling beam it sits under, as a [`GameLight`] row of
//! that beam's element ([`super::lights::soffit`], or [`super::lights::park_soffit`] over the park).
//!
//! **Its beam** is found in the table, exactly, in J's frame: the one built [`ClassId::Beam`] piece of the light's key
//! whose underside holds the light's point ([`under`]). **Its part** is the part [`super::junction`] made of that
//! piece, the one part whose solid is the piece's own `frame::solid` (each part's solid is exactly its piece's, before
//! the set-back); the light's element is that part's, and its row index is the count of earlier parts in that element
//! (`junction` hands the parts in row order). Where it hangs, `at`, is the light's own point in plan space, along the
//! beam, not the beam's centre.
//!
//! **Its kind and face** are `game::light_face`'s: a Soffit aimed down, or with the hall built a ParkSoffit on the
//! beam's long side face over the park (brief 79 item 15). A light row carries no place on its part (`seoul_core`'s
//! light rows), so a SurfaceLight lights that whole face: the lights on one long beam (W's) give the light per length
//! that lights spaced along it would.

use std::collections::BTreeMap;

use super::keys::{ClassId, PieceShape};
use super::lights::{park_soffit, soffit};
use super::table::{JunctionTable, Piece, TableLight, table};
use super::{Ctx, JunctionPart, Switch, frame};
use crate::game::GameLight;
use crate::game::hall::keys::LightKind;
use crate::game::light_face::{kit_face, kit_kind};
use crate::lower::Placement;
use crate::names::ElementId;
use crate::{FacadeError, Result};

/// Why [`on_beams`] fails when a light hangs under no beam of its key, or under two.
pub const NO_BEAM: &str = "a junction ceiling light hangs under no one beam of its key";
/// Why [`on_beams`] fails when no part, or two, is the light's beam.
pub const NO_BEAM_PART: &str = "a junction ceiling light's beam is no one part of the junction's";
/// A box piece's axes in its size: along, up, across (`frame::axes`).
const ALONG: usize = 0;
const UP: usize = 1;
const ACROSS: usize = 2;
/// Half: a half size.
const HALF: f64 = 2.0;

/// The ceiling's lights on the parts `parts` (every part [`super::junction`] makes, in row order, before the
/// set-back), by element.
pub fn lights(ctx: &Ctx<'_>, parts: &[JunctionPart]) -> Result<BTreeMap<ElementId, Vec<GameLight>>> {
    on_beams(ctx.inputs.place, parts, ctx.inputs.hall)
}

/// [`lights`] with the tower's placement `place` and the hall `hall`: the table's lights the hall leaves
/// (`table::JunctionTable::lights_for`) (module doc).
pub fn on_beams(
    place: &Placement,
    parts: &[JunctionPart],
    hall: Switch,
) -> Result<BTreeMap<ElementId, Vec<GameLight>>> {
    let t = table()?;
    let mut out: BTreeMap<ElementId, Vec<GameLight>> = BTreeMap::new();
    for light in t.lights_for(hall)? {
        let solid = frame::solid(place, beam(t, light, hall)?);
        let mut found = parts.iter().enumerate().filter(|(_, p)| p.solid == solid);
        let (Some((i, part)), None) = (found.next(), found.next()) else {
            return Err(FacadeError::Junction(NO_BEAM_PART));
        };
        let index = parts[..i].iter().filter(|p| p.element == part.element).count();
        let at = frame::point(place, light.at);
        let kind = kit_kind(LightKind::Soffit, hall, light.at)?;
        let face = kit_face(kind, &part.solid, at)?;
        let row = if kind == LightKind::ParkSoffit {
            park_soffit(index, at, face)
        } else {
            soffit(index, at, face)
        };
        out.entry(part.element).or_default().push(row);
    }
    Ok(out)
}

/// The one beam of `light`'s key built with the hall `hall` whose underside holds it.
pub fn beam<'t>(t: &'t JunctionTable, light: &TableLight, hall: Switch) -> Result<&'t Piece> {
    let mut beams = t
        .built_for(hall)?
        .filter(|p| p.class == ClassId::Beam && p.key == light.key && under(p, light.at));
    match (beams.next(), beams.next()) {
        (Some(piece), None) => Ok(piece),
        _ => Err(FacadeError::Junction(NO_BEAM)),
    }
}

/// Whether the point `at` (J's frame) lies on the box `piece`'s underside: its up offset from the centre is exactly
/// half the box's height down, and it stands within the box's length and width.
#[must_use]
pub fn under(piece: &Piece, at: [f64; 3]) -> bool {
    if piece.shape != PieceShape::Box {
        return false;
    }
    let d = [0, 1, 2].map(|k| at[k] - piece.centre[k]);
    let reach = frame::axes(piece).map(|a| a[0] * d[0] + a[1] * d[1] + a[2] * d[2]);
    let half = piece.size.map(|s| s / HALF);
    reach[UP] == -half[UP] && reach[ALONG].abs() <= half[ALONG] && reach[ACROSS].abs() <= half[ACROSS]
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use geom::Vec3;
    use geom::lattice::MILLI;
    use seoul_core::facts::tower_key::TowerKey;

    use super::*;
    use crate::game::junction::keys::{Group, JunctionKey};
    use crate::names::{Builder, ElementKind, Helper};
    use crate::study::PieceTag;

    /// One step of the rows' lattice: a light's place is checked against its beam's underside within it.
    const LATTICE: f64 = 1.0 / MILLI as f64;

    /// The test's own placement, turned and moved off the study's frame so the turn is read too: any values do, these
    /// are no tower's.
    const TEST_CENTRE: [f64; 2] = [120.0, -80.0];
    const TEST_YAW: f64 = 35.0;

    fn place() -> Placement {
        Placement {
            tower: TowerKey::Gust,
            centre: TEST_CENTRE,
            yaw_deg: TEST_YAW,
        }
    }

    /// A key's element, one per key.
    fn element(key: JunctionKey) -> ElementId {
        let JunctionKey::Element { group, face } = key else {
            panic!("a study key builds no part");
        };
        let group = Group::ALL.iter().position(|g| *g == group).unwrap();
        ElementId::new(
            TowerKey::Gust,
            ElementKind::Detail,
            u32::try_from(group).unwrap(),
            u32::try_from(face.edge()).unwrap(),
            0,
        )
    }

    /// Every built piece of the table as a part, in table order, as `junction` hands them, with its piece.
    fn parts() -> Vec<(JunctionPart, &'static Piece)> {
        let t = table().unwrap();
        let tag = PieceTag {
            builder: Builder::Gust,
            helper: Helper::Inline,
            site: 0,
            call: 0,
        };
        t.built_for(Switch::Off)
            .unwrap()
            .map(|p| {
                let class = t.class(p.class).unwrap();
                let part = JunctionPart {
                    class: p.class,
                    row: t.pieces.iter().position(|q| std::ptr::eq(q, p)).unwrap(),
                    element: element(p.key),
                    solid: frame::solid(&place(), p),
                    finish: class.finish.clone(),
                    tag,
                    layer: class.layer.unwrap(),
                    flags: class.flags.unwrap(),
                    name: None,
                };
                (part, p)
            })
            .collect()
    }

    /// Every table light hangs on a beam of its own key's element: as many lights in each element as the table gives
    /// its key, each on the row of a beam, its place on that beam's underside in plan space. A W beam carries several:
    /// a SurfaceLight lights its part's whole face, so they give the same light per length as lights spaced along it,
    /// and the count stays the table's.
    #[test]
    fn each_light_hangs_under_its_beam() {
        let t = table().unwrap();
        let made = parts();
        let only: Vec<JunctionPart> = made.iter().map(|(p, _)| p.clone()).collect();
        let lit = on_beams(&place(), &only, Switch::Off).unwrap();
        let mut by_key: BTreeMap<ElementId, usize> = BTreeMap::new();
        for light in t.lights_for(Switch::Off).unwrap() {
            assert_eq!(light.key, beam(t, light, Switch::Off).unwrap().key);
            *by_key.entry(element(light.key)).or_default() += 1;
        }
        let counts: BTreeMap<ElementId, usize> = lit.iter().map(|(e, l)| (*e, l.len())).collect();
        assert_eq!(counts, by_key, "the lights of each key");
        assert_eq!(
            counts.values().sum::<usize>(),
            t.lights_for(Switch::Off).unwrap().count()
        );
        for (id, lights) in &lit {
            let rows: Vec<&(JunctionPart, &Piece)> = made.iter().filter(|(p, _)| p.element == *id).collect();
            for light in lights {
                let (part, piece) = rows[light.part];
                assert_eq!(piece.class, ClassId::Beam, "{id}: a light on a {}", piece.class);
                let s = &part.solid;
                let d = light.at - s.centre;
                let reach = s.axes.map(|a: Vec3| d.dot(a));
                let half = s.size.map(|x| x / HALF);
                assert!((reach[UP] + half[UP]).abs() <= LATTICE, "{id}: on the underside");
                assert!(reach[ALONG].abs() <= half[ALONG] && reach[ACROSS].abs() <= half[ACROSS]);
            }
        }
    }
}
