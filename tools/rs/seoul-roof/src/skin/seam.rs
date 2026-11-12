//! The crest seams (design decision 4, the user's "Seam along the crest"; b5's ruling 2): S's crease lines on the
//! beak-bridge rays only, the start and end rays of each `BridgeKind::Beak` bridge the Shell's window lays under an
//! inward step of a tower's outline, found exactly from `ShellData::creases` (never at every inner chain vertex, never
//! by a bend threshold; the return's J and E bridges, the K table's sectors and the edge eases add none). A strip a
//! seam crosses is split along the seam's ray, and a seam that ends inside a strip cuts it through.

use geom::Vec2;
use seoul_core::facts::shell::{BridgeKind, CreaseKind, CreaseLine, ShellData};

use crate::skin::consts::EPS;
use crate::skin::strip::{Line, Strip};

/// A crest seam: its tower, its ray's plan segment from the outline inward, and its crease's index.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Seam {
    /// The tower whose outline steps in.
    pub tower: usize,
    /// The ray's point on the outline.
    pub outer: Vec2,
    /// The ray's inner end.
    pub inner: Vec2,
    /// Its index in `ShellData::creases`.
    pub crease: usize,
}

/// The tower a crease bounds a beak bridge of, when it is one of a beak bridge's two rays.
#[must_use]
pub fn beak_tower(c: &CreaseLine) -> Option<usize> {
    match c.kind {
        CreaseKind::BridgeStart(BridgeKind::Beak { tower, .. })
        | CreaseKind::BridgeEnd(BridgeKind::Beak { tower, .. }) => Some(tower),
        _ => None,
    }
}

/// A crease's seam (its polyline's first and last points), when it has two.
#[must_use]
pub fn seam_of(index: usize, tower: usize, c: &CreaseLine) -> Option<Seam> {
    let (outer, inner) = (*c.polyline.first()?, *c.polyline.last()?);
    (outer != inner).then_some(Seam {
        tower,
        outer,
        inner,
        crease: index,
    })
}

/// Every crest seam of the Shell, in the creases' order: each beak bridge's two rays. The plates split at every seam;
/// the per-tower switch (`Kit.SeoulTowerKit.CREST_SEAM`) decides only whether a joint strip covers it.
#[must_use]
pub fn seams(shell: &ShellData) -> Vec<Seam> {
    shell
        .creases
        .iter()
        .enumerate()
        .filter_map(|(i, c)| beak_tower(c).and_then(|t| seam_of(i, t, c)))
        .collect()
}

/// Where the seam's ray line crosses the strip's two edge lines, when it crosses both.
#[must_use]
pub fn crossing(strip: &Strip, seam: &Seam) -> Option<[Vec2; 2]> {
    let d = seam.inner - seam.outer;
    let at = |l: &Line| -> Option<Vec2> {
        let den = d.cross(l.e);
        if den.abs() < EPS {
            return None;
        }
        let s = (l.o - seam.outer).cross(l.e) / den;
        Some(seam.outer + d * s)
    };
    at(&strip.edges[0]).zip(at(&strip.edges[1])).map(|(a, b)| [a, b])
}
