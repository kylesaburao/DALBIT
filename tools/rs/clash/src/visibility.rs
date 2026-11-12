//! The visibility classifier (`docs/ops/rules.md` "Construction architecture" point 4: a check counts only what can be
//! seen). A finding is hidden, and not counted, when:
//!
//! - **Same finish:** it is a coplanar pair and the two parts' finishes are equal; a textured finish's same-finish pair
//!   still counts only while [`Visibility::textured_same_finish_counts`] is on ([`TEXTURED_SAME_FINISH_COUNTS`]).
//! - **Buried:** its overlap box ([`overlap_box`], the part of the two parts' boxes they share) lies strictly inside a
//!   third part's solid (neither of the pair) whose finish is opaque: every corner of the box at least the check's
//!   tolerance inside every face plane of that part ([`buried_in`]). Strictly, so a coplanar patch flush with a
//!   cover's face, which still shows on that face, isn't buried. A cover must be an exact polyhedron (a block, wedge,
//!   hull or prism): a cylinder's prism and a round solid's box hold more than the solid does.
//!
//! One buried test, kept simple: an overlap behind an opaque face but not inside a solid, or inside the union of
//! several opaque parts but no single one, still counts. The predicates are the caller's (seoul-core's `Opaque` for
//! `opaque`), so this crate holds no finish table.

use geom::{Aabb3, Prepared, Vec3};

use crate::check::Kind;

/// Whether a coplanar pair of one textured finish counts. Off: the director's TestPlace2 trial, 2026-11-11: no
/// shimmer for Metal, Wood, Concrete, LeafyGrass, Slate. A call site can still turn it on
/// ([`Visibility::with_textured_same_finish_counts`]).
pub const TEXTURED_SAME_FINISH_COUNTS: bool = false;

/// Half of a span, for the midpoint where two boxes' spans don't meet.
const HALF: f64 = 0.5;

/// The caller's finish predicates and the textured switch (module doc).
pub struct Visibility<'a, F> {
    opaque: &'a dyn Fn(&F) -> bool,
    textured: &'a dyn Fn(&F) -> bool,
    textured_same_finish_counts: bool,
}

impl<'a, F> Visibility<'a, F> {
    /// The classifier with `opaque` (a finish that can bury: not transparent, not see-through, not self-lit) and
    /// `textured` (a material whose tiling could shimmer), the switch at [`TEXTURED_SAME_FINISH_COUNTS`].
    pub fn new(opaque: &'a dyn Fn(&F) -> bool, textured: &'a dyn Fn(&F) -> bool) -> Self {
        Self {
            opaque,
            textured,
            textured_same_finish_counts: TEXTURED_SAME_FINISH_COUNTS,
        }
    }

    /// The classifier with the textured switch set to `on`.
    #[must_use]
    pub fn with_textured_same_finish_counts(mut self, on: bool) -> Self {
        self.textured_same_finish_counts = on;
        self
    }

    /// Whether a textured same-finish coplanar pair counts.
    #[must_use]
    pub fn textured_same_finish_counts(&self) -> bool {
        self.textured_same_finish_counts
    }

    /// Whether `finish` can bury an overlap.
    #[must_use]
    pub fn is_opaque(&self, finish: &F) -> bool {
        (self.opaque)(finish)
    }

    /// Whether a finding of `kind` between finishes `a` and `b` is hidden by their being one finish (module doc).
    #[must_use]
    pub fn same_finish_hides(&self, kind: &Kind, a: &F, b: &F) -> bool
    where
        F: PartialEq,
    {
        matches!(kind, Kind::Coplanar { .. }) && a == b && !(self.textured_same_finish_counts && (self.textured)(a))
    }
}

/// The box two boxes share; on an axis where they don't meet (parts apart within a clearance) it is flat at the
/// middle of the gap.
#[must_use]
pub fn overlap_box(a: &Aabb3, b: &Aabb3) -> Aabb3 {
    let (lo, hi) = (a.min().max(b.min()), a.max().min(b.max()));
    let axis = |l: f64, h: f64| {
        if l <= h {
            (l, h)
        } else {
            ((l + h) * HALF, (l + h) * HALF)
        }
    };
    let (x, y, z) = (axis(lo.x, hi.x), axis(lo.y, hi.y), axis(lo.z, hi.z));
    let (min, max) = (Vec3::new(x.0, y.0, z.0), Vec3::new(x.1, y.1, z.1));
    // Each axis gives l <= h and both are finite (from finite boxes), so the box is valid; fall back to `a` only to
    // stay total.
    Aabb3::new(min, max).unwrap_or(*a)
}

/// Whether `region` lies at least `margin` inside `cover` on every face (module doc); false for a cover that isn't an
/// exact polyhedron.
#[must_use]
pub fn buried_in(region: &Aabb3, cover: &Prepared, margin: f64) -> bool {
    if !cover.solid().is_exact_polyhedron() {
        return false;
    }
    let (lo, hi) = (region.min(), region.max());
    let corners = [
        Vec3::new(lo.x, lo.y, lo.z),
        Vec3::new(hi.x, lo.y, lo.z),
        Vec3::new(lo.x, hi.y, lo.z),
        Vec3::new(hi.x, hi.y, lo.z),
        Vec3::new(lo.x, lo.y, hi.z),
        Vec3::new(hi.x, lo.y, hi.z),
        Vec3::new(lo.x, hi.y, hi.z),
        Vec3::new(hi.x, hi.y, hi.z),
    ];
    let faces = cover.bounding_polyhedron().faces();
    corners
        .iter()
        .all(|c| faces.iter().all(|f| f.normal.dot(*c) <= f.offset - margin))
}
