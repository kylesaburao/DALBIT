//! `towers.coplanar` (the "No z-fighting" process rule, `docs/BUILDER.md`): no two parts' faces coplanar and
//! overlapping. The predicate is `seoul_stadium_checks.coplanar`'s, ported in `planar::coplanar_overlap`: faces facing
//! the same way, within `Kit.Detail.COPLANAR_TOL` of one plane (the Python's `COPLANAR_TOL`), overlapping by more than
//! `planar::sliver_area` of it (`SLIVER_AREA`, `COPLANAR_TOL` squared). Local: only pairs whose boxes, grown by the
//! tolerance, meet in a `spatial::Grid3` are tested.
//!
//! A pair counts only when a player could see it flicker (the user, brief 64 item 28): its two finishes differ in look
//! ([`Look`]: the swatch's material, colour and transparency, and the key's tone, resolved through the kit crate), or,
//! for one look, when [`COUNT_TEXTURED_SAME_FINISH`] counts a textured material's ([`counts`]). A plain material
//! ([`PLAIN_MATERIALS`]) of one look never counts. Three kinds of pair are never seen (the director's rulings on brief 64
//! item 28):
//!
//! - **Back to back:** two coincident faces pointing opposite ways (a plant's foot on a lawn, a post's foot on the
//!   street) show neither, each hidden by the other part: the predicate pairs only faces that face the same way
//!   (`planar::coplanar::face_overlap`), so such a pair never counts.
//! - **Invisible:** either look is fully transparent ([`INVISIBLE`], `P:Invisible`'s), so nothing shows ([`counts`]).
//! - **Buried:** the shared face faces down and is a lawn's underside ([`is_lawn`]: SKY GATE park's beds), the other
//!   part's foot on it: a plant standing in the bed ([`buried`]). Each overlapping face pair of the two parts is judged
//!   on its own, so a buried underside never hides another shared face of the same parts.
//! - **Seated:** the shared face lies in a floor a part's element is declared to stand on ([`Seat`]: the junction's
//!   slab top, `game::junction::seats`; the hall's slab and floors, `game::hall::seats`; the planted steps under GUST's
//!   terrace trees, `game::garden_fit::seats`), facing into it: it is on the
//!   floor ([`seated`]). Judged face by face too. [`coplanar`] declares no seats; [`coplanar_seated`] takes them by
//!   element, any number an element.
//!
//! One line per pair of elements with a counted pair of parts (an element with itself when both parts are its), then
//! one passing line per element with none.

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use ::checks::Outcome;
use geom::Vec3;
use geom::solid::polyhedron::NORMAL_DOT;
use geom::solid::{Face, Polyhedron};
use kit::{Kit, Value};
use planar::coplanar::face_overlap;
use planar::{coplanar_overlap, sliver_area};
use seoul_core::SeoulError;
use seoul_core::finishes::{CONTEXT_NAME, CONTEXT_PATH, FinishKey, FinishSource, Swatch};
use spatial::Grid3;

use crate::checks::{Rows, check_id, element, row_name, row_solid, worst};
use crate::game::layers::Seat;
use crate::keep::Result;
use crate::keep::column::INDEX_CELL;
use crate::names::{Builder, ElementId, check};
use crate::study::PieceTag;
use crate::study::park::site;

/// Whether one look's pair of a textured material counts (the director's shimmer trial: none showed, so none counts).
pub const COUNT_TEXTURED_SAME_FINISH: bool = false;

/// Enum.Material's glass.
pub const GLASS_MATERIAL: &str = "Glass";

/// The Enum.Material names with no texture: one look's pair of these never counts.
pub const PLAIN_MATERIALS: [&str; 3] = ["SmoothPlastic", GLASS_MATERIAL, "Neon"];

/// A Roblox part's Transparency at which nothing of it shows: a look this transparent hides its faces.
pub const INVISIBLE: f64 = 1.0;

/// The way a buried face faces: down (plan z is up).
const DOWN: Vec3 = Vec3::new(0.0, 0.0, -1.0);

/// What a finish key shows: its swatch's Kit value whole (material, colour, transparency) and its tone step.
#[derive(Clone, Debug, PartialEq)]
pub struct Look {
    /// The swatch's Enum.Material name.
    pub material: String,
    /// The swatch's value.
    pub swatch: Value,
    /// The swatch's Transparency.
    pub transparency: f64,
    /// The key's tone step.
    pub tone: Option<i64>,
}

/// Finish keys' looks, read from Kit and the context module (`seoul_core::finishes::Finishes`' sources).
pub struct Looks<'k> {
    /// Kit, for `P:` and `K:` keys.
    kit: &'k Kit,
    /// The context module, for `F:` keys.
    context: Kit,
}

impl<'k> Looks<'k> {
    /// Over `kit`, loading the context module under `repo`.
    pub fn load(repo: &Path, kit: &'k Kit) -> Result<Self> {
        Ok(Self {
            kit,
            context: Kit::load_module(repo, CONTEXT_PATH, CONTEXT_NAME)?,
        })
    }

    /// The look of `key`.
    pub fn look(&self, key: &FinishKey) -> Result<Look> {
        let module = match key.source {
            FinishSource::Context(_) => &self.context,
            _ => self.kit,
        };
        let swatch = module.value(&key.path())?;
        let Swatch { material, transparency } =
            Swatch::of_value(&key.base().to_string(), &swatch).map_err(SeoulError::from)?;
        Ok(Look {
            material,
            swatch,
            transparency,
            tone: key.tone,
        })
    }
}

/// Whether a look shows nothing: its Transparency is [`INVISIBLE`].
#[must_use]
pub fn invisible(look: &Look) -> bool {
    look.transparency >= INVISIBLE
}

/// Whether a coplanar pair of looks `a` and `b` counts: never when either is [`invisible`]; else always when they
/// differ; for one look, only a textured material's, and only when `textured_same` (the module doc).
#[must_use]
pub fn counts(a: &Look, b: &Look, textured_same: bool) -> bool {
    !invisible(a) && !invisible(b) && (a != b || (textured_same && !PLAIN_MATERIALS.contains(&a.material.as_str())))
}

/// Whether a part's piece is a lawn: one of SKY GATE park's beds (`study::park::site::BEDS`).
#[must_use]
pub fn is_lawn(tag: &PieceTag) -> bool {
    tag.builder == Builder::Park && tag.site == site::BEDS
}

/// Whether a shared face is buried: it faces down and one of its parts, tagged `a` and `b`, is a lawn, so the face is
/// the lawn's underside with the other part's foot on it (the module doc).
#[must_use]
pub fn buried(face: &Face, a: &PieceTag, b: &PieceTag) -> bool {
    face.normal.dot(DOWN) >= NORMAL_DOT && (is_lawn(a) || is_lawn(b))
}

/// Whether a shared face is seated: it lies in `seat`, within `tol`, facing into it, so it stands on the floor the seat
/// declares (the module doc).
#[must_use]
pub fn seated(face: &Face, seat: &Seat, tol: f64) -> bool {
    seat.holds(face.normal, face.offset, tol)
}

/// One part as the check reads it.
struct Part<'a> {
    /// Its element's index in the rows.
    element: usize,
    /// The seats its element is declared to stand on, if any.
    seats: &'a [Seat],
    /// Its solid.
    poly: Polyhedron,
    /// Its name in a message.
    name: String,
    /// Its finish.
    finish: FinishKey,
    /// Its piece.
    tag: PieceTag,
}

/// The overlap of `a`'s and `b`'s first shared face pair that isn't [`buried`] or [`seated`] in either part's seats
/// (`coplanar_overlap`'s, less those faces), or `None`.
fn seen_overlap(a: &Part<'_>, b: &Part<'_>, tol: f64, sliver: f64) -> Result<Option<f64>> {
    let Some(area) = coplanar_overlap(&a.poly, &b.poly, tol, sliver)? else {
        return Ok(None);
    };
    if !is_lawn(&a.tag) && !is_lawn(&b.tag) && a.seats.is_empty() && b.seats.is_empty() {
        return Ok(Some(area));
    }
    let on_floor = |fa: &Face| a.seats.iter().chain(b.seats).any(|s| seated(fa, s, tol));
    for fa in a.poly.faces() {
        for fb in b.poly.faces() {
            let shared = face_overlap(&a.poly, fa, &b.poly, fb, tol);
            if shared > sliver && !buried(fa, &a.tag, &b.tag) && !on_floor(fa) {
                return Ok(Some(shared));
            }
        }
    }
    Ok(None)
}

/// The check over `rows`, `tol` being `Kit.Detail.COPLANAR_TOL`, `look` each finish key's look and `textured_same`
/// [`COUNT_TEXTURED_SAME_FINISH`] ([`counts`]), with no seats.
pub fn coplanar(
    rows: &Rows<'_>,
    tol: f64,
    look: &dyn Fn(&FinishKey) -> Result<Look>,
    textured_same: bool,
) -> Result<Vec<Outcome>> {
    coplanar_seated(rows, tol, look, textured_same, &BTreeMap::new())
}

/// [`coplanar`], each element in `seats` standing on its seats ([`seated`]).
pub fn coplanar_seated(
    rows: &Rows<'_>,
    tol: f64,
    look: &dyn Fn(&FinishKey) -> Result<Look>,
    textured_same: bool,
    seats: &BTreeMap<ElementId, Vec<Seat>>,
) -> Result<Vec<Outcome>> {
    let sliver = sliver_area(tol);
    let mut looks: BTreeMap<FinishKey, Look> = BTreeMap::new();
    let mut parts: Vec<Part> = Vec::new();
    let mut grid = Grid3::new(INDEX_CELL)?;
    for (k, (id, rs)) in rows.iter().enumerate() {
        let on = seats.get(id).map_or(&[][..], Vec::as_slice);
        for r in *rs {
            let poly = row_solid(r)?.polyhedron()?;
            grid.insert(parts.len(), poly.aabb()?.expand(tol)?)?;
            if !looks.contains_key(&r.finish) {
                looks.insert(r.finish.clone(), look(&r.finish)?);
            }
            parts.push(Part {
                element: k,
                seats: on,
                poly,
                name: row_name(r),
                finish: r.finish.clone(),
                tag: r.tag,
            });
        }
    }
    let mut found: BTreeMap<(usize, usize), Vec<(String, f64)>> = BTreeMap::new();
    for (i, j) in grid.pairs() {
        let (Some(a), Some(b)) = (parts.get(i), parts.get(j)) else {
            continue;
        };
        let (Some(la), Some(lb)) = (looks.get(&a.finish), looks.get(&b.finish)) else {
            continue;
        };
        if !counts(la, lb, textured_same) {
            continue;
        }
        if let Some(area) = seen_overlap(a, b, tol, sliver)? {
            let key = (a.element.min(b.element), a.element.max(b.element));
            found
                .entry(key)
                .or_default()
                .push((format!("{} and {}", a.name, b.name), area));
        }
    }
    let id = check_id(check::COPLANAR)?;
    let mut out = Vec::new();
    let mut offending = BTreeSet::new();
    for ((ka, kb), pairs) in &found {
        let (Some((ea, _)), Some((eb, _))) = (rows.get(*ka), rows.get(*kb)) else {
            continue;
        };
        offending.extend([*ka, *kb]);
        let message = format!(
            "{} part pairs of differing looks share a face plane within COPLANAR_TOL {tol} over more than {sliver} sq studs, \
             by area [{}]",
            pairs.len(),
            worst(pairs)
        );
        out.push(if ka == kb {
            Outcome::new(id.clone(), element(ea)?, false, &message)?
        } else {
            Outcome::between(id.clone(), element(ea)?, element(eb)?, false, &message)?
        });
    }
    for (k, (e, rs)) in rows.iter().enumerate() {
        if !offending.contains(&k) {
            let message = format!("{} parts, no coplanar overlapping faces of differing looks", rs.len());
            out.push(Outcome::new(id.clone(), element(e)?, true, &message)?);
        }
    }
    Ok(out)
}
