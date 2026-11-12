//! The edges' blocking checks of decision 14, asserted in the node that lays the parts (design section 7, form C:
//! its build is the check): `roof.edges-light-line`, `roof.edges-uplights` and `roof.edges-uplight-window`, each the
//! predicate of its line in `seoul_roof_edges_checks.py` (`_light_checks`, `_window_check`) on the plan.

use geom::Vec3;
use seoul_core::consts::RoofDims;
use seoul_roofshell::slides::{self, Span};

use crate::edges::consts::{FIT_TOL, LIGHT_PITCH, UPLIGHT_W};
use crate::edges::error::{EdgesError, Result};
use crate::edges::mouth::Mouth;
use crate::edges::vecs::{dot, unit};

/// The line lights' check id.
pub const LIGHT_LINE: &str = "roof.edges-light-line";
/// The uplights' count check id.
pub const UPLIGHTS: &str = "roof.edges-uplights";
/// The uplights' window check id.
pub const UPLIGHT_WINDOW: &str = "roof.edges-uplight-window";

/// `round(x)` as a count of at least one.
fn count(x: f64) -> usize {
    x.round_ties_even().max(1.0) as usize
}

/// A beam's line lights: as many as its length over `LIGHT_PITCH` rounds to, each gap within a length's step of
/// the even spacing.
pub fn light_line(name: &str, at: &[f64], lit: &[usize], length: f64) -> Result<()> {
    let got: Vec<f64> = lit.iter().filter_map(|&n| at.get(n).copied()).collect();
    let want = count(length / LIGHT_PITCH);
    let step = at.windows(2).map(|w| w[1] - w[0]).reduce(f64::max).unwrap_or(length);
    let even = length / want as f64;
    let gaps: Vec<f64> = got.windows(2).map(|w| w[1] - w[0]).collect();
    if got.len() == want && gaps.iter().all(|g| (g - even).abs() <= step) {
        return Ok(());
    }
    Err(EdgesError::Check(
        LIGHT_LINE,
        format!(
            "{name} line: {} Soffit lights ({want} planned), gaps {gaps:?} (about {even:.1}, within a length's step \
             {step:.1})",
            got.len()
        ),
    ))
}

/// A beam's uplights: one per clear window between the wall's shoes, else about `UPLIGHT_PITCH` apart.
pub fn uplight_count(name: &str, got: usize, windows: &[Span], length: f64) -> Result<()> {
    let want = if windows.is_empty() {
        count(length / RoofDims::UPLIGHT_PITCH)
    } else {
        windows.len()
    };
    if got == want {
        return Ok(());
    }
    Err(EdgesError::Check(
        UPLIGHTS,
        format!("{name}: {got} uplights ({want} planned)"),
    ))
}

/// A tower edge's or spine's uplights: at least one.
pub fn uplights_some(name: &str, got: usize) -> Result<()> {
    if got > 0 {
        return Ok(());
    }
    Err(EdgesError::Check(UPLIGHTS, format!("{name}: no uplight")))
}

/// `_window_check`: each housing whole inside its own clear window, at the nearest place on a length (not a springing
/// one) to the window's middle, within `FIT_TOL`.
pub fn uplight_window(m: &Mouth) -> Result<()> {
    if m.windows.is_empty() {
        return Ok(());
    }
    let (Some(first), Some(last)) = (m.lengths.first(), m.lengths.last()) else {
        return Err(EdgesError::ZeroLength("a mouth's lengths"));
    };
    let mut beam: Vec<Vec3> = vec![m.ends[0].face, first[0]];
    beam.extend(m.joints.iter().map(|j| j.at));
    beam.extend([last[1], m.ends[1].face]);
    let marks = slides::marks(&beam);
    let mut stretches = Vec::new();
    for (j, l) in m.lengths.iter().enumerate().take(m.lengths.len() - 1).skip(1) {
        stretches.push((
            slides::along(&beam, &marks, j + 1, l[0])?,
            slides::along(&beam, &marks, j + 1, l[1])?,
        ));
    }
    let dirs = m
        .lengths
        .iter()
        .map(|l| unit(l[1] - l[0], "a length"))
        .collect::<Result<Vec<_>>>()?;
    let mut at = Vec::with_capacity(m.uplights.len());
    for ab in &m.uplights {
        let u = unit(ab[1] - ab[0], "a housing")?;
        let mut j = 0;
        for (k, d) in dirs.iter().enumerate() {
            if dot(u, *d) > dot(u, dirs[j]) {
                j = k;
            }
        }
        at.push(slides::along(&beam, &marks, j + 1, (ab[0] + ab[1]) * 0.5)?);
    }
    let half = UPLIGHT_W / 2.0;
    let mut worst: f64 = 0.0;
    for (&x, &(a, b)) in at.iter().zip(&m.windows) {
        let want = slides::slide((a + b) / 2.0, half, &stretches, &[]);
        let inside = a + half - FIT_TOL <= x && x <= b - half + FIT_TOL;
        worst = worst.max(match want {
            Some(w) if inside => (x - w).abs(),
            _ => f64::INFINITY,
        });
    }
    if at.len() == m.windows.len() && worst <= FIT_TOL {
        return Ok(());
    }
    Err(EdgesError::Check(
        UPLIGHT_WINDOW,
        format!(
            "{}: {} housings in {} clear windows between the wall's shoes, {worst:.4} off the nearest place to a \
             window's middle at worst (within {FIT_TOL})",
            m.name,
            at.len(),
            m.windows.len()
        ),
    ))
}
