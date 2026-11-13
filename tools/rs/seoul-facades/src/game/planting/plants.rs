//! The study's blobs as plants: each blob classified by the game object [`blob_object`] gives it and grouped with its
//! parent plant, every blob in exactly one plant.
//!
//! - A `tree()` blob is a [`PlantKind::Tree`], a canopy blob an [`PlantKind::Umbrella`], each a plant of its own.
//! - A park blob is the Sky Garden's plant of its material: `pine` a pine's needle pad, `maple` a maple's leaf clump,
//!   `bamboo` a culm's crown, `azalea` an azalea, `rock` a rock. A park `green` blob is a green maple's clump or a green
//!   azalea (the study's `m[5] ? 'maple' : 'green'` and `k % 3 === 0 ? 'azalea' : 'green'`, html lines 1228 and 1235 at
//!   b6a96f5a4): it takes the kind of the coloured blobs its drawing call also drew, found by its site, so no html line
//!   is named here.
//! - A pine's pads and a maple's clumps hang on the study's trunk boxes (`trunk`, html lines 1223 and 1227): each goes to
//!   the park trunk nearest its centre across the ground, and one trunk's pads (or clumps) are one plant. Bamboo
//!   crowns, azaleas and rocks are a plant each.
//! - A pine's trunk leans to its highest pad and a bamboo crown stands on its culm's leaned top ([`super::stems`], which
//!   builds the trunks and culms in place of the study's upright boxes): a pine's [`Trunk::line`] is its leaning centre
//!   line, and a crown's [`Mass::centre`] is its blob's moved across the ground by its culm's lean at its height.

use std::collections::BTreeMap;

use geom::Vec3;

use super::stems::{culm_under, culms, pine_line};
use crate::lower::{GameObject, LowerError, blob_object};
use crate::names::{Builder, Mat};
use crate::study::{PieceTag, Tagged, Tower};
use crate::{FacadeError, Result};

/// The index of a box matrix's translation, x first (three.js's column-major `elements`).
const TRANSLATION: usize = 12;
/// The index of each of a box matrix's first three columns (its x, y and z axes, scaled by the box's size).
const COLUMNS: [usize; 3] = [0, 4, 8];

/// A plant kind: what replaces its blobs.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum PlantKind {
    /// A `tree()` blob: a terrace or plant-floor tree.
    Tree,
    /// A park pine: its needle pads.
    Pine,
    /// A park maple: its leaf clumps.
    Maple,
    /// A bamboo culm's crown.
    Bamboo,
    /// An azalea.
    Azalea,
    /// A rock.
    Rock,
    /// A terrace umbrella's canopy.
    Umbrella,
}

impl PlantKind {
    /// Its masses hang on a park trunk (a pine's pads, a maple's clumps).
    pub fn on_trunk(self) -> bool {
        matches!(self, Self::Pine | Self::Maple)
    }
}

/// One blob: its material, centre and semi-axes in the study's frame (the study scales a unit icosahedron by them), and
/// its tag.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Mass {
    /// Its material.
    pub mat: Mat,
    /// Its centre (a bamboo crown's follows its culm's lean, the module doc).
    pub centre: Vec3,
    /// Its semi-axes along the study's x, y (up) and z.
    pub semi: Vec3,
    /// The blob.
    pub tag: PieceTag,
}

impl Mass {
    /// The mass of a blob record (centre x, y, z, then scale x, y, z).
    pub fn of(mat: Mat, blob: &Tagged<[f64; 6]>) -> Self {
        let [cx, cy, cz, sx, sy, sz] = blob.piece;
        Self {
            mat,
            centre: Vec3::new(cx, cy, cz),
            semi: Vec3::new(sx, sy, sz),
            tag: blob.tag,
        }
    }
}

/// A park trunk: the study's upright box (`gbox`, html line 1163) and the centre line the game builds it on.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Trunk {
    /// Its axis across the ground: the study's x and z.
    pub axis: [f64; 2],
    /// Its foot and head, the study's y.
    pub span: [f64; 2],
    /// Its half width (the narrower of its two sides, halved).
    pub half: f64,
    /// Its centre line, foot to head: upright on its axis, or a pine's lean ([`super::stems::pine_line`]).
    pub line: [Vec3; 4],
}

impl Trunk {
    /// The trunk of a box matrix (a translation times a scale, `boxW`).
    pub fn of(m: &[f64; 16]) -> Self {
        let [sx, sy, sz] = COLUMNS.map(|c| Vec3::new(m[c], m[c + 1], m[c + 2]).length());
        let (x, y, z) = (m[TRANSLATION], m[TRANSLATION + 1], m[TRANSLATION + 2]);
        let span = [y - sy / 2.0, y + sy / 2.0];
        let mut trunk = Self {
            axis: [x, z],
            span,
            half: sx.min(sz) / 2.0,
            line: [Vec3::ZERO; 4],
        };
        trunk.line = pine_line(&trunk, [x, z]);
        trunk
    }

    /// The centre line's point at height `y`, held within its foot and head.
    pub fn at(&self, y: f64) -> Vec3 {
        let y = y.max(self.span[0]).min(self.span[1]);
        for pair in self.line.windows(2) {
            if let [a, b] = *pair
                && y <= b.y
            {
                let f = if b.y > a.y { (y - a.y) / (b.y - a.y) } else { 0.0 };
                return a.lerp(b, f);
            }
        }
        self.line[self.line.len() - 1]
    }

    /// The distance across the ground from its axis to `p`.
    pub fn reach(&self, p: Vec3) -> f64 {
        (p.x - self.axis[0]).hypot(p.z - self.axis[1])
    }
}

/// One plant: its kind, its blobs (at least one) and, for a pine or a maple, its trunk.
#[derive(Clone, Debug, PartialEq)]
pub struct Plant {
    /// The kind.
    pub kind: PlantKind,
    /// Its blobs, in the study's draw order.
    pub masses: Vec<Mass>,
    /// The trunk its masses hang on (a pine's or maple's).
    pub trunk: Option<Trunk>,
}

/// Every blob of `t` in exactly one plant: the single-blob plants in the tower's blob order, then each trunk's pine
/// and maple in trunk order. A blob no plant takes is an error ([`LowerError::Unmapped`]), never a skip.
pub fn plants(t: &Tower) -> Result<Vec<Plant>> {
    let trunks: Vec<Trunk> = t
        .boxes
        .get(Mat::Trunk)
        .unwrap_or_default()
        .iter()
        .filter(|b| b.tag.builder == Builder::Park)
        .map(|b| Trunk::of(&b.piece))
        .collect();
    let peers = site_kinds(t);
    let culms = culms(t);
    let mut out = Vec::new();
    let mut hung: BTreeMap<(usize, PlantKind), Vec<Mass>> = BTreeMap::new();
    for (mat, values) in t.blobs.iter() {
        for blob in values {
            let mut mass = Mass::of(mat, blob);
            let kind = kind_of(mat, &blob.tag, &peers)?;
            if kind == PlantKind::Bamboo
                && let Some(culm) = culm_under(&culms, mass.centre)
            {
                mass.centre += culm.offset_at(mass.centre.y);
            }
            if kind.on_trunk() {
                let at = nearest(&trunks, mass.centre).ok_or(LowerError::Unmapped {
                    tag: blob.tag,
                    why: "a pine pad or maple clump with no park trunk",
                })?;
                hung.entry((at, kind)).or_default().push(mass);
            } else {
                out.push(Plant {
                    kind,
                    masses: vec![mass],
                    trunk: None,
                });
            }
        }
    }
    for ((at, kind), masses) in hung {
        let mut trunk = trunks.get(at).copied();
        if kind == PlantKind::Pine
            && let Some(trunk) = trunk.as_mut()
            && let Some(top) = masses.iter().max_by(|a, b| a.centre.y.total_cmp(&b.centre.y))
        {
            trunk.line = pine_line(trunk, [top.centre.x, top.centre.z]);
        }
        out.push(Plant { kind, masses, trunk });
    }
    Ok(out)
}

/// The kind of one blob ([`blob_object`] first, so the kinds agree with the map report).
fn kind_of(mat: Mat, tag: &PieceTag, peers: &BTreeMap<u32, Vec<PlantKind>>) -> Result<PlantKind> {
    let unmapped = |why| FacadeError::from(LowerError::Unmapped { tag: *tag, why });
    match blob_object(mat, tag)?.0 {
        GameObject::Tree => Ok(PlantKind::Tree),
        GameObject::Umbrella => Ok(PlantKind::Umbrella),
        GameObject::SkyGardenPlant => match (coloured(mat), mat) {
            (Some(kind), _) => Ok(kind),
            (None, Mat::Green) => match peers.get(&tag.site).map(Vec::as_slice) {
                Some([kind]) => Ok(*kind),
                Some(_) => Err(unmapped("a park green blob whose site draws more than one plant")),
                None => Err(unmapped("a park green blob whose site draws no maple or azalea")),
            },
            (None, _) => Err(unmapped("a park blob of no Sky Garden plant")),
        },
        GameObject::Seal
        | GameObject::CoreShell
        | GameObject::PlinthBand
        | GameObject::DoorLeaves
        | GameObject::PineTrunk
        | GameObject::Culm
        | GameObject::SteppingStone
        | GameObject::Jeongja
        | GameObject::JunctionGlazing => Err(unmapped("a blob no plant replaces")),
    }
}

/// The plant a park blob's own material names (every park material but `green`).
fn coloured(mat: Mat) -> Option<PlantKind> {
    match mat {
        Mat::Pine => Some(PlantKind::Pine),
        Mat::Maple => Some(PlantKind::Maple),
        Mat::Bamboo => Some(PlantKind::Bamboo),
        Mat::Azalea => Some(PlantKind::Azalea),
        Mat::Rock => Some(PlantKind::Rock),
        _ => None,
    }
}

/// Each park site's plant kinds, from the blobs whose own material names one.
fn site_kinds(t: &Tower) -> BTreeMap<u32, Vec<PlantKind>> {
    let mut out: BTreeMap<u32, Vec<PlantKind>> = BTreeMap::new();
    for (mat, values) in t.blobs.iter() {
        let Some(kind) = coloured(mat) else { continue };
        for blob in values.iter().filter(|b| b.tag.builder == Builder::Park) {
            let kinds = out.entry(blob.tag.site).or_default();
            if !kinds.contains(&kind) {
                kinds.push(kind);
            }
        }
    }
    out
}

/// The trunk nearest `p` across the ground (the first of equals), if any.
fn nearest(trunks: &[Trunk], p: Vec3) -> Option<usize> {
    trunks
        .iter()
        .enumerate()
        .min_by(|(_, a), (_, b)| a.reach(p).total_cmp(&b.reach(p)))
        .map(|(i, _)| i)
}
