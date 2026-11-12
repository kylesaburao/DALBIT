//! The stadium's volume as the towers keep out of it (b3's `seoul_towers_stadium` on `b3-needle-roof` 21c54a0e4, read
//! from the committed pages; b6's call (b), brief 64 wave 4): [`Stadium::depth_in`], how far a point lies inside it.
//!
//! The volume is two parts, as b3's `depth_in`:
//! - the drum: inside the drum's outer line (`seoul_towers::drum_line::outer_line`) from the street
//!   (`RoofDims::STREET_Z`) up to the roof's top skin over the point, or the drum's top (the Stadium page's
//!   `interfaces.drumTop`) where no Roof row stands over it; across each joint span ([`JointSpan`]), from the street to
//!   the span's head, inside the glazed closure's outer face instead;
//! - the roof: where Roof rows stand over the point, from the lowest row's bottom to the highest row's top there, and
//!   no deeper than the point lies inside a row's upright faces (b3's roof part measures heights only, its slab having
//!   no sides inside the roof's plan; here a point on a Roof row's side face, where a piece cut against the
//!   `stadium-roof-skin` keep-out ends, stands 0 inside).
//!
//! The pages carry the Roof's rows, not its shell: the top skin over a point is the highest Roof row a vertical line
//! through it meets, and the underside the lowest (b3's underside is S less the roof's deepest member everywhere, so
//! between ribs this one is the deck's underside, higher than b3's).

use geom::{Aabb3, Solid, Vec2, Vec3};

use crate::keep::column::Columns;
use crate::keep::error::{KeepError, Result};

/// The stadium's volume (module doc).
#[derive(Clone, Debug)]
pub struct Stadium {
    drum: Vec<Vec2>,
    roof: Columns,
    drum_top: f64,
    street: f64,
    bounds: Aabb3,
    spans: Vec<JointSpan>,
}

/// A joint span, where the stadium's wall from the street to the span's head is b5's glazed closure, not the drum: its
/// bearings about the drum's centre (radians, `from` counter-clockwise to `to`), the closure's outer face's radius and
/// the span's head.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct JointSpan {
    /// The drum's centre.
    pub root: Vec2,
    /// The span's first bearing.
    pub from: f64,
    /// Its last, counter-clockwise from `from`.
    pub to: f64,
    /// The closure's outer face's radius (the drum seam).
    pub seam: f64,
    /// The span's head.
    pub head: f64,
}

impl JointSpan {
    /// How far the plan point `p` lies inside the closure's outer face, when it stands in the span's bearings.
    fn depth(&self, p: Vec2) -> Option<f64> {
        let d = p - self.root;
        let turn = std::f64::consts::TAU;
        let a = (d.y.atan2(d.x) - self.from).rem_euclid(turn);
        (a <= (self.to - self.from).rem_euclid(turn)).then(|| self.seam - d.length())
    }
}

impl Stadium {
    /// The volume of the drum's outer line `drum` (convex, counter-clockwise), the Roof's rows `roof`, the drum's top
    /// and the street. An error when the line has under three corners.
    pub fn new(drum: Vec<Vec2>, roof: &[Solid], drum_top: f64, street: f64) -> Result<Self> {
        let pts: Vec<Vec3> = drum.iter().map(|p| p.at_z(street)).collect();
        if pts.len() < 3 {
            return Err(KeepError::Input {
                what: "the drum's outer line",
                reason: format!("{} corners", pts.len()),
            });
        }
        let roof = Columns::new(roof)?;
        let mut bounds =
            Aabb3::from_points(&pts)?.union(&Aabb3::new(drum[0].at_z(street), drum[0].at_z(drum_top.max(street)))?);
        if let Some(b) = roof.bounds() {
            bounds = bounds.union(&b);
        }
        Ok(Self {
            drum,
            roof,
            drum_top,
            street,
            bounds,
            spans: Vec::new(),
        })
    }

    /// The volume with the joint spans `spans` (b6's ruling on brief 64 item 30.1): across each, from the street to
    /// the span's head, the wall is the closure's outer face in place of the drum's outer line.
    #[must_use]
    pub fn with_spans(mut self, spans: &[JointSpan]) -> Self {
        self.spans = spans.to_vec();
        self
    }

    /// A box holding the whole volume.
    #[must_use]
    pub fn bounds(&self) -> Aabb3 {
        self.bounds
    }

    /// The drum's outer line.
    #[must_use]
    pub fn drum(&self) -> &[Vec2] {
        &self.drum
    }

    /// The drum's top.
    #[must_use]
    pub fn drum_top(&self) -> f64 {
        self.drum_top
    }

    /// How far `p` lies inside the volume: the larger of its depths into the two parts, each the least of its plan
    /// depth (the drum's line; the Roof rows' upright faces) and its heights over the part's floor and under its top;
    /// 0 or less outside.
    pub fn depth_in(&self, p: Vec3) -> Result<f64> {
        let xy = p.plan();
        let over = self.roof.extent_at(xy)?;
        let ceiling = over.map_or(self.drum_top, |s| s.hi);
        let wall = self
            .spans
            .iter()
            .filter(|s| p.z <= s.head)
            .find_map(|s| s.depth(xy))
            .unwrap_or_else(|| plan_depth(&self.drum, xy));
        let drum = wall.min(p.z - self.street).min(ceiling - p.z);
        let roof = over.map_or(f64::NEG_INFINITY, |s| (p.z - s.lo).min(s.hi - p.z).min(s.side));
        Ok(drum.max(roof))
    }
}

/// How far `p` lies inside the convex counter-clockwise `poly` (negative outside): the least signed distance to its
/// edges' lines (`plan_depth`). An edge of no length is skipped.
#[must_use]
pub fn plan_depth(poly: &[Vec2], p: Vec2) -> f64 {
    let n = poly.len();
    let mut best = f64::INFINITY;
    for k in 0..n {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        let length = (b.x - a.x).hypot(b.y - a.y);
        if length > 0.0 {
            best = best.min(((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)) / length);
        }
    }
    best
}
