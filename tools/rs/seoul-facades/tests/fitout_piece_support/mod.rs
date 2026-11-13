//! Shared by the shared pieces' tests (`fitout_piece_<name>.rs`): the house values from the checkout's Kit, a source
//! tag, finish keys, the frames, a piece's makeup by kind ([`Kinds`]), and the footprint, Seat and yaw-turn checks.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use geom::frame::row_rotation;
use geom::{Mat3, RowAngles, Vec3};
use kit::Kit;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues};
use seoul_facades::names::{Builder, Helper};
use seoul_facades::study::PieceTag;

/// Positions and directions agree to this.
pub const EPS: f64 = 1e-9;
/// A half and a middle.
pub const HALF: f64 = 0.5;
/// A quarter turn, degrees.
pub const QUARTER: f64 = 90.0;
/// Finish keys the pieces take (any palette keys, one per role).
pub const FRAME: &str = "P:Oak";
pub const TRIM: &str = "P:Brass";
pub const SEAT: &str = "P:Walnut";
pub const PIPING: &str = "P:BlackStone";
pub const THROW: &str = "P:Glass";
/// The unturned frame at the plan origin.
pub const LOCAL: Frame = Frame {
    origin: Vec3::ZERO,
    yaw: 0.0,
};

/// The checkout's Kit.
pub fn kit() -> Kit {
    let repo = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Kit::load(&repo).unwrap()
}

/// The house values.
pub fn values() -> PieceValues {
    PieceValues::read(&kit()).unwrap().0
}

/// The source tag a piece's rows take.
pub fn source() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call: 10,
    }
}

/// A frame at a moved origin, turned `yaw` degrees.
pub fn moved(yaw: f64) -> Frame {
    Frame {
        origin: Vec3::new(40.0, -12.0, 3.0),
        yaw,
    }
}

/// A row's plan rotation: its columns the part's `u`, `v` and `w` axes.
fn rotation(angles: [f64; 3]) -> Mat3 {
    let [yaw, pitch, roll] = angles;
    row_rotation(RowAngles { yaw, pitch, roll })
}

/// A piece's rows by kind.
#[derive(Debug, Default)]
pub struct Kinds {
    /// Rows flagged Seat.
    pub seats: usize,
    /// Rows players pass through (Kit's `decor`).
    pub decor: usize,
    /// Rows with an axis neither level nor plumb (a leaning throw).
    pub tilted: usize,
    /// Every row's shape.
    pub shapes: Vec<Shape>,
}

impl Kinds {
    /// The kinds of `out`'s rows.
    pub fn of(out: &PieceOut) -> Self {
        let mut k = Self::default();
        for r in &out.rows {
            k.seats += usize::from(r.flags.seat);
            k.decor += usize::from(!r.flags.collide);
            let m = rotation(r.part.angles);
            let leaning = (0..3).any(|j| {
                let z = m.column(j).z.abs();
                z > EPS && z < 1.0 - EPS
            });
            k.tilted += usize::from(leaning);
            k.shapes.push(r.part.shape);
        }
        k
    }

    /// The rows of `shape`.
    pub fn of_shape(&self, shape: Shape) -> usize {
        self.shapes.iter().filter(|s| **s == shape).count()
    }
}

/// The corners of a row's box (a Cyl's or Ball's bounding box), in plan.
fn corners(centre: Vec3, size: Vec3, angles: [f64; 3]) -> Vec<Vec3> {
    let m = rotation(angles);
    let mut out = Vec::new();
    for a in [-HALF, HALF] {
        for b in [-HALF, HALF] {
            for c in [-HALF, HALF] {
                out.push(centre + m * Vec3::new(a * size.x, b * size.y, c * size.z));
            }
        }
    }
    out
}

/// Every corner of every row of `out` between `lo` and `hi`.
pub fn inside(out: &PieceOut, lo: Vec3, hi: Vec3) {
    for (k, r) in out.rows.iter().enumerate() {
        for p in corners(r.part.centre, r.part.size, r.part.angles) {
            let ok = p.x >= lo.x - EPS
                && p.y >= lo.y - EPS
                && p.z >= lo.z - EPS
                && p.x <= hi.x + EPS
                && p.y <= hi.y + EPS
                && p.z <= hi.z + EPS;
            assert!(ok, "row {k} ({:?}) corner {p:?} outside {lo:?} to {hi:?}", r.part.shape);
        }
    }
}

/// Every Seat of `out` has its top at the seat's height over `frame`'s floor and looks along the frame's local y.
pub fn seats_at_the_seat(out: &PieceOut, v: &PieceValues, frame: &Frame) {
    for r in out.rows.iter().filter(|r| r.flags.seat) {
        let top = r.part.centre.z + r.part.size.z * HALF;
        assert!(
            (top - (frame.origin.z + v.seat_z)).abs() < EPS,
            "a Seat's top at the seat"
        );
        assert!(
            (rotation(r.part.angles).column(1) - frame.y()).length() < EPS,
            "a Seat looks along local y"
        );
    }
}

/// `turned` is `still` turned a quarter about `origin`: each row's centre and axes turned, nothing else changed.
pub fn turned_a_quarter(still: &PieceOut, turned: &PieceOut, origin: Vec3) {
    let quarter = |d: Vec3| Vec3::new(-d.y, d.x, d.z);
    assert_eq!(still.rows.len(), turned.rows.len());
    assert_eq!(still.lights, turned.lights);
    for (a, b) in still.rows.iter().zip(&turned.rows) {
        let want = origin + quarter(a.part.centre - origin);
        assert!(
            (b.part.centre - want).length() < EPS,
            "{:?} to {:?}",
            a.part.centre,
            b.part.centre
        );
        let (ra, rb) = (rotation(a.part.angles), rotation(b.part.angles));
        for j in 0..3 {
            assert!((rb.column(j) - quarter(ra.column(j))).length() < EPS, "axis {j}");
        }
        assert!((a.part.size - b.part.size).length() < EPS);
        assert_eq!(
            (a.flags, a.part.shape, &a.part.finish),
            (b.flags, b.part.shape, &b.part.finish)
        );
    }
}
