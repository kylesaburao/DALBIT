//! The crest seams (design decision 4, the user's "Seam along the crest"; b5's ruling 2 and the director's P15 stop
//! gate, 2026-11-12): a seam at every inward step of every tower's outline, found geometrically as a run of the tower
//! edge chain's reflex vertices (the chain turning clockwise as it runs counter-clockwise round the root, by more than
//! a float's collinearity, [`EPS`]), on the start and end rays of whichever outline-window bridge covers the run (a
//! beak or the return's J), taken exactly from `ShellData::creases`; never at every inner chain vertex, never by a bend
//! threshold. A strip a seam reaches is laid on the domain's two sides of the seam's line ([`sides`]), so each side
//! ends at the seam as at any boundary (decision 12's end pieces).

use geom::Vec2;
use seoul_core::facts::shell::{BridgeKind, CreaseKind, CreaseLine, ShellData};
use seoul_roofshell::ShellEval;
use seoul_roofshell::turn::ccw_from;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::skin::consts::EPS;
use crate::skin::courses::clip;
use crate::skin::strip::Strip;

/// An inward step of a tower's outline: its tower and its run of reflex vertices in the edge chain.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Step {
    /// The tower.
    pub tower: usize,
    /// The run's first vertex.
    pub first: usize,
    /// Its last.
    pub last: usize,
}

/// A crest seam: its tower, its ray's plan segment from the outline inward, and its crease's index.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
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

/// Whether the chain turns clockwise at b, between a and c, by more than a float's collinearity.
fn reflex(a: Vec2, b: Vec2, c: Vec2) -> bool {
    match ((b - a).normalise(), (c - b).normalise()) {
        (Ok(u), Ok(v)) => u.cross(v) < -EPS,
        _ => false,
    }
}

/// Every inward step of every tower edge chain: its runs of consecutive reflex vertices, in chain order.
#[must_use]
pub fn steps(shell: &ShellData) -> Vec<Step> {
    let mut out: Vec<Step> = Vec::new();
    for (tower, e) in shell.edges.iter().enumerate() {
        for (v, w) in e.chain.windows(3).enumerate() {
            if !reflex(w[0], w[1], w[2]) {
                continue;
            }
            let vertex = v + 1;
            match out.last_mut() {
                Some(s) if s.tower == tower && s.last + 1 == vertex => s.last = vertex,
                _ => out.push(Step {
                    tower,
                    first: vertex,
                    last: vertex,
                }),
            }
        }
    }
    out
}

/// The outline-window bridges covering a step: those whose bearing arc holds one of its vertices.
pub fn covering(shell: &ShellData, step: &Step) -> Result<Vec<BridgeKind>, RoofError> {
    let chain = &shell
        .edges
        .get(step.tower)
        .ok_or(RoofError::Fact("a crest step's tower has no edge"))?
        .chain;
    let run = chain
        .get(step.first..=step.last)
        .ok_or(RoofError::Fact("a crest step runs past its chain"))?;
    let mut out = Vec::new();
    for b in &shell.bridges {
        let holds = run.iter().any(|p| ccw_from(b.start, shell.bearing(*p)) <= b.width);
        if holds && !out.contains(&b.kind) {
            out.push(b.kind);
        }
    }
    Ok(out)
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

/// Every crest seam of the Shell, in the creases' order: the start and end rays of each bridge covering a step, a
/// ray two neighbouring bridges share (one's end on the other's start) once.
pub fn seams(shell: &ShellData) -> Result<Vec<Seam>, RoofError> {
    let mut kinds: Vec<(usize, BridgeKind)> = Vec::new();
    for s in steps(shell) {
        for k in covering(shell, &s)? {
            if !kinds.contains(&(s.tower, k)) {
                kinds.push((s.tower, k));
            }
        }
    }
    let mut out: Vec<Seam> = Vec::new();
    for (i, c) in shell.creases.iter().enumerate() {
        let (CreaseKind::BridgeStart(k) | CreaseKind::BridgeEnd(k)) = c.kind else {
            continue;
        };
        let Some(&(tower, _)) = kinds.iter().find(|x| x.1 == k) else {
            continue;
        };
        if let Some(s) = seam_of(i, tower, c)
            && !out.iter().any(|o| o.outer == s.outer && o.inner == s.inner)
        {
            out.push(s);
        }
    }
    Ok(out)
}

/// Where the seam's line crosses the strip's centre line, as a t on it; None when they run parallel.
pub fn crossing_t(strip: &Strip, seam: &Seam) -> Result<Option<f64>, RoofError> {
    let c = strip.centre()?;
    let d = seam.inner - seam.outer;
    let den = c.e.cross(d);
    if den.abs() < EPS {
        return Ok(None);
    }
    Ok(Some((seam.outer - c.o).cross(d) / den))
}

/// The domain on each side of a seam's line: (the side the strip's t runs from, the side it runs toward).
pub fn sides(strip: &Strip, seam: &Seam, poly: &[Vec2]) -> Result<(Vec<Vec2>, Vec<Vec2>), RoofError> {
    let e = (seam.inner - seam.outer).normalise()?;
    let after = e.cross(strip.d()?).signum();
    Ok((
        clip(poly, seam.outer, e * -after, 0.0),
        clip(poly, seam.outer, e * after, 0.0),
    ))
}
