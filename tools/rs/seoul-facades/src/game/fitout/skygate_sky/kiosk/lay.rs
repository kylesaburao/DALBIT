//! Lays the kiosk's parts: each given in the house cart's plan terms (x, y and z as `Service.cart` draws them), moved
//! into the park by [`Lay`]'s offset (the park's own axes are the house plan's, unturned) and placed through the
//! tower's placement. Boxes, upright and leaning bars and cylinders, each one row (`pieces::Layer`'s rows, which lay
//! boxes only), and lights on them.
//!
//! A part the house draws thinner than the rows' least size (`lower::limits::MIN_THICKNESS`: the urns' taps, the drip
//! trays, the fabric, the glow strips) is drawn at that size about its own middle.

use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_core::rows::names::LIGHT_KIT;

use crate::Result;
use crate::game::{GameLight, GameRow, RowFlags};
use crate::lower::Placement;
use crate::lower::limits::MIN_THICKNESS;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::study::PieceTag;
use crate::study::park::PY;

/// The house plan's point moved into the park: x and y by the offset, z from the house's floor to the park's.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Offset {
    /// Added to a house plan x and y.
    pub xy: [f64; 2],
    /// The house floor's plan z.
    pub house_floor: f64,
    /// The park floor's park-local z.
    pub park_floor: f64,
}

impl Offset {
    /// The park-local point of the house point `p`.
    pub fn local(&self, p: [f64; 3]) -> [f64; 3] {
        [
            p[0] + self.xy[0],
            p[1] + self.xy[1],
            p[2] - self.house_floor + self.park_floor,
        ]
    }
}

/// The kiosk's rows and lights as they are laid.
pub struct Lay<'a> {
    place: &'a Placement,
    offset: Offset,
    source: PieceTag,
    /// The rows.
    pub rows: Vec<GameRow>,
    /// The lights.
    pub lights: Vec<GameLight>,
}

impl<'a> Lay<'a> {
    /// An empty kiosk placed by `place`, moved by `offset`, its rows' tags counting up from `source`.
    pub fn new(place: &'a Placement, offset: Offset, source: PieceTag) -> Self {
        Self {
            place,
            offset,
            source,
            rows: Vec::new(),
            lights: Vec::new(),
        }
    }

    /// The plan point of the house point `p`.
    fn point(&self, p: [f64; 3]) -> Vec3 {
        let [x, y, z] = self.offset.local(p);
        self.place.point([x, PY + z, -y])
    }

    /// The plan direction of the house direction `d`.
    fn dir(&self, d: Vec3) -> Vec3 {
        self.place.vector([d.x, d.z, -d.y])
    }

    /// Adds the solid of `shape` centred on the house point `centre` with house axes `u`, `v` (`w = u x v`) and sizes.
    fn add(
        &mut self,
        shape: Shape,
        centre: [f64; 3],
        uv: [Vec3; 2],
        size: [f64; 3],
        finish: &FinishKey,
        flags: RowFlags,
    ) -> Result<usize> {
        let k = self.rows.len();
        let tag = PieceTag {
            call: self.source.call.saturating_add(u32::try_from(k).unwrap_or(u32::MAX)),
            ..self.source
        };
        let (u, v) = (self.dir(uv[0]), self.dir(uv[1]));
        let solid = Solid {
            shape,
            centre: self.point(centre),
            axes: [u, v, u.cross(v)],
            size: size.map(|s| s.max(MIN_THICKNESS)),
        };
        self.rows.push(GameRow {
            part: PartRow::of(&solid, finish, tag)?,
            flags,
            name: None,
        });
        Ok(k)
    }

    /// The house box from `lo` to `hi`, square to the plan.
    pub fn block(&mut self, lo: [f64; 3], hi: [f64; 3], finish: &FinishKey, flags: RowFlags) -> Result<usize> {
        let centre = std::array::from_fn(|k| (lo[k] + hi[k]) / 2.0);
        let size = [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]];
        self.add(Shape::Box, centre, [Vec3::X, Vec3::Y], size, finish, flags)
    }

    /// The house box from `lo` to `hi` whose look (its `v`: a Seat's sitter's) is house plan +x.
    pub fn block_facing_x(&mut self, lo: [f64; 3], hi: [f64; 3], finish: &FinishKey, flags: RowFlags) -> Result<usize> {
        let centre = std::array::from_fn(|k| (lo[k] + hi[k]) / 2.0);
        // u x v is up: u = -y when v = +x.
        let size = [hi[1] - lo[1], hi[0] - lo[0], hi[2] - lo[2]];
        self.add(Shape::Box, centre, [-Vec3::Y, Vec3::X], size, finish, flags)
    }

    /// A bar between the house points `ends`, `along_v` thick along the house direction `v` (square to the run) and
    /// `across` the third way; nothing when the ends meet.
    pub fn bar(
        &mut self,
        ends: [[f64; 3]; 2],
        v: Vec3,
        along_v: f64,
        across: f64,
        finish: &FinishKey,
        flags: RowFlags,
    ) -> Result<Option<usize>> {
        let [a, b] = ends;
        let d = v3(b) - v3(a);
        let Ok(u) = d.normalise() else { return Ok(None) };
        let centre = std::array::from_fn(|k| (a[k] + b[k]) / 2.0);
        self.add(Shape::Box, centre, [u, v], [d.length(), along_v, across], finish, flags)
            .map(Some)
    }

    /// An upright cylinder of radius `r` on house plan (x, y) from `z0` to `z1`.
    pub fn cylinder(
        &mut self,
        xy: [f64; 2],
        z0: f64,
        z1: f64,
        r: f64,
        finish: &FinishKey,
        flags: RowFlags,
    ) -> Result<usize> {
        let centre = [xy[0], xy[1], (z0 + z1) / 2.0];
        self.add(
            Shape::Cyl,
            centre,
            [Vec3::Z, Vec3::X],
            [z1 - z0, 2.0 * r, 2.0 * r],
            finish,
            flags,
        )
    }

    /// A round bar of radius `r` from house point `a` to `b`; nothing when the ends meet.
    pub fn tube(
        &mut self,
        a: [f64; 3],
        b: [f64; 3],
        r: f64,
        finish: &FinishKey,
        flags: RowFlags,
    ) -> Result<Option<usize>> {
        let d = v3(b) - v3(a);
        let Ok(u) = d.normalise() else { return Ok(None) };
        let v = u.cross(Vec3::Z).normalise().unwrap_or(Vec3::X);
        let centre = std::array::from_fn(|k| (a[k] + b[k]) / 2.0);
        self.add(
            Shape::Cyl,
            centre,
            [u, v],
            [d.length(), 2.0 * r, 2.0 * r],
            finish,
            flags,
        )
        .map(Some)
    }

    /// A `Kit.Light` of `kind` on row `part`, on at build, without shadows.
    pub fn light(&mut self, part: usize, kind: &str) {
        let at = self.rows.get(part).map_or(Vec3::ZERO, |r| r.part.centre);
        self.lights.push(GameLight {
            class: format!("{LIGHT_KIT}{kind}"),
            part,
            face: String::new(),
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: String::new(),
            shadows: false,
            enabled: true,
            at,
        });
    }
}

/// A size drawn at least at the rows' least size: geometry that abuts a thin part lays it at this, so the part's
/// faces stay where its neighbours expect them.
pub fn least(v: f64) -> f64 {
    v.max(MIN_THICKNESS)
}

/// A point as a vector.
fn v3(p: [f64; 3]) -> Vec3 {
    Vec3::new(p[0], p[1], p[2])
}
