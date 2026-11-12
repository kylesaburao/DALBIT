//! The boundary members round the lattice as the Python stands them in (`seoul_roof_ribs_layout.Members`,
//! [`Members::stand_ins`]): plumb boxes under each spine and each chord of the mouths', returns' and tower edges'
//! chains, their inner faces `EDGE_W` or `TOWER_EDGE_W` inside the chain.
//!
//! The stand-ins are the members until the spines' and edges' `structure` keep-outs land (packages P9 and P10); the
//! frames read only their faces' planes and solids, so the real members replace them here.

use geom::pymath::dist;
use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::unit2;
use seoul_roofshell::{ShellData, ShellEval};

use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::joint::{Section, at, py_max, py_min};
use crate::lattice::lines::{BoundKind, BoundRef};
use crate::ribs::face::{Face, FaceKind, Placed, Plane, box_solid, plumb};

/// A chord of an edge chain and its member's faces.
#[derive(Clone, Debug, PartialEq)]
pub struct Chord {
    /// Its plan start.
    pub a: Vec2,
    /// Its plan end.
    pub b: Vec2,
    /// Its member's inner face (the outer `far`), with the member's solid.
    pub face: Face,
}

/// One chain's chords: a mouth's, a tower edge's or a return's.
#[derive(Clone, Debug, PartialEq)]
pub struct Chain {
    /// What it runs along.
    pub of: BoundRef,
    /// Its chords.
    pub chords: Vec<Chord>,
}

/// The distance from plan point `x` to the segment ab (`_seg_distance`).
#[must_use]
pub fn seg_distance(a: Vec2, b: Vec2, x: Vec2) -> f64 {
    let e = b - a;
    let ll = e.x * e.x + e.y * e.y;
    let u = if ll < EPS {
        0.0
    } else {
        py_max(0.0, py_min(1.0, ((x.x - a.x) * e.x + (x.y - a.y) * e.y) / ll))
    };
    dist(x, Vec2::new(a.x + u * e.x, a.y + u * e.y))
}

/// Each chord of an edge chain and its member's faces: the outer on the chord, the inner `depth` inside
/// (`_chain_faces`).
fn chain_faces(root: Vec2, chain: &[Vec2], depth: f64, of: BoundRef) -> Result<Vec<(Vec2, Vec2, Face)>, RoofError> {
    let mut out = Vec::new();
    for w in chain.windows(2) {
        let (a, b) = (w[0], w[1]);
        if dist(a, b) <= EPS {
            continue;
        }
        let d = unit2(b - a, "a chain's chord")?;
        let mut m = Vec3::new(-d.y, d.x, 0.0);
        if m.x * (root.x - a.x) + m.y * (root.y - a.y) < 0.0 {
            m = m * -1.0;
        }
        let q = a.at_z(0.0);
        let face = Face {
            near: Plane {
                q: at(q, &[(m, depth)]),
                m,
            },
            far: Some(Plane { q, m }),
            kind: FaceKind::Bound(of.kind),
            key: of.key,
            more: Vec::new(),
            solids: Vec::new(),
            sides: Vec::new(),
        };
        out.push((a, b, face));
    }
    Ok(out)
}

/// The boundary members round the lattice (`Members`): the faces a rib end stops at and the solids it lands on.
#[derive(Clone, Debug, PartialEq)]
pub struct Members {
    /// The root (plan).
    pub root: Vec2,
    /// Each spine's bearing, by seat.
    pub angles: Vec<f64>,
    /// Each spine's section, by seat.
    pub spines: Vec<Section>,
    /// Each spine's foot on its tower edge, by seat.
    pub feet: Vec<Vec2>,
    /// Each spine's stand-in, by seat.
    pub spine_boxes: Vec<Shape>,
    /// The chains in the Python's order: per seat its mouth, its tower edge, then its return.
    pub chains: Vec<Chain>,
    /// The chords' stand-ins, chains in (kind name, key) order.
    pub chord_boxes: Vec<Shape>,
    /// The spines' then the chords' stand-ins, placed.
    pub placed: Vec<Placed>,
    /// A chord within this of a rib's end lends its planes to the end's face.
    pub reach: f64,
}

impl Members {
    /// The Python's stand-ins on `sh` with each spine's section (module doc).
    pub fn stand_ins(sh: &ShellData, spines: &[Section]) -> Result<Self, RoofError> {
        let depth = |kind: BoundKind| match kind {
            BoundKind::Tower => RoofDims::TOWER_EDGE_H,
            _ => RoofDims::EDGE_H,
        };
        let mut spine_boxes = Vec::with_capacity(spines.len());
        let mut feet = Vec::with_capacity(spines.len());
        for (i, s) in spines.iter().enumerate() {
            let foot = sh.spine_foot(i)?;
            spine_boxes.push(plumb(sh, foot, sh.root, s.w, s.h)?);
            feet.push(foot);
        }
        let mut chains = Vec::new();
        for k in 0..sh.seats.len() {
            let mouth: Vec<Vec2> = sh
                .mouth(k, RoofDims::EDGE_SAMPLES as usize)?
                .iter()
                .map(|p| p.plan())
                .collect();
            let mut lists = vec![(BoundKind::Mouth, mouth, RoofDims::EDGE_W)];
            lists.push((BoundKind::Tower, sh.tower_edge(k)?, RoofDims::TOWER_EDGE_W));
            if let Some(ret) = sh.return_edge(k) {
                lists.push((BoundKind::Return, ret.to_vec(), RoofDims::EDGE_W));
            }
            for (kind, chain, width) in lists {
                let of = BoundRef { kind, key: k };
                let chords = chain_faces(sh.root, &chain, width, of)?
                    .into_iter()
                    .map(|(a, b, face)| Chord { a, b, face })
                    .collect();
                chains.push(Chain { of, chords });
            }
        }
        let mut order: Vec<usize> = (0..chains.len()).collect();
        order.sort_by_key(|&i| (chains[i].of.kind.py_name(), chains[i].of.key));
        let mut chord_boxes = Vec::new();
        for i in order {
            let kind = chains[i].of.kind;
            for chord in &mut chains[i].chords {
                let b = chord_box(sh, chord, depth(kind))?;
                chord.face.solids = vec![box_solid(&b)];
                chord_boxes.push(b);
            }
        }
        let placed = spine_boxes.iter().chain(&chord_boxes).map(Placed::of).collect();
        Ok(Self {
            root: sh.root,
            angles: sh.seats.iter().map(|s| s.truss.angle).collect(),
            spines: spines.to_vec(),
            feet,
            spine_boxes,
            chains,
            chord_boxes,
            placed,
            reach: RoofDims::RIB_W + RoofDims::RIB_H + py_max(RoofDims::EDGE_W, RoofDims::TOWER_EDGE_W),
        })
    }

    /// Spine i's side face toward the plan point `x` (`spine_face`).
    pub fn spine_face(&self, i: usize, x: Vec2) -> Result<Face, RoofError> {
        let (Some(&a), Some(sec), Some(b)) = (self.angles.get(i), self.spines.get(i), self.spine_boxes.get(i)) else {
            return Err(RoofError::Rib("a spine face of no seat"));
        };
        let (u, p) = (Vec3::new(a.cos(), a.sin(), 0.0), Vec3::new(-a.sin(), a.cos(), 0.0));
        let rel = Vec3::new(x.x - self.root.x, x.y - self.root.y, 0.0);
        let side = if u.cross(rel).z >= 0.0 { 1.0 } else { -1.0 };
        let m = p * side;
        Ok(Face {
            near: Plane {
                q: at(self.root.at_z(0.0), &[(m, sec.w / 2.0)]),
                m,
            },
            far: None,
            kind: FaceKind::Bound(BoundKind::Spine),
            key: i,
            more: Vec::new(),
            solids: vec![box_solid(b)],
            sides: Vec::new(),
        })
    }

    /// The face of member `bound` a rib line meets near the plan point `x`, on the side of the plan point `inside`
    /// (`face`): a chord's face carries the inner faces of every other chord within [`Members::reach`] of `x`.
    pub fn face(&self, bound: BoundRef, x: Vec2, inside: Vec2) -> Result<Face, RoofError> {
        if bound.kind == BoundKind::Spine {
            return self.spine_face(bound.key, inside);
        }
        let chain = self
            .chains
            .iter()
            .position(|c| c.of == bound)
            .ok_or(RoofError::Rib("a rib ends at no member's chain"))?;
        let mut best: Option<(usize, f64)> = None;
        for (i, c) in self.chains[chain].chords.iter().enumerate() {
            let d = seg_distance(c.a, c.b, x);
            if best.is_none_or(|(_, b)| d < b) {
                best = Some((i, d));
            }
        }
        let (pick, _) = best.ok_or(RoofError::Rib("a rib ends at an empty chain"))?;
        let mut face = self.chains[chain].chords[pick].face.clone();
        let mut more_solids = Vec::new();
        for (ci, c) in self.chains.iter().enumerate() {
            for (i, chord) in c.chords.iter().enumerate() {
                if (ci, i) != (chain, pick) && seg_distance(chord.a, chord.b, x) <= self.reach {
                    face.more.push(chord.face.near);
                    more_solids.extend(chord.face.solids.iter().cloned());
                }
            }
        }
        face.solids.extend(more_solids);
        Ok(face)
    }
}

/// A chord's member stand-in: plumb, between its inner and outer faces (`chord_box`).
fn chord_box(sh: &ShellData, c: &Chord, depth: f64) -> Result<Shape, RoofError> {
    let f = &c.face;
    let inset = f.far.map_or(0.0, |far| (far.q - f.near.q).dot(f.near.m) / 2.0);
    let c0 = Vec2::new(c.a.x - f.near.m.x * inset, c.a.y - f.near.m.y * inset);
    let c1 = Vec2::new(c.b.x - f.near.m.x * inset, c.b.y - f.near.m.y * inset);
    plumb(sh, c0, c1, 2.0 * inset.abs(), depth)
}
