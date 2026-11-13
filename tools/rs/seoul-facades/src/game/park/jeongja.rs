//! The jeongja built as the Sky Garden's (brief 64 item 31.3.1), in place of the study's posts, roof and finial
//! (`lower::JEONGJA_SITES`), at the study's footprint, plinth and height: everything here is read from the study's
//! pieces in the built tower ([`Frame::of`]), so the plinth, the floor and the centre block stay as drawn and the roof
//! stands where the study's does.
//!
//! - **Posts:** each study post as a round post of its width and height.
//! - **Ceiling:** the study's oak ceiling as one square board of its reach and thickness.
//! - **Eave board and light line:** a square board under the roof from the study eave's foot to the pyramid's foot,
//!   as far out as the study's eave reaches along its straight runs, and the study's light line as four bars of its
//!   section on the board's edge.
//! - **Roof:** rings of wedges from the eave to the apex, flatter at the eave ([`ROOF_RUN`], [`ROOF_PITCH`], the Sky
//!   Garden's shares, their rise scaled to the study pyramid's top), giwa rows down each face inside the hips, a hip
//!   ridge up each corner from an upturned tip that ends where the study's lifted eave corner does, and a finial of two round lengths on the last ring, to the study
//!   finial's top at its width.
//!
//! [`jeongja`] gives the parts in the study's frame, each with the study piece it replaces and that piece's material;
//! `planting` places them in the pieces' own elements with the pieces' flags.

use geom::Vec3;

use super::pieces::{ParkBox, park_boxes};
use super::solids::Local;
use crate::lower::limits::EPS;
use crate::names::{Builder, Mat};
use crate::study::park::site;
use crate::study::{PieceTag, Prim, Tower};

/// Each roof ring's share of the eave's half size (`studio/context/skygarden_plan.py`'s `ROOF_RUN`); what they leave
/// is the flat the finial stands on.
pub const ROOF_RUN: [f64; 5] = [0.22, 0.22, 0.2, 0.18, 0.12];
/// Each ring's rise per stud of run before scaling to the study's height (`skygarden_plan.py`'s `ROOF_PITCH`).
pub const ROOF_PITCH: [f64; 5] = [0.35, 0.5, 0.7, 0.95, 1.25];
/// A giwa row's width and depth (`skygarden_plan.py`'s `ROOF["giwa_w"]`).
pub const GIWA_W: f64 = 0.35;
/// The giwa rows' spacing along the eave: twice the Sky Garden's (`ROOF["giwa_pitch"]`), a row to each second tile,
/// which keeps the roof within the part estimate.
pub const GIWA_PITCH: f64 = 1.6;
/// A hip ridge's width and depth (`ROOF["hip_w"]`).
pub const HIP_W: f64 = 0.6;
/// The finial's upper length's width over its lower's (`ROOF["finial"]`'s second radius over its first).
pub const FINIAL_TAPER: f64 = 0.7;
/// The finial's lower length's share of its height (`ROOF["finial"]`'s first height over the first two).
pub const FINIAL_FOOT: f64 = 0.4;

/// The tea table's row name: the study's centre block, lowered as drawn, which the jeongja's tablet place stands on
/// (`page::hooks::Hook::TabletPlace`, with the park's runtime hooks on).
pub const TEA_TABLE: &str = "TeaTable";

/// One rebuilt part: the part, the study piece it replaces and that piece's material.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rebuilt {
    /// The part, in the study's frame.
    pub part: Local,
    /// The study piece it replaces.
    pub tag: PieceTag,
    /// The piece's material.
    pub mat: Mat,
}

/// A study piece's extent in the study's frame, with its tag.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Extent {
    /// The piece (a primitive's first).
    pub tag: PieceTag,
    /// The low corner.
    pub lo: [f64; 3],
    /// The high corner.
    pub hi: [f64; 3],
}

impl Extent {
    fn of(tag: PieceTag, points: impl Iterator<Item = [f64; 3]>) -> Option<Self> {
        let mut out: Option<Self> = None;
        for p in points {
            let e = out.get_or_insert(Self { tag, lo: p, hi: p });
            for (k, v) in p.iter().enumerate() {
                e.lo[k] = e.lo[k].min(*v);
                e.hi[k] = e.hi[k].max(*v);
            }
        }
        out
    }

    fn grown(self, other: Self) -> Self {
        Self {
            tag: self.tag,
            lo: std::array::from_fn(|k| self.lo[k].min(other.lo[k])),
            hi: std::array::from_fn(|k| self.hi[k].max(other.hi[k])),
        }
    }

    /// Its half size across the ground about (`cx`, `cz`): the further of its reaches along x and z.
    fn half(&self, cx: f64, cz: f64) -> f64 {
        (self.hi[0] - cx)
            .max(cx - self.lo[0])
            .max(self.hi[2] - cz)
            .max(cz - self.lo[2])
    }
}

/// The jeongja as the study draws it, read from the built tower.
#[derive(Clone, Debug, PartialEq)]
pub struct Frame {
    /// Its centre across the ground (x, z).
    pub centre: [f64; 2],
    /// The oak floor.
    pub floor: ParkBox,
    /// The centre block (the tea table).
    pub block: ParkBox,
    /// The posts.
    pub posts: Vec<ParkBox>,
    /// The oak ceiling.
    pub ceiling: Extent,
    /// The eave's straight runs (the segments the corner lift doesn't raise).
    pub eave: Extent,
    /// The whole eave, its lifted corners included.
    pub eave_whole: Extent,
    /// The light line's straight runs.
    pub line: Extent,
    /// The light line's section: across and tall.
    pub line_section: [f64; 2],
    /// The pyramid's foot outline and height range.
    pub roof: Extent,
    /// The finial.
    pub finial: ParkBox,
}

impl Frame {
    /// The jeongja of `t`; `None` when the tower holds none (no park, or a piece missing).
    pub fn of(t: &Tower) -> Option<Self> {
        let boxes = park_boxes(t);
        let pick = |at: u32| boxes.iter().find(|b| b.site() == at).copied();
        let prisms = |at: u32| {
            t.prims.iter().find_map(|p| match p {
                Prim::Prism {
                    tag, pb, pt, y0, y1, ..
                } if tag.builder == Builder::Park && tag.site == at => Some((*tag, pb, pt, *y0, *y1)),
                _ => None,
            })
        };
        // A ring's straight runs: the segments whose tops are its lowest (the corner lift raises the others).
        let ring = |at: u32| {
            let all: Vec<Extent> = t
                .prims
                .iter()
                .filter_map(|p| match p {
                    Prim::RingSegment { tag, corners, .. } if tag.builder == Builder::Park && tag.site == at => {
                        Extent::of(*tag, corners.iter().copied())
                    }
                    _ => None,
                })
                .collect();
            let low = all.iter().map(|e| e.hi[1]).fold(f64::INFINITY, f64::min);
            let first = all.first()?.tag;
            let flat: Vec<Extent> = all.iter().copied().filter(|e| e.hi[1] <= low + EPS).collect();
            let one = *flat.first()?;
            let whole = flat.into_iter().reduce(Extent::grown)?;
            Some((
                Extent { tag: first, ..whole },
                one,
                all.into_iter().reduce(Extent::grown)?,
            ))
        };
        let (tag, pb, _, y0, y1) = prisms(site::ROOF)?;
        let roof = Extent::of(tag, pb.iter().map(|q| [q[0], y0, q[1]]))?;
        let roof = Extent {
            hi: [roof.hi[0], y1, roof.hi[2]],
            ..roof
        };
        let centre = [(roof.lo[0] + roof.hi[0]) / 2.0, (roof.lo[2] + roof.hi[2]) / 2.0];
        let (tag, pb, _, y0, y1) = prisms(site::ROOF_CEILING)?;
        let ceiling = Extent::of(tag, pb.iter().flat_map(|q| [[q[0], y0, q[1]], [q[0], y1, q[1]]]))?;
        let (eave, _, eave_whole) = ring(site::EAVE)?;
        // One straight segment of the line: its run is its long side, its section the other two.
        let (line, one, _) = ring(site::EAVE_LINE)?;
        let line_section = [
            (one.hi[0] - one.lo[0]).min(one.hi[2] - one.lo[2]),
            one.hi[1] - one.lo[1],
        ];
        Some(Self {
            centre,
            floor: pick(site::FLOOR)?,
            block: pick(site::CENTRE_BLOCK)?,
            posts: boxes.iter().filter(|b| b.site() == site::POSTS).copied().collect(),
            ceiling,
            eave,
            eave_whole,
            line,
            line_section,
            roof,
            finial: pick(site::FINIAL)?,
        })
    }

    /// The eave's half size: how far the study's eave reaches along its straight runs.
    pub fn eave_half(&self) -> f64 {
        self.eave.half(self.centre[0], self.centre[1])
    }

    /// The roof's rings from the eave to the top: each ring's half size and height, the first the eave's edge at the
    /// pyramid's foot, the last at the pyramid's top.
    pub fn rings(&self) -> Vec<[f64; 2]> {
        let a0 = self.eave_half();
        let rise: f64 = ROOF_RUN.iter().zip(ROOF_PITCH).map(|(d, p)| d * p).sum();
        let (y0, y1) = (self.roof.lo[1], self.roof.hi[1]);
        let mut out = vec![[a0, y0]];
        let (mut a, mut y) = (a0, y0);
        for (d, p) in ROOF_RUN.iter().zip(ROOF_PITCH) {
            a -= d * a0;
            y += d * p / rise * (y1 - y0);
            out.push([a, y]);
        }
        out
    }
}

/// The roof's four faces: the outward ground direction and the direction along the eave, the first two running the
/// rings' full outer width and the others the inner, so each corner is covered once.
const FACES: [([f64; 2], [f64; 2], bool); 4] = [
    ([0.0, 1.0], [1.0, 0.0], true),
    ([0.0, -1.0], [1.0, 0.0], true),
    ([1.0, 0.0], [0.0, 1.0], false),
    ([-1.0, 0.0], [0.0, 1.0], false),
];

/// The rebuilt jeongja's parts (module doc); none when `t` holds no jeongja.
pub fn jeongja(t: &Tower) -> Vec<Rebuilt> {
    let Some(f) = Frame::of(t) else {
        return Vec::new();
    };
    let [cx, cz] = f.centre;
    let at = |n: [f64; 2], along: [f64; 2], u: f64, d: f64, y: f64| {
        Vec3::new(cx + along[0] * u + n[0] * d, y, cz + along[1] * u + n[1] * d)
    };
    let mut out = Vec::new();
    let mut push =
        |part: Option<Local>, tag: PieceTag, mat: Mat| out.extend(part.map(|part| Rebuilt { part, tag, mat }));
    for p in &f.posts {
        let c = p.centre();
        let across = (p.hi[0] - p.lo[0]).min(p.hi[2] - p.lo[2]);
        let post = Local::disc(Vec3::new(c[0], c[1], c[2]), across, p.hi[1] - p.lo[1]);
        push(Some(post), p.tag, p.mat);
    }
    let square = |half: f64, y: [f64; 2]| Local::upright([cx - half, y[0], cz - half], [cx + half, y[1], cz + half]);
    let ceiling = square(f.ceiling.half(cx, cz), [f.ceiling.lo[1], f.ceiling.hi[1]]);
    push(Some(ceiling), f.ceiling.tag, Mat::Oak);
    let rings = f.rings();
    let (a0, y0) = (f.eave_half(), f.roof.lo[1]);
    push(Some(square(a0, [f.eave.lo[1], y0])), f.eave.tag, Mat::Giwa);
    // The light line: the study's section along each edge, the first two bars the full width.
    let outer = f.line.half(cx, cz);
    let inner = outer - f.line_section[0];
    let section = f.line_section;
    let mid_y = (f.line.lo[1] + f.line.hi[1]) / 2.0;
    for (n, along, full) in FACES {
        let reach = if full { outer } else { inner };
        let mid = (inner + outer) / 2.0;
        let bar = Local::bar(
            at(n, along, -reach, mid, mid_y),
            at(n, along, reach, mid, mid_y),
            section,
        );
        push(bar, f.line.tag, Mat::Line);
    }
    for (n, along, full) in FACES {
        for pair in rings.windows(2) {
            let [[ao, yo], [ai, yi]] = [pair[0], pair[1]];
            let run = 2.0 * if full { ao } else { ai };
            let (r, p, q) = (
                at(n, along, 0.0, ai, yo),
                at(n, along, 0.0, ao, yo),
                at(n, along, 0.0, ai, yi),
            );
            let axis = Vec3::new(along[0], 0.0, along[1]);
            push(Local::wedge(r, p, q, axis, run), f.roof.tag, Mat::Giwa);
            // Giwa rows down the slope, inside the hips, half sunk in the wedge.
            let lift = GIWA_W / 2.0;
            let mut u = -ai + GIWA_PITCH / 2.0;
            while u <= ai - GIWA_PITCH / 2.0 {
                let row = Local::bar(
                    at(n, along, u, ao, yo + lift),
                    at(n, along, u, ai, yi + lift),
                    [GIWA_W, GIWA_W],
                );
                push(row, f.roof.tag, Mat::Giwa);
                u += GIWA_PITCH;
            }
        }
    }
    // The hips: up each corner ring by ring, from an upturned tip that ends at the study's lifted corner's reach and
    // top.
    let lift = HIP_W / 2.0;
    for (sx, sz) in [(1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0), (1.0, -1.0)] {
        let corner = |a: f64, y: f64| Vec3::new(cx + sx * a, y + lift, cz + sz * a);
        let (reach, top) = (f.eave_whole.half(cx, cz) - lift, f.eave_whole.hi[1] - HIP_W);
        let tip = Local::bar(corner(reach.max(a0), top.max(y0)), corner(a0, y0), [HIP_W, HIP_W]);
        push(tip, f.eave.tag, Mat::Giwa);
        for pair in rings.windows(2) {
            let hip = Local::bar(
                corner(pair[0][0], pair[0][1]),
                corner(pair[1][0], pair[1][1]),
                [HIP_W, HIP_W],
            );
            push(hip, f.roof.tag, Mat::Giwa);
        }
    }
    // The finial's two round lengths on the last ring, to the study finial's top at its width.
    let fin = &f.finial;
    let foot = rings[rings.len() - 1][1];
    let across = (fin.hi[0] - fin.lo[0]).min(fin.hi[2] - fin.lo[2]);
    let c = fin.centre();
    let split = foot + (fin.hi[1] - foot) * FINIAL_FOOT;
    for (y, wide) in [([foot, split], across), ([split, fin.hi[1]], across * FINIAL_TAPER)] {
        let part = Local::disc(Vec3::new(c[0], (y[0] + y[1]) / 2.0, c[2]), wide, y[1] - y[0]);
        push(Some(part), fin.tag, fin.mat);
    }
    out
}
