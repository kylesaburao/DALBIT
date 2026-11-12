//! Laying a strip (`seoul_roof_skin._lay`): its plates over every stretch of its centre inside the domain, the end
//! pieces, the corner fill and the whole cells with their raised tiles ([`cells`](crate::skin::cells)). A strip a
//! crest seam reaches (decision 4) is laid on the domain's sides of each seam's line in turn ([`seam::sides`]), so it
//! ends at the seam as at any boundary; each side holds its own corners (decision 12).

use std::ops::Range;

use geom::Vec2;
use poly::locate::segments_meet;
use seoul_core::consts::RoofDims;

use crate::error::RoofError;
use crate::skin::cells::cells;
use crate::skin::chain::{Spec, chain, joints, refine};
use crate::skin::consts::{MIN_STRETCH, SkinRules};
use crate::skin::corner::fill;
use crate::skin::courses::clip;
use crate::skin::crown::Crown;
use crate::skin::lift::Lifter;
use crate::skin::part::{SkinPart, plate_box};
use crate::skin::seam::{self, Seam, crossing_t};
use crate::skin::stretch::{Cut, Ends, cuts, end_pieces, stretches};
use crate::skin::strip::Strip;

/// What laying reads beside the strip: the shell, the rules, the head joints along the strip, whether its whole
/// cells are picked for raised tiles (courses, not caps), the crown (where no tile goes), the crest seams and what
/// its plates lift over (None: no lift).
#[derive(Clone, Copy, Debug)]
pub struct Lay<'a> {
    /// The shell.
    pub shell: &'a seoul_core::facts::shell::ShellData,
    /// The rules.
    pub rules: SkinRules,
    /// The head joints along the strip's centre, in t order.
    pub joints: &'a [Cut],
    /// Whether whole cells are picked (`pick` is not None).
    pub pick: bool,
    /// The crown and caps.
    pub crown: &'a Crown,
    /// The crest seams the strip splits at.
    pub seams: &'a [Seam],
    /// The keep-outs its plates lift over.
    pub lift: Option<Lifter<'a>>,
}

/// A head joint's opening at its farther corners and its plan point.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Gap {
    /// The opening.
    pub opening: f64,
    /// The joint point.
    pub at: Vec2,
}

/// A whole cell: its lobe, its centre's distance from the root, whether `raised` picks it and whether it got its tile.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Cell {
    /// The lobe.
    pub lobe: Option<usize>,
    /// The centre's distance from the root.
    pub r: f64,
    /// Picked by the scatter.
    pub picked: bool,
    /// Tiled.
    pub tiled: bool,
}

/// Where a strip split at a seam: the seam (its index in [`Lay::seams`]) and the parts laid on each side.
#[derive(Clone, Debug, PartialEq)]
pub struct SeamSplit {
    /// The seam.
    pub seam: usize,
    /// The parts of the side before it.
    pub before: Range<usize>,
    /// The parts of the side after it.
    pub after: Range<usize>,
}

/// What laying writes.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct LayOut {
    /// The parts, in build order.
    pub parts: Vec<SkinPart>,
    /// The whole cells.
    pub cells: Vec<Cell>,
    /// Strip stretches left without a part, each named.
    pub dropped: Vec<String>,
    /// Every head joint's opening.
    pub gaps: Vec<Gap>,
    /// The boundary corners a strip's end has filled.
    pub filled: Vec<Vec2>,
    /// The seam splits.
    pub splits: Vec<SeamSplit>,
    /// The most any plate lifted (decision 5).
    pub lifted: f64,
}

/// A stretch's full-width part, where both edges are inside: its t range, None when it has none.
fn full_width(strip: &Strip, ends: &Ends) -> Result<Option<(f64, f64)>, RoofError> {
    let t0 = strip.t_of(ends[0][0])?.max(strip.t_of(ends[1][0])?).max(strip.t_min);
    let t1 = strip.t_of(ends[0][1])?.min(strip.t_of(ends[1][1])?);
    Ok((t1 - t0 >= MIN_STRETCH).then_some((t0, t1)))
}

/// Edge `k`'s point at t on the centre.
fn edge_at(strip: &Strip, k: usize, t: f64) -> Result<Vec2, RoofError> {
    let e = strip.edges[k];
    Ok(e.at((t - strip.t_of(e.o)?) / e.e.dot(strip.d()?)))
}

/// The seams that reach the strip inside the domain, in the order the strip's t crosses their lines: those crossing a
/// stretch's full-width part (its centre or an edge there). A seam that only clips a stretch's end region leaves it
/// unsplit, so no sliver is laid beyond it.
fn reaching(lay: &Lay, strip: &Strip, poly: &[Vec2]) -> Result<Vec<(f64, usize)>, RoofError> {
    if lay.seams.is_empty() {
        return Ok(Vec::new());
    }
    let mut runs = Vec::new();
    for (_, _, ends) in stretches(strip, poly)? {
        let Some(ends) = ends else { continue };
        let Some((t0, t1)) = full_width(strip, &ends)? else {
            continue;
        };
        for k in 0..2 {
            runs.push((edge_at(strip, k, t0)?, edge_at(strip, k, t1)?));
        }
        runs.push((strip.point(t0)?, strip.point(t1)?));
    }
    let mut out = Vec::new();
    for (i, s) in lay.seams.iter().enumerate() {
        let hit = runs.iter().any(|&(a, b)| segments_meet(s.outer, s.inner, a, b));
        if hit && let Some(t) = crossing_t(strip, s)? {
            out.push((t, i));
        }
    }
    out.sort_by(|a, b| a.0.total_cmp(&b.0));
    Ok(out)
}

/// `_lay(lay, strip, poly)` with the crest seams: the strip laid on the domain's side before each seam it reaches and
/// on the side after the last, each side's corners its own; on a seamed side a sliver halves only its own stretch.
pub fn lay_strip(lay: &Lay, out: &mut LayOut, strip: &Strip, poly: &[Vec2]) -> Result<(), RoofError> {
    let reach = reaching(lay, strip, poly)?;
    if reach.is_empty() {
        return lay_plain(lay, out, strip, poly, Halving::Whole);
    }
    let filled = out.filled.clone();
    let mut rest = poly.to_vec();
    let mut open: Option<usize> = None;
    for (_, i) in reach {
        let (before, after) = seam::sides(strip, &lay.seams[i], &rest)?;
        let first = out.parts.len();
        out.filled.clone_from(&filled);
        lay_plain(lay, out, strip, &before, Halving::Stretch)?;
        if let Some(prev) = open {
            out.splits[prev].after = first..out.parts.len();
        }
        let end = out.parts.len();
        open = Some(out.splits.len());
        out.splits.push(SeamSplit {
            seam: i,
            before: first..end,
            after: end..end,
        });
        rest = after;
    }
    let first = out.parts.len();
    out.filled.clone_from(&filled);
    lay_plain(lay, out, strip, &rest, Halving::Stretch)?;
    if let Some(prev) = open {
        out.splits[prev].after = first..out.parts.len();
    }
    Ok(())
}

/// How a strip with a sliver stretch (an edge never inside) halves: the whole strip (the Python's rule), or on a
/// seamed side only the sliver's own stretch, so a seam's slant never halves the rest of the side.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Halving {
    /// The whole strip halves.
    Whole,
    /// Only the sliver's stretch halves.
    Stretch,
}

/// `_lay(lay, strip, poly)`: one strip's plates over every stretch of its centre inside the polygon; a strip with a
/// stretch where an edge is never inside is laid as its two halves instead (`halving` says over what).
fn lay_plain(lay: &Lay, out: &mut LayOut, strip: &Strip, poly: &[Vec2], halving: Halving) -> Result<(), RoofError> {
    let found = stretches(strip, poly)?;
    if found.iter().any(|s| s.2.is_none())
        && let Some((a, b)) = strip.halves()
    {
        if halving == Halving::Whole {
            lay_plain(lay, out, &a, poly, halving)?;
            return lay_plain(lay, out, &b, poly, halving);
        }
        for n in 0..found.len() {
            let (c0, c1, ends) = found[n];
            if let Some(ends) = ends {
                lay_found(lay, out, strip, poly, (c0, c1, ends))?;
                continue;
            }
            let lo = n.checked_sub(1).map(|m| (found[m].1 + c0) / 2.0);
            let hi = found.get(n + 1).map(|x| (c1 + x.0) / 2.0);
            let piece = window(strip, poly, lo, hi)?;
            lay_plain(lay, out, &a, &piece, halving)?;
            lay_plain(lay, out, &b, &piece, halving)?;
        }
        return Ok(());
    }
    for (c0, c1, ends) in found {
        let Some(ends) = ends else {
            out.dropped.push(format!(
                "{:?}: an edge is never inside over t {c0:.1} to {c1:.1}",
                strip.tag.strip
            ));
            continue;
        };
        lay_found(lay, out, strip, poly, (c0, c1, ends))?;
    }
    Ok(())
}

/// The polygon between the lines square to the strip's centre at t `lo` and `hi` (None: unbounded that way).
fn window(strip: &Strip, poly: &[Vec2], lo: Option<f64>, hi: Option<f64>) -> Result<Vec<Vec2>, RoofError> {
    let d = strip.d()?;
    let mut out = poly.to_vec();
    if let Some(t) = lo {
        out = clip(&out, strip.point(t)?, Vec2::new(d.y, -d.x), 0.0);
    }
    if let Some(t) = hi {
        out = clip(&out, strip.point(t)?, Vec2::new(-d.y, d.x), 0.0);
    }
    Ok(out)
}

/// One stretch with both edges inside somewhere: laid over its full-width part, or named as dropped when it has none.
fn lay_found(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    poly: &[Vec2],
    stretch: (f64, f64, Ends),
) -> Result<(), RoofError> {
    let (c0, _, ends) = stretch;
    let Some(ts) = full_width(strip, &ends)? else {
        out.dropped
            .push(format!("{:?}: no full-width stretch at t {c0:.1}", strip.tag.strip));
        return Ok(());
    };
    lay_stretch(lay, out, strip, poly, ends, ts)?;
    Ok(())
}

/// One stretch's plates (`_lay`'s body): its cuts refined, chained and opened, the boxes written, the corner fill at
/// each open end, the cells. The plates are returned.
fn lay_stretch(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    poly: &[Vec2],
    ends: Ends,
    ts: (f64, f64),
) -> Result<Vec<Spec>, RoofError> {
    let (t0, t1) = ts;
    let cut = cuts(t0, t1, lay.joints, lay.rules.piece_max(), end_pieces(strip, t0, t1)?);
    let refined = refine(lay, strip, &cut)?;
    let chained = chain(lay, out, strip, &ends, &refined, t0)?;
    let specs = joints(lay, out, &chained);
    let wmin = lay.rules.wedge_min();
    for sp in &specs {
        out.lifted = out.lifted.max(sp.lift);
        let t = (RoofDims::SHINGLE_T, 0.0);
        out.parts.extend(plate_box(
            strip.kind,
            &sp.pl,
            (sp.x0, sp.x1),
            (-sp.hz, sp.hz),
            t,
            &strip.tag,
            wmin,
        ));
    }
    fill(lay, out, strip, poly, &ends, &specs, [t0 > strip.t_min, true])?;
    if strip.whole && lay.pick {
        cells(lay, out, strip, &specs)?;
    }
    Ok(specs)
}
