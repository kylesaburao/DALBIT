//! The hall's inset joints (`super`'s module doc), each a strip of the facade kerb's joint finish laid on its host's
//! top through `game::strips` (sunk `Kit.Hall.JointSink` into the 0.1 paving, proud by the coplanar set, the set inside
//! the host's edges, at the hall's thinnest part `Kit.Detail.COPLANAR_SET`), and cut the set short of every row that
//! stands in its way (`strips::cut`):
//!
//! - **The paving** ([`DetailClass::PaveJoint`]): each floor slab takes joints `Kit.Detail.JOINT` wide both ways on the
//!   lattice's quarter lines ([`Grid`]: `Kit.Hall.PaveFlags` flags a bay each way, the facade's four panes a bay), so
//!   its flags line up with the courses on the lattice lines; a joint stops at whatever stands on the slab (a course, a
//!   bed, a column's stone, a court, the tower's stones).
//! - **The courses** ([`DetailClass::CourseJoint`]): each course takes a joint across it on each quarter line along its
//!   length, so it reads as stones a flag long, the paving's joints carried through it.
//! - **The kerb border** ([`DetailClass::BorderJoint`]): each border takes a joint across it on each line the facade's
//!   kerb on its face is jointed on (its kerb joints' and inner post shoes' lines, the facade table's rows), the kerb
//!   joint's own width, so the kerb's stones carry on into the border.
//!
//! A line nearer a host's end than half a flag (the paving and courses) leaves that end's stone whole, so no stone is a
//! sliver; a host square to J's axes takes joints, any other (a door court on its chamfer) none.

use std::collections::BTreeMap;

use seoul_core::finishes::FinishKey;

use super::{Around, Bounds, Ctx, DetailClass, DetailPart, around, axis_of, j_axis, near, of_solid};
use crate::Result;
use crate::game::hall::keys::{ClassId, HallKey, Sub};
use crate::game::junction::keys::{ClassId as JClass, Face as JFace, Group as JGroup, JunctionKey};
use crate::game::junction::table as junction_table;
use crate::game::park::solids::Local;
use crate::game::strips::{Face, Host, Keep, Lines, StripSpec, cut, strips_min};

/// The table's constants the lattice is drawn from: its first x line, and its pitch along x and z.
const LAT_X0: &str = "LAT_X0";
const LAT_DX: &str = "LAT_DX";
const LAT_DZ: &str = "LAT_DZ";
/// The lattice's z origin: J's frame stands on GUST's axis, which is a lattice line (a course runs on z = 0).
pub const LATTICE_Z0: f64 = 0.0;
/// J's x, up and z axes.
const X: usize = 0;
const UP: usize = 1;
const Z: usize = 2;
/// A half: an end stone at least half a flag long.
const HALF: f64 = 2.0;

/// The paving's quarter lines along J's x and z: a phase and a pitch each.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Grid {
    /// The x lines' phase and pitch.
    pub x: [f64; 2],
    /// The z lines'.
    pub z: [f64; 2],
}

impl Grid {
    /// The grid of the table's lattice, `flags` flags a bay each way.
    pub fn of(ctx: &Ctx<'_>) -> Result<Self> {
        let t = ctx.t;
        let flags = ctx.v.pave_flags;
        Ok(Self {
            x: [t.k(LAT_X0)?, t.k(LAT_DX)? / flags],
            z: [LATTICE_Z0, t.k(LAT_DZ)? / flags],
        })
    }

    /// The pitch along J's axis `axis` (x or z).
    #[must_use]
    pub fn pitch(&self, axis: usize) -> f64 {
        if axis == X { self.x[1] } else { self.z[1] }
    }

    /// The lines along J's axis `axis` from `lo` to `hi`.
    #[must_use]
    pub fn lines(&self, axis: usize, lo: f64, hi: f64) -> Vec<f64> {
        let [phase, pitch] = if axis == X { self.x } else { self.z };
        let first = ((lo - phase) / pitch).ceil() as i64;
        let last = ((hi - phase) / pitch).floor() as i64;
        (first..=last).map(|k| phase + k as f64 * pitch).collect()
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
    for (row, l) in ctx.of(ClassId::Floor) {
        let b = Bounds::of(l);
        let around = near(&all, &b, set, |a| {
            a.row.is_some_and(|r| ctx.t.pieces[r].class != ClassId::Floor)
        });
        for axis in [X, Z] {
            let lines = grid.lines(axis, b.lo[axis], b.hi[axis]);
            let lay = Lay {
                class: DetailClass::PaveJoint,
                row: *row,
                host: l,
                along: axis,
                lines: &lines,
                width: w,
                end: grid.pitch(axis) / HALF,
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
            end: grid.pitch(along) / HALF,
        };
        out.extend(lay.strips(ctx, &around, &finish)?);
    }
    let kerb = kerb_lines(jt, ctx.coplanar.tol);
    let kw = jt
        .built()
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
            end: ctx.coplanar.set + kw / HALF,
        };
        out.extend(lay.strips(ctx, &around, &finish)?);
    }
    Ok(out)
}

/// The lines the facade's kerb is jointed on, by face and J axis: each built kerb joint's and inner post shoe's centre
/// along x and along z, one line for rows within `tol` of one another (a joint's three rows).
fn kerb_lines(jt: &junction_table::JunctionTable, tol: f64) -> BTreeMap<JFace, [Vec<f64>; 3]> {
    let mut out: BTreeMap<_, [Vec<f64>; 3]> = BTreeMap::new();
    for p in jt
        .built()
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
    out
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
    /// The least a line stands off either end of the host along `along`.
    end: f64,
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
        let at: Vec<f64> = self
            .lines
            .iter()
            .map(|v| sign * (v - l.centre.to_array()[self.along]) + size / HALF)
            .filter(|o| *o >= self.end && *o <= size - self.end)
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
            for piece in cut(&s, axis_of(r), self.width, around, tol) {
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
