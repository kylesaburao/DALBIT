//! A mouth's two ends as Stadium's forks read them (`seoul_stadium_wall_forks_geom.end_face` and `beam_of`'s
//! `spring_from` and `spring_to`): [`MouthEnd`] per end of a [`Mouth`], the `end_details` of its [`MouthPlan`]
//! (`seoul_core::facts::mouth`).
//!
//! Where the beam's own rows stop ([`end_face`]): the end plate's outer face at a spring with its plate, and at a
//! meeting end (no plate) the middle of its level wedge's vertical leg, from its top corner `u` down to its foot `f`.
//! The springer's underside starts at the first wedge's foot (`spring_from`) and the springing length's at the second's
//! (`spring_to`).
//!
//! [`MouthPlan`]: seoul_core::facts::mouth::MouthPlan

use geom::Vec3;
use seoul_core::facts::mouth::{EndRole, MouthEnd, WedgeLegs};

use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::{BeamEnd, Role, Wedge};
use crate::edges::mouth::Mouth;

/// The springer's wedges an end needs: the level wedge first, then the one under the springing length.
const SPRINGER_WEDGES: usize = 2;

/// An end's role as the forks read it: a plate at either spring, none where the mouth runs on into its return.
#[must_use]
pub fn role(r: Role) -> EndRole {
    match r {
        Role::EdgeL | Role::EdgeR => EndRole::Plate,
        Role::Meet => EndRole::Meet,
    }
}

/// The springer's two wedges, the level one first; an error for an end without them.
fn springer(e: &BeamEnd) -> Result<[&Wedge; SPRINGER_WEDGES]> {
    match e.wedges.as_slice() {
        [level, rising] => Ok([level, rising]),
        _ => Err(EdgesError::ZeroLength("a mouth end's springer wedges")),
    }
}

/// `end_face`: where the beam's own rows stop at end `e`, at its axis height (module doc).
pub fn end_face(e: &BeamEnd) -> Result<Vec3> {
    if e.role != Role::Meet {
        return Ok(e.face);
    }
    let [level, _] = springer(e)?;
    Ok((level.u + level.f) * 0.5)
}

/// End `e` as the forks read it.
pub fn mouth_end(e: &BeamEnd) -> Result<MouthEnd> {
    let [level, rising] = springer(e)?;
    Ok(MouthEnd {
        role: role(e.role),
        face: end_face(e)?,
        spring_from: level.f,
        spring_to: rising.f,
        wedges: e.wedges.iter().map(|w| WedgeLegs { u: w.u, f: w.f }).collect(),
    })
}

/// A mouth's two ends as the forks read them, seat k's first.
pub fn end_details(m: &Mouth) -> Result<[MouthEnd; 2]> {
    Ok([mouth_end(&m.ends[0])?, mouth_end(&m.ends[1])?])
}
