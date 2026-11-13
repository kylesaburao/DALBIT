//! Inset strips, the detail pass's one owner of them (brief 64 item 31.3): thin strips of another finish laid on one
//! face of an existing box (stone coursing, paving joints, pier joints, mass bands), each sunk into the box and
//! standing proud of its face by the coplanar set (`Kit.Detail.COPLANAR_SET`, [`Coplanar::set`]).
//!
//! [`strips`] takes the box ([`Host`]), the face and how the strips lie on it ([`StripSpec`]) and gives the strips as
//! solids in the host's frame, in line order; the caller gives each its element, finish and tag (a
//! [`super::DetailPart`]) and they become rows through [`super::detail_rows`].
//!
//! On the face, with `run` the host axis the strips run along and `across` the third:
//!
//! - **Lines:** a strip's centre line is measured across, from the face's low edge (the host's `-across` side):
//!   every multiple of a pitch ([`Lines::Pitch`]) or the offsets given ([`Lines::At`]).
//! - **Within the face:** every strip keeps the set inside each edge of the face, across and along its run, so none of
//!   its faces lies in the plane of one of the host's side faces.
//! - **Proud by the set:** its outer face stands the set outside the host's face, so the two are in no one plane, and
//!   it reaches [`StripSpec::sink`] into the host: its thickness is the sink plus the set.
//! - **No overlap:** two strips of one call never overlap (they may touch).
//!
//! Nothing is clamped, moved or dropped: a strip thinner than the lowering's limit ([`MIN_THICKNESS`], or the caller's
//! in [`strips_min`]) in thickness, width or run, one past the face, two that overlap, or a sink through the host is a
//! [`StripError`].
//!
//! **Keep-outs** ([`cut`]): a caller gives the solids that stand in a strip's way on the face (a bench's leg let into a
//! slab, a planter on a deck, a light line the show plays), each with the gap a strip keeps from it ([`Keep`]), and a
//! strip is laid in the lengths of its run that keep that gap: one strip where nothing stands, two either side of one
//! solid, and none where solids leave no length of at least its width. A strip so never enters another solid nor ends
//! in the plane of one of its faces.

use std::fmt;

use geom::frame::{Frame, RowAngles};
use geom::{Aabb3, Vec3};
use seoul_core::rows::Shape;

use crate::lower::limits::MIN_THICKNESS;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, limits::EPS};

/// One of a box's local axes (`lower::solid`'s `u`, `v`, `w`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Axis {
    /// `u`, along `sx`.
    U,
    /// `v`, along `sy`.
    V,
    /// `w`, along `sz`.
    W,
}

impl Axis {
    /// Its place in a solid's axes and sizes.
    pub const fn index(self) -> usize {
        match self {
            Self::U => 0,
            Self::V => 1,
            Self::W => 2,
        }
    }

    /// The axis that is neither `a` nor `b`; `None` when they are one axis.
    pub const fn third(a: Self, b: Self) -> Option<Self> {
        match (a, b) {
            (Self::U, Self::V) | (Self::V, Self::U) => Some(Self::W),
            (Self::U, Self::W) | (Self::W, Self::U) => Some(Self::V),
            (Self::V, Self::W) | (Self::W, Self::V) => Some(Self::U),
            _ => None,
        }
    }
}

/// A face of a box: the one whose outward normal is `normal`, or its opposite.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Face {
    /// The axis the face is square to.
    pub normal: Axis,
    /// Whether the face is on the axis's positive side.
    pub positive: bool,
}

/// The box the strips are laid on: its centre, local axes (unit, square, `u x v = w`) and sizes, in plan space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Host {
    /// The centre.
    pub centre: Vec3,
    /// The local axes `u`, `v`, `w`.
    pub axes: [Vec3; 3],
    /// The sizes along `u`, `v` and `w`.
    pub size: [f64; 3],
}

impl Host {
    /// The host a box solid is; any other shape is [`StripError::NotABox`].
    pub fn of_solid(solid: &Solid) -> Result<Self, StripError> {
        if solid.shape != Shape::Box {
            return Err(StripError::NotABox(solid.shape));
        }
        Ok(Self {
            centre: solid.centre,
            axes: solid.axes,
            size: solid.size,
        })
    }

    /// The host a box row is (a lowered row or a game row); any other shape is [`StripError::NotABox`].
    pub fn of_row(row: &PartRow) -> Result<Self, StripError> {
        if row.shape != Shape::Box {
            return Err(StripError::NotABox(row.shape));
        }
        let [yaw, pitch, roll] = row.angles;
        Ok(Self {
            centre: row.centre,
            axes: Frame::from_row(row.centre, RowAngles { yaw, pitch, roll }).axes(),
            size: [row.size.x, row.size.y, row.size.z],
        })
    }
}

/// Where the strips' centre lines lie across the face, from its low edge.
#[derive(Clone, Debug, PartialEq)]
pub enum Lines {
    /// Every multiple of this pitch that leaves a whole strip within the face.
    Pitch(f64),
    /// These offsets, in the order given.
    At(Vec<f64>),
}

/// How the strips lie on the host.
#[derive(Clone, Debug, PartialEq)]
pub struct StripSpec {
    /// The face they lie on.
    pub face: Face,
    /// The host axis they run along, in the face.
    pub run: Axis,
    /// Their centre lines.
    pub lines: Lines,
    /// A strip's width, across.
    pub width: f64,
    /// How far a strip reaches into the host behind its face.
    pub sink: f64,
}

/// A strip [`strips`] can't make.
#[derive(Clone, Debug, PartialEq)]
pub enum StripError {
    /// The host isn't a box.
    NotABox(Shape),
    /// The strips' run isn't an axis of the face (it is the face's normal).
    RunOffFace,
    /// A pitch with no length.
    Pitch(f64),
    /// A strip thinner than the lowering's limit.
    Thin {
        /// What is thin: its thickness, width or run.
        what: &'static str,
        /// The size.
        size: f64,
    },
    /// A sink as deep as the host or deeper: the strip would come out of its far face.
    Through {
        /// The sink.
        sink: f64,
        /// The host's size behind the face.
        depth: f64,
    },
    /// A strip not wholly within the face, the set inside its edges.
    Outside {
        /// The strip's offset.
        offset: f64,
        /// The lowest and highest offsets a strip of this width can take.
        within: [f64; 2],
    },
    /// Two strips that overlap.
    Overlap {
        /// The lower strip's offset.
        a: f64,
        /// The higher strip's.
        b: f64,
    },
}

impl fmt::Display for StripError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NotABox(shape) => write!(f, "an inset strip's host is a {shape:?}, not a box"),
            Self::RunOffFace => write!(f, "inset strips run along their face's normal"),
            Self::Pitch(pitch) => write!(f, "inset strips at a pitch of {pitch}"),
            Self::Thin { what, size } => write!(f, "an inset strip's {what} is {size}, under the lowering's limit"),
            Self::Through { sink, depth } => write!(f, "an inset strip sunk {sink} into a host {depth} deep"),
            Self::Outside { offset, within } => write!(
                f,
                "an inset strip at {offset} is off its face (a strip fits from {} to {})",
                within[0], within[1]
            ),
            Self::Overlap { a, b } => write!(f, "the inset strips at {a} and {b} overlap"),
        }
    }
}

impl std::error::Error for StripError {}

/// What is thin in a [`StripError::Thin`].
const THICKNESS: &str = "thickness";
/// See [`THICKNESS`].
const WIDTH: &str = "width";
/// See [`THICKNESS`].
const RUN: &str = "run";

/// `size` when it meets the thinnest part `min`.
fn not_thin(what: &'static str, size: f64, min: f64) -> Result<f64, StripError> {
    if size.is_nan() || size < min {
        return Err(StripError::Thin { what, size });
    }
    Ok(size)
}

/// The strips' offsets in line order, each within `within` and none overlapping another.
fn offsets(lines: &Lines, width: f64, within: [f64; 2]) -> Result<Vec<f64>, StripError> {
    let out = match lines {
        Lines::Pitch(pitch) => {
            if pitch.is_nan() || *pitch <= 0.0 {
                return Err(StripError::Pitch(*pitch));
            }
            let mut out = Vec::new();
            let mut k = 1.0;
            while pitch * k <= within[1] + EPS {
                out.push(pitch * k);
                k += 1.0;
            }
            out
        }
        Lines::At(at) => at.clone(),
    };
    for &offset in &out {
        if offset.is_nan() || offset < within[0] - EPS || offset > within[1] + EPS {
            return Err(StripError::Outside { offset, within });
        }
    }
    let mut sorted = out.clone();
    sorted.sort_by(f64::total_cmp);
    for pair in sorted.windows(2) {
        if let [a, b] = *pair
            && b - a < width - EPS
        {
            return Err(StripError::Overlap { a, b });
        }
    }
    Ok(out)
}

/// The inset strips of `spec` on `host` (module doc), in line order, each a box in the host's axes; `coplanar` gives
/// the set they stand proud by and keep inside the face's edges.
pub fn strips(host: &Host, spec: &StripSpec, coplanar: Coplanar) -> Result<Vec<Solid>, StripError> {
    strips_min(host, spec, coplanar, MIN_THICKNESS)
}

/// [`strips`] with the caller's thinnest part `min` in place of [`MIN_THICKNESS`], as `PartRow::of_min` takes it: the
/// hall's fit-out, whose minimum is `Kit.Detail.COPLANAR_SET`, read from Kit by the caller, so a joint can lie in its
/// 0.1 paving. Every other caller goes through [`strips`], unchanged.
pub fn strips_min(host: &Host, spec: &StripSpec, coplanar: Coplanar, min: f64) -> Result<Vec<Solid>, StripError> {
    let across = Axis::third(spec.face.normal, spec.run).ok_or(StripError::RunOffFace)?;
    let (n, r, a) = (spec.face.normal.index(), spec.run.index(), across.index());
    let set = coplanar.set;
    if spec.sink.is_nan() || spec.sink >= host.size[n] {
        return Err(StripError::Through {
            sink: spec.sink,
            depth: host.size[n],
        });
    }
    let thickness = not_thin(THICKNESS, spec.sink + set, min)?;
    let width = not_thin(WIDTH, spec.width, min)?;
    let run = not_thin(RUN, host.size[r] - 2.0 * set, min)?;
    let within = [set + width / 2.0, host.size[a] - set - width / 2.0];
    let side = if spec.face.positive { 1.0 } else { -1.0 };
    // The strip's outer face stands the set outside the host's face.
    let out = host.axes[n] * (side * (host.size[n] / 2.0 + set - thickness / 2.0));
    let mut size = [0.0; 3];
    (size[n], size[r], size[a]) = (thickness, run, width);
    Ok(offsets(&spec.lines, width, within)?
        .into_iter()
        .map(|offset| Solid {
            shape: Shape::Box,
            centre: host.centre + out + host.axes[a] * (offset - host.size[a] / 2.0),
            axes: host.axes,
            size,
        })
        .collect())
}

/// A box's corners.
const CORNERS: usize = 8;

/// A solid a strip keeps clear of ([`cut`]): its corners (a turned, round or sloped solid by its box) and the gap.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Keep {
    /// The corners, in plan space.
    pub corners: [Vec3; CORNERS],
    /// The least gap a strip keeps from it.
    pub clear: f64,
}

impl Keep {
    /// The box at `centre` with `axes` and `size`, kept `clear` of.
    fn of_box(centre: Vec3, axes: [Vec3; 3], size: [f64; 3], clear: f64) -> Self {
        let corners = std::array::from_fn(|i| {
            (0..axes.len()).fold(centre, |p, k| {
                let side = if i >> k & 1 == 1 { 1.0 } else { -1.0 };
                p + axes[k] * (side * size[k] / 2.0)
            })
        });
        Self { corners, clear }
    }

    /// A row's box, kept `clear` of.
    pub fn of_row(row: &PartRow, clear: f64) -> Self {
        let [yaw, pitch, roll] = row.angles;
        let axes = Frame::from_row(row.centre, RowAngles { yaw, pitch, roll }).axes();
        Self::of_box(row.centre, axes, [row.size.x, row.size.y, row.size.z], clear)
    }

    /// A solid's box, kept `clear` of.
    pub fn of_solid(solid: &Solid, clear: f64) -> Self {
        Self::of_box(solid.centre, solid.axes, solid.size, clear)
    }

    /// Its corners' bounds.
    pub fn bounds(&self) -> geom::Result<Aabb3> {
        Aabb3::from_points(&self.corners)
    }
}

/// `strip` (a box: one of [`strips`]'s, or any trim laid along a face) in the lengths of its run, its axis `run`,
/// that keep each solid of `around` its gap (module doc, "Keep-outs"), in run order: a solid that comes within its gap
/// of the strip across the run (along the strip's other two axes) takes the stretch of the run it covers, grown by the
/// gap at both ends, and a length no longer than `least` (a strip's width) by `tol` (the coplanar tolerance) is none.
/// A solid within `tol` of exactly its gap off the strip is not in its way, so a rounding never decides either.
pub fn cut(strip: &Solid, run: Axis, least: f64, around: &[Keep], tol: f64) -> Vec<Solid> {
    let r = run.index();
    let half = strip.size.map(|s| s / 2.0);
    let local = |p: Vec3, k: usize| (p - strip.centre).dot(strip.axes[k]);
    let mut taken: Vec<[f64; 2]> = around
        .iter()
        .filter_map(|keep| {
            let extent = |k: usize| {
                keep.corners
                    .iter()
                    .map(|p| local(*p, k))
                    .fold([f64::INFINITY, f64::NEG_INFINITY], |[lo, hi], x| [lo.min(x), hi.max(x)])
            };
            let near = (0..strip.axes.len()).filter(|k| *k != r).all(|k| {
                let [lo, hi] = extent(k);
                lo - keep.clear < half[k] - tol && hi + keep.clear > -half[k] + tol
            });
            let [lo, hi] = extent(r);
            near.then_some([lo - keep.clear, hi + keep.clear])
        })
        .collect();
    taken.sort_by(|a, b| a[0].total_cmp(&b[0]));
    // The free lengths between the taken stretches, low end first.
    let mut free = Vec::new();
    let mut from = -half[r];
    for [lo, hi] in taken {
        free.push([from, lo.min(half[r])]);
        from = from.max(hi);
    }
    free.push([from, half[r]]);
    free.into_iter()
        .filter(|[a, b]| b - a > least + tol)
        .map(|[a, b]| Solid {
            centre: strip.centre + strip.axes[r] * ((a + b) / 2.0),
            size: std::array::from_fn(|k| if k == r { b - a } else { strip.size[k] }),
            ..*strip
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use std::path::Path;

    use geom::Mat3;
    use kit::Kit;

    use super::*;
    use crate::lower::solid::cuboid;

    /// The tests' slack on lengths.
    const TOL: f64 = 1e-9;
    /// The host's sizes along `u`, `v` and `w`.
    const HOST: [f64; 3] = [40.0, 6.0, 24.0];
    /// The host's centre.
    const CENTRE: Vec3 = Vec3::new(1700.0, -230.0, 512.5);
    /// The host's turn about the vertical, degrees (a tower's yaw is never square to the plan).
    const YAW_DEG: f64 = 29.072;
    /// The strips' width, sink and pitch.
    const WIDTH: f64 = 0.4;
    const SINK: f64 = 0.3;
    const PITCH: f64 = 3.0;
    /// Every axis.
    const AXES: [Axis; 3] = [Axis::U, Axis::V, Axis::W];

    fn coplanar() -> Coplanar {
        let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
        Coplanar::read(&Kit::load(&repo).unwrap()).unwrap().0
    }

    /// A host turned about the vertical and tipped, so no axis is square to the plan.
    fn host() -> Host {
        let turn = Mat3::rotation_z(YAW_DEG.to_radians()) * Mat3::rotation_x(0.3);
        Host::of_solid(&cuboid(CENTRE, turn.column(0), turn.column(1), HOST)).unwrap()
    }

    fn spec(face: Face, run: Axis, lines: Lines) -> StripSpec {
        StripSpec {
            face,
            run,
            lines,
            width: WIDTH,
            sink: SINK,
        }
    }

    /// A strip's extent along each host axis, in the host's frame.
    fn local(host: &Host, s: &Solid) -> [[f64; 2]; 3] {
        assert_eq!(s.axes, host.axes);
        std::array::from_fn(|k| {
            let mid = (s.centre - host.centre).dot(host.axes[k]);
            [mid - s.size[k] / 2.0, mid + s.size[k] / 2.0]
        })
    }

    /// Every face of the host with each of its two runs.
    fn layouts() -> Vec<(Face, Axis)> {
        let mut out = Vec::new();
        for normal in AXES {
            for positive in [false, true] {
                for run in AXES.into_iter().filter(|r| *r != normal) {
                    out.push((Face { normal, positive }, run));
                }
            }
        }
        out
    }

    #[test]
    fn strips_lie_in_their_face_proud_by_the_set_and_apart() {
        let (host, v) = (host(), coplanar());
        for (face, run) in layouts() {
            let made = strips(&host, &spec(face, run, Lines::Pitch(PITCH)), v).unwrap();
            let (n, r) = (face.normal.index(), run.index());
            let a = Axis::third(face.normal, run).unwrap().index();
            let expected = ((HOST[a] - v.set - WIDTH / 2.0) / PITCH).floor() as usize;
            assert_eq!(made.len(), expected, "{face:?} {run:?}");
            let side = if face.positive { 1.0 } else { -1.0 };
            let mut last = f64::NEG_INFINITY;
            for s in &made {
                assert_eq!(s.shape, Shape::Box);
                let ext = local(&host, s);
                // Within the face's bounds, the set inside every edge.
                for k in [r, a] {
                    assert!(ext[k][0] >= -HOST[k] / 2.0 + v.set - TOL, "{face:?} {run:?} {ext:?}");
                    assert!(ext[k][1] <= HOST[k] / 2.0 - v.set + TOL, "{face:?} {run:?} {ext:?}");
                }
                // Proud of the face by exactly the set, and sunk behind it by the sink.
                let (outer, inner) = if face.positive {
                    (ext[n][1], ext[n][0])
                } else {
                    (ext[n][0], ext[n][1])
                };
                assert!(
                    (side * outer - HOST[n] / 2.0 - v.set).abs() <= TOL,
                    "{face:?} {run:?} {ext:?}"
                );
                assert!(
                    (HOST[n] / 2.0 - side * inner - SINK).abs() <= TOL,
                    "{face:?} {run:?} {ext:?}"
                );
                // None thinner than the lowering's limit.
                assert!(s.size.iter().all(|size| *size >= MIN_THICKNESS), "{s:?}");
                // No two overlap: in line order, each starts at or past the last one's end.
                assert!(ext[a][0] >= last - TOL, "{face:?} {run:?} {ext:?}");
                last = ext[a][1];
            }
        }
    }

    #[test]
    fn explicit_lines_come_in_the_order_given() {
        let (host, v) = (host(), coplanar());
        let face = Face {
            normal: Axis::V,
            positive: false,
        };
        let at = vec![20.0, 1.5, 7.25];
        let made = strips(&host, &spec(face, Axis::U, Lines::At(at.clone())), v).unwrap();
        let centres: Vec<f64> = made
            .iter()
            .map(|s| (s.centre - host.centre).dot(host.axes[Axis::W.index()]) + HOST[Axis::W.index()] / 2.0)
            .collect();
        assert_eq!(centres.len(), at.len());
        for (c, o) in centres.iter().zip(&at) {
            assert!((c - o).abs() <= TOL, "{centres:?}");
        }
    }

    #[test]
    fn a_host_row_reads_as_its_solid() {
        let solid = cuboid(CENTRE, host().axes[0], host().axes[1], HOST);
        let finish = seoul_core::finishes::FinishKey::parse(crate::game::park::stairs::CHEEK_FINISH).unwrap();
        let tag = crate::study::PieceTag {
            builder: crate::names::Builder::Gust,
            helper: crate::names::Helper::Inline,
            site: 0,
            call: 0,
        };
        let row = PartRow::of(&solid, &finish, tag).unwrap();
        let (of_row, of_solid) = (Host::of_row(&row).unwrap(), Host::of_solid(&solid).unwrap());
        assert!((of_row.centre - of_solid.centre).length() <= TOL);
        assert_eq!(of_row.size, of_solid.size);
        for (a, b) in of_row.axes.iter().zip(&of_solid.axes) {
            assert!((*a - *b).length() <= TOL, "{a:?} {b:?}");
        }
    }

    #[test]
    fn what_cant_be_made_is_an_error() {
        let (host, v) = (host(), coplanar());
        let face = Face {
            normal: Axis::W,
            positive: true,
        };
        let on = |lines: Lines| spec(face, Axis::U, lines);
        let within = [v.set + WIDTH / 2.0, HOST[Axis::V.index()] - v.set - WIDTH / 2.0];
        assert_eq!(
            strips(&host, &spec(face, Axis::W, Lines::Pitch(PITCH)), v),
            Err(StripError::RunOffFace)
        );
        assert_eq!(strips(&host, &on(Lines::Pitch(0.0)), v), Err(StripError::Pitch(0.0)));
        // A strip on the face's edge, and one past it.
        for offset in [WIDTH / 2.0, HOST[Axis::V.index()]] {
            assert_eq!(
                strips(&host, &on(Lines::At(vec![offset])), v),
                Err(StripError::Outside { offset, within })
            );
        }
        assert_eq!(
            strips(&host, &on(Lines::At(vec![3.0, 2.0 + WIDTH, 3.0 + WIDTH / 2.0])), v),
            Err(StripError::Overlap {
                a: 3.0,
                b: 3.0 + WIDTH / 2.0
            })
        );
        // Strips that touch are apart.
        assert_eq!(
            strips(&host, &on(Lines::At(vec![3.0, 3.0 + WIDTH])), v).unwrap().len(),
            2
        );
        let thin = StripSpec {
            width: MIN_THICKNESS / 2.0,
            ..on(Lines::Pitch(PITCH))
        };
        assert_eq!(
            strips(&host, &thin, v),
            Err(StripError::Thin {
                what: super::WIDTH,
                size: MIN_THICKNESS / 2.0
            })
        );
        let shallow = StripSpec {
            sink: 0.0,
            ..on(Lines::Pitch(PITCH))
        };
        assert_eq!(
            strips(&host, &shallow, v),
            Err(StripError::Thin {
                what: THICKNESS,
                size: v.set
            })
        );
        let through = StripSpec {
            sink: HOST[Axis::W.index()],
            ..on(Lines::Pitch(PITCH))
        };
        assert_eq!(
            strips(&host, &through, v),
            Err(StripError::Through {
                sink: HOST[Axis::W.index()],
                depth: HOST[Axis::W.index()]
            })
        );
        let wedge = Solid {
            shape: Shape::Wedge,
            ..cuboid(CENTRE, Vec3::X, Vec3::Y, HOST)
        };
        assert_eq!(Host::of_solid(&wedge), Err(StripError::NotABox(Shape::Wedge)));
    }

    /// A keep-out: a box at `at` along the strip's run (in the strip's frame), `size` along each strip axis.
    fn keep_on(strip: &Solid, at: [f64; 3], size: [f64; 3], clear: f64) -> Keep {
        let centre = (0..3).fold(strip.centre, |p, k| p + strip.axes[k] * at[k]);
        Keep::of_solid(&Solid { centre, size, ..*strip }, clear)
    }

    #[test]
    fn a_cut_strip_keeps_its_gap_from_each_solid_in_its_way() {
        let (host, v) = (host(), coplanar());
        let face = Face {
            normal: Axis::W,
            positive: true,
        };
        let spec = spec(face, Axis::U, Lines::At(vec![HOST[1] / 2.0]));
        let strip = strips(&host, &spec, v).unwrap()[0];
        let r = Axis::U.index();
        let run = strip.size[r];
        let clear = v.set;
        // Nothing in the way: the strip itself.
        assert_eq!(cut(&strip, Axis::U, WIDTH, &[], v.tol), vec![strip]);
        // A leg let into the face across the strip's middle: two lengths, each its gap short of the leg.
        let leg = 2.0;
        let middle = keep_on(&strip, [0.0, 0.0, 0.0], [leg, 4.0 * WIDTH, 2.0], clear);
        let two = cut(&strip, Axis::U, WIDTH, &[middle], v.tol);
        assert_eq!(two.len(), 2);
        for piece in &two {
            let mid = (piece.centre - strip.centre).dot(strip.axes[r]);
            let near = mid.abs() - piece.size[r] / 2.0;
            assert!((near - (leg / 2.0 + clear)).abs() < TOL, "{near}");
            assert!((piece.size[r] - (run / 2.0 - leg / 2.0 - clear)).abs() < TOL);
            assert_eq!((piece.axes, piece.shape), (strip.axes, strip.shape));
        }
        // A solid beside the strip, its gap off it across the run, takes nothing; nearer, it cuts.
        let off = WIDTH / 2.0 + clear + 1.0;
        let beside = keep_on(&strip, [0.0, off, 0.0], [leg, 2.0, 2.0], clear);
        assert_eq!(cut(&strip, Axis::U, WIDTH, &[beside], v.tol), vec![strip]);
        let touching = keep_on(&strip, [0.0, off - 2.0 * clear, 0.0], [leg, 2.0, 2.0], clear);
        assert_eq!(cut(&strip, Axis::U, WIDTH, &[touching], v.tol).len(), 2);
        // A solid near one end leaves one length; one over the whole run leaves none.
        let end = keep_on(&strip, [run / 2.0, 0.0, 0.0], [leg, 1.0, 1.0], clear);
        assert_eq!(cut(&strip, Axis::U, WIDTH, &[end], v.tol).len(), 1);
        let over = keep_on(&strip, [0.0, 0.0, 0.0], [run, 1.0, 1.0], clear);
        assert!(cut(&strip, Axis::U, WIDTH, &[over], v.tol).is_empty());
    }
}
