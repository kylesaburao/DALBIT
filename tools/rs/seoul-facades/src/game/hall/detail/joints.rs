//! The hall's inset joints (`super`'s module doc), each a strip of the facade kerb's joint finish laid on its host's
//! top through `game::strips` (sunk `Kit.Hall.JointSink` into the 0.1 paving, proud by the coplanar set, the set inside
//! the host's edges, at the hall's thinnest part `Kit.Detail.COPLANAR_SET`), and cut the set short of every row that
//! stands in its way (`strips::cut`):
//!
//! - **The paving** ([`DetailClass::PaveJoint`]): each floor slab takes joints `Kit.Detail.JOINT` wide both ways on the
//!   grid the courses make ([`Grid`]): each span between two course lines parted into equal flags, as near the
//!   lattice's bay over `Kit.Hall.PaveFlags` (the facade's four panes a bay) as a whole number of them comes, and flags
//!   of that pitch past the outermost courses; a joint stops at whatever stands on the slab (a course, a bed, a
//!   column's stone, a court, the tower's stones).
//! - **The courses** ([`DetailClass::CourseJoint`]): each course takes a joint across it on each grid line along its
//!   length, so it reads as stones a flag long, the paving's joints carried through it.
//! - **The kerb border** ([`DetailClass::BorderJoint`]): each border takes a joint across it on each line the facade's
//!   kerb on its face is jointed on (its kerb joints' and inner post shoes' lines, the facade table's rows), the kerb
//!   joint's own width, so the kerb's stones carry on into the border.
//!
//! A line nearer a host's end than half a flag (the paving and courses) leaves that end's stone whole, so no stone is a
//! sliver, unless another floor slab carries the paving on past that end; a joint a row cuts shorter than half a
//! course's width (`K.COURSE_W`) is a stub between two rows and is not laid. A host square to J's axes takes joints,
//! any other (a door court on its chamfer) none.

use std::collections::BTreeMap;

use seoul_core::finishes::FinishKey;

use super::{Around, Bounds, Ctx, DetailClass, DetailPart, FACADE, around, axis_of, j_axis, near, of_solid};
use crate::Result;
use crate::game::hall::keys::{ClassId, HallKey, Sub};
use crate::game::junction::keys::{ClassId as JClass, Face as JFace, Group as JGroup, JunctionKey};
use crate::game::junction::table as junction_table;
use crate::game::park::solids::Local;
use crate::game::strips::{Face, Host, Keep, Lines, StripSpec, cut, strips_min};

/// The table's constants the lattice is drawn from: its pitch along x and z.
const LAT_DX: &str = "LAT_DX";
const LAT_DZ: &str = "LAT_DZ";
/// The table's course width.
const COURSE_W: &str = "COURSE_W";
/// J's x, up and z axes.
const X: usize = 0;
const UP: usize = 1;
const Z: usize = 2;
/// A half: an end stone at least half a flag long.
const HALF: f64 = 2.0;

/// The paving's joint lines along J's x and z ([`Grid::of`]).
#[derive(Clone, Debug, PartialEq)]
pub struct Grid {
    /// The course lines along each J axis (x and z; up unused), low to high.
    pub courses: [Vec<f64>; 3],
    /// The flag pitch along each.
    pub pitch: [f64; 3],
}

impl Grid {
    /// The grid of the table's courses: along each of J's x and z, the courses' centre lines across it (a course
    /// running along z gives an x line), and a flag pitch of the lattice's bay over `Kit.Hall.PaveFlags`.
    pub fn of(ctx: &Ctx<'_>) -> Result<Self> {
        let t = ctx.t;
        let flags = ctx.v.pave_flags;
        let mut courses: [Vec<f64>; 3] = Default::default();
        for (_, l) in ctx.of(ClassId::Course) {
            let b = Bounds::of(l);
            let across = if b.hi[X] - b.lo[X] >= b.hi[Z] - b.lo[Z] { Z } else { X };
            courses[across].push(f64::midpoint(b.lo[across], b.hi[across]));
        }
        for c in &mut courses {
            c.sort_by(f64::total_cmp);
            c.dedup_by(|a, b| (*a - *b).abs() <= ctx.coplanar.tol);
        }
        Ok(Self {
            courses,
            pitch: [t.k(LAT_DX)? / flags, 0.0, t.k(LAT_DZ)? / flags],
        })
    }

    /// The joint lines along J's axis `axis` (x or z) from `lo` to `hi`: the course lines, the lines that part each
    /// span between two course lines into the whole number of equal flags nearest the pitch, and lines at the pitch
    /// past the outermost course lines.
    #[must_use]
    pub fn lines(&self, axis: usize, lo: f64, hi: f64) -> Vec<f64> {
        let (c, pitch) = (&self.courses[axis], self.pitch[axis]);
        let (Some(first), Some(last)) = (c.first(), c.last()) else {
            return Vec::new();
        };
        let mut out = Vec::new();
        // The lines at the pitch from a course line outward, as far as the span asked for reaches.
        let beyond = |from: f64, step: f64, out: &mut Vec<f64>| {
            let mut v = from + step;
            while (step < 0.0 && v >= lo) || (step > 0.0 && v <= hi) {
                out.push(v);
                v += step;
            }
        };
        beyond(*first, -pitch, &mut out);
        for pair in c.windows(2) {
            let [a, b] = [pair[0], pair[1]];
            let n = ((b - a) / pitch).round().max(1.0);
            out.extend((0..n as i64).map(|k| a + k as f64 * (b - a) / n));
        }
        out.push(*last);
        beyond(*last, pitch, &mut out);
        out.retain(|v| *v >= lo && *v <= hi);
        out.sort_by(f64::total_cmp);
        out
    }
}

/// Every joint of the hall (module doc).
pub fn joints(ctx: &Ctx<'_>) -> Result<Vec<DetailPart>> {
    let grid = Grid::of(ctx)?;
    let jt = junction_table::table()?;
    let finish = jt.class(JClass::KerbJoint)?.finish.clone();
    let w = ctx.v.joint_w;
    let mut out = Vec::new();
    let all = around(ctx);
    let set = ctx.coplanar.set;
    let least = ctx.t.k(COURSE_W)? / HALF;
    let slabs: Vec<Bounds> = ctx.of(ClassId::Floor).map(|(_, l)| Bounds::of(l)).collect();
    for (row, l) in ctx.of(ClassId::Floor) {
        let b = Bounds::of(l);
        let around = near(&all, &b, set, |a| {
            a.row.is_some_and(|r| ctx.t.pieces[r].class != ClassId::Floor)
        });
        for axis in [X, Z] {
            let lines = grid.lines(axis, b.lo[axis], b.hi[axis]);
            // Half a flag off an end where the paving stops; the strips' own margin where another slab carries it on.
            let end = |low: bool| {
                let carried = slabs.iter().any(|o| abuts(&b, o, axis, low, ctx.coplanar.tol));
                if carried {
                    set + w / HALF
                } else {
                    grid.pitch[axis] / HALF
                }
            };
            let lay = Lay {
                class: DetailClass::PaveJoint,
                row: *row,
                host: l,
                along: axis,
                lines: &lines,
                width: w,
                ends: [end(true), end(false)],
                least,
            };
            out.extend(lay.strips(ctx, &around, &finish)?);
        }
    }
    for (row, l) in ctx.of(ClassId::Course) {
        let b = Bounds::of(l);
        let along = if b.hi[X] - b.lo[X] >= b.hi[Z] - b.lo[Z] { X } else { Z };
        let around = near(&all, &b, set, |a: &Around| a.row != Some(*row));
        let lines = grid.lines(along, b.lo[along], b.hi[along]);
        let lay = Lay {
            class: DetailClass::CourseJoint,
            row: *row,
            host: l,
            along,
            lines: &lines,
            width: w,
            ends: [grid.pitch[along] / HALF; 2],
            least,
        };
        out.extend(lay.strips(ctx, &around, &finish)?);
    }
    let kerb = kerb_lines(jt, ctx.coplanar.tol)?;
    let kw = jt
        .built_for(FACADE)?
        .find(|p| p.class == JClass::KerbJoint)
        .map_or(w, |p| p.size[0]);
    for (row, l) in ctx.of(ClassId::Border) {
        let HallKey::Hall {
            sub: Some(Sub::Face(face)),
            ..
        } = ctx.t.pieces[*row].key
        else {
            continue;
        };
        let b = Bounds::of(l);
        let along = if b.hi[X] - b.lo[X] >= b.hi[Z] - b.lo[Z] { X } else { Z };
        let lines: Vec<f64> = kerb.get(&face).map(|f| f[along].clone()).unwrap_or_default();
        let around = near(&all, &b, set, |a: &Around| a.row != Some(*row));
        let lay = Lay {
            class: DetailClass::BorderJoint,
            row: *row,
            host: l,
            along,
            lines: &lines,
            width: kw,
            ends: [ctx.coplanar.set + kw / HALF; 2],
            least: kw,
        };
        out.extend(lay.strips(ctx, &around, &finish)?);
    }
    Ok(out)
}

/// The lines the facade's kerb is jointed on, by face and J axis: each built kerb joint's and inner post shoe's centre
/// along x and along z, one line for rows within `tol` of one another (a joint's three rows).
fn kerb_lines(jt: &junction_table::JunctionTable, tol: f64) -> Result<BTreeMap<JFace, [Vec<f64>; 3]>> {
    let mut out: BTreeMap<_, [Vec<f64>; 3]> = BTreeMap::new();
    for p in jt
        .built_for(FACADE)?
        .filter(|p| matches!(p.class, JClass::KerbJoint | JClass::Shoe))
    {
        let JunctionKey::Element {
            group: JGroup::Bay,
            face,
        } = p.key
        else {
            continue;
        };
        let lines = out.entry(face).or_default();
        for axis in [X, Z] {
            lines[axis].push(p.centre[axis]);
        }
    }
    for lines in out.values_mut() {
        for l in lines.iter_mut() {
            l.sort_by(f64::total_cmp);
            l.dedup_by(|a, b| (*a - *b).abs() <= tol);
        }
    }
    Ok(out)
}

/// Whether `o` carries `b` on past its low (`low`) or high end along J's axis `axis`: its face there touches `b`'s,
/// within `tol`, over some of `b`'s width and height.
fn abuts(b: &Bounds, o: &Bounds, axis: usize, low: bool, tol: f64) -> bool {
    let touch = if low {
        (o.hi[axis] - b.lo[axis]).abs() <= tol
    } else {
        (o.lo[axis] - b.hi[axis]).abs() <= tol
    };
    touch
        && (0..3)
            .filter(|i| *i != axis)
            .all(|i| b.hi[i].min(o.hi[i]) - b.lo[i].max(o.lo[i]) > tol)
}

/// One host's joints on one family of lines.
struct Lay<'a> {
    /// Their class.
    class: DetailClass,
    /// The host's row.
    row: usize,
    /// The host.
    host: &'a Local,
    /// The J axis the lines are measured along (the strips run across it).
    along: usize,
    /// The lines, J coordinates along `along`.
    lines: &'a [f64],
    /// A joint's width.
    width: f64,
    /// The least a line stands off the host's low and high ends along `along`.
    ends: [f64; 2],
    /// The shortest joint kept where rows cut one: a shorter length is a stub between two rows, not a flag's edge.
    least: f64,
}

impl Lay<'_> {
    /// The joints, cut round `around`.
    fn strips(&self, ctx: &Ctx<'_>, around: &[Keep], finish: &FinishKey) -> Result<Vec<DetailPart>> {
        let tol = ctx.coplanar.tol;
        let l = self.host;
        let axes: Vec<Option<usize>> = l.axes.iter().map(|a| j_axis(*a, tol)).collect();
        let (Some(a), Some(n)) = (
            axes.iter().position(|x| *x == Some(self.along)),
            axes.iter().position(|x| *x == Some(UP)),
        ) else {
            return Ok(Vec::new());
        };
        let Some(r) = (0..3).find(|k| *k != a && *k != n) else {
            return Ok(Vec::new());
        };
        let sign = l.axes[a].to_array()[self.along];
        let size = l.size[a];
        let b = Bounds::of(l);
        let at: Vec<f64> = self
            .lines
            .iter()
            .filter(|v| **v >= b.lo[self.along] + self.ends[0] && **v <= b.hi[self.along] - self.ends[1])
            .map(|v| sign * (v - l.centre.to_array()[self.along]) + size / HALF)
            .collect();
        if at.is_empty() {
            return Ok(Vec::new());
        }
        let spec = StripSpec {
            face: Face {
                normal: axis_of(n),
                positive: l.axes[n].y > 0.0,
            },
            run: axis_of(r),
            lines: Lines::At(at),
            width: self.width,
            sink: ctx.v.joint_sink,
        };
        let host = Host {
            centre: l.centre,
            axes: l.axes,
            size: l.size,
        };
        let mut out = Vec::new();
        for s in strips_min(&host, &spec, ctx.coplanar, ctx.coplanar.set)? {
            for piece in cut(&s, axis_of(r), self.least, around, tol) {
                out.push(DetailPart {
                    class: self.class,
                    hosts: vec![self.row],
                    local: of_solid(&piece),
                    finish: finish.clone(),
                });
            }
        }
        Ok(out)
    }
}
