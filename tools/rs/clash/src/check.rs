//! The checks and their narrow phase: [`Check`] names a check and carries its tolerances (the caller's named values,
//! never this crate's), and [`part_finding`] is the exact test of one part pair.
//!
//! - [`Check::Contact`]: two parts overlapping deeper than `tol` (`keepout::clash_prepared`, the one overlap predicate
//!   placement and checks share: geom's SAT on prepared solids for flat-faced pairs, GJK otherwise) are an
//!   [`Kind::Overlap`]; two parts at most [`Check::reach`] apart without that (the larger of `clearance` and `tol`,
//!   by `geom::gjk::proximity_prepared`, exact for every solid kind) are a [`Kind::Touch`]. The tolerance holds both
//!   ways, so with a `clearance` of 0 (keepout's `CONTACT`) parts a lattice rounding apart still touch.
//! - [`Check::Coplanar`]: two flat-faced parts with faces facing the same way in one plane within `tol`, sharing more
//!   than `sliver` of area (`planar::coplanar_overlap`, z-fighting) are a [`Kind::Coplanar`]. A ball or capsule has no
//!   faces and is never coplanar; a cylinder is tested by its circumscribed prism, as the Python does.

use cache::FingerprintBuilder;
use geom::gjk::{Proximity, proximity_prepared};
use keepout::clash_prepared;
use planar::coplanar_overlap;
use serde::{Deserialize, Serialize};

use crate::error::{Result, non_negative};
use crate::model::Part;

/// [`Check::Contact`]'s name, in its cache entries.
pub const CONTACT_NAME: &str = "contact";
/// [`Check::Coplanar`]'s name, in its cache entries.
pub const COPLANAR_NAME: &str = "coplanar";
/// The gap of two parts that meet (GJK finds them overlapping, but no deeper than the tolerance).
pub const MEETING_GAP: f64 = 0.0;

/// A check and its tolerances (module doc).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Check {
    /// Parts that overlap or touch.
    Contact {
        /// Overlap at most this deep is touching, not an overlap (the generator's touching tolerance).
        tol: f64,
        /// Parts at most this far apart touch (keepout's `CONTACT` clearance, or the generator's own); never less than
        /// `tol`.
        clearance: f64,
    },
    /// Coplanar overlapping faces.
    Coplanar {
        /// How far b's face corners may lie off a's face's plane (`Kit.Detail.COPLANAR_TOL`).
        tol: f64,
        /// The least shared area that counts (`planar::sliver_area` of `tol`).
        sliver: f64,
    },
}

impl Check {
    /// The check's name ([`CONTACT_NAME`], [`COPLANAR_NAME`]).
    #[must_use]
    pub fn name(&self) -> &'static str {
        match self {
            Self::Contact { .. } => CONTACT_NAME,
            Self::Coplanar { .. } => COPLANAR_NAME,
        }
    }

    /// How far apart two parts may be and still give a finding: what the broad phase grows bounds by, and a contact's
    /// touching distance.
    #[must_use]
    pub fn reach(&self) -> f64 {
        match *self {
            Self::Contact { tol, clearance } => clearance.max(tol),
            Self::Coplanar { tol, .. } => tol,
        }
    }

    /// The tolerance a buried overlap must clear: its box lies at least this far inside its cover.
    #[must_use]
    pub fn tol(&self) -> f64 {
        match *self {
            Self::Contact { tol, .. } | Self::Coplanar { tol, .. } => tol,
        }
    }

    /// An error unless every tolerance is finite and at least zero.
    pub fn validate(&self) -> Result<()> {
        match *self {
            Self::Contact { tol, clearance } => {
                non_negative("Check::Contact tol", tol)?;
                non_negative("Check::Contact clearance", clearance)?;
            }
            Self::Coplanar { tol, sliver } => {
                non_negative("Check::Coplanar tol", tol)?;
                non_negative("Check::Coplanar sliver", sliver)?;
            }
        }
        Ok(())
    }

    /// The check's name and tolerances added to a fingerprint (a cached pair's key).
    #[must_use]
    pub fn add_to(&self, key: FingerprintBuilder) -> FingerprintBuilder {
        let key = key.str(self.name());
        match *self {
            Self::Contact { tol, clearance } => key.f64(tol).f64(clearance),
            Self::Coplanar { tol, sliver } => key.f64(tol).f64(sliver),
        }
    }
}

/// What the narrow phase found between two parts.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub enum Kind {
    /// Overlapping deeper than the tolerance; `depth` is GJK's penetration depth.
    Overlap {
        /// How deep, studs.
        depth: f64,
    },
    /// Touching or within the clearance; `gap` is the distance between them (0 when they meet).
    Touch {
        /// How far apart, studs.
        gap: f64,
    },
    /// Coplanar faces sharing `area`.
    Coplanar {
        /// The first overlapping face pair's area, square studs.
        area: f64,
    },
}

/// The narrow-phase test of parts `a` and `b` under `check` (module doc); `None` when they give no finding. The
/// coplanar test is one-sided (b's corners against a's plane), so callers pass each pair in one fixed order: the
/// run passes the lesser element (then the lesser part) as `a`.
pub fn part_finding<F>(a: &Part<F>, b: &Part<F>, check: &Check) -> Result<Option<Kind>> {
    match *check {
        Check::Contact { tol, .. } => Ok(match proximity_prepared(a.solid(), b.solid())? {
            Proximity::Apart(s) => (s.distance <= check.reach()).then_some(Kind::Touch { gap: s.distance }),
            Proximity::Overlapping(p) => Some(if clash_prepared(a.solid(), b.solid(), tol)? {
                Kind::Overlap { depth: p.depth }
            } else {
                Kind::Touch { gap: MEETING_GAP }
            }),
        }),
        Check::Coplanar { tol, sliver } => {
            if !(a.solid().is_faced() && b.solid().is_faced()) {
                return Ok(None);
            }
            let found = coplanar_overlap(
                a.solid().bounding_polyhedron(),
                b.solid().bounding_polyhedron(),
                tol,
                sliver,
            )?;
            Ok(found.map(|area| Kind::Coplanar { area }))
        }
    }
}
