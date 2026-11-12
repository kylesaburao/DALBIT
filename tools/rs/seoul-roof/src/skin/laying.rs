//! Laying a strip (`seoul_roof_skin._lay`, `_cells`): its plates over every stretch of its centre inside the domain,
//! each stretch split at the crest seams that cross it (decision 4), the end pieces, the corner fill and the whole
//! cells with their raised tiles.

use std::ops::Range;

use geom::Vec2;
use poly::locate::segments_meet;
use seoul_core::consts::RoofDims;
use seoul_core::consts::skin::RAISED_LIP;
use seoul_core::facts::shell::ShellData;

use crate::error::RoofError;
use crate::lattice::lines::raised;
use crate::skin::chain::{Spec, chain, joints, refine};
use crate::skin::consts::{MIN_STRETCH, SkinRules};
use crate::skin::corner::fill;
use crate::skin::crown::Crown;
use crate::skin::part::{PartKind, SkinPart, Tag, plate_box};
use crate::skin::plate::Xz;
use crate::skin::seam::{Seam, crossing};
use crate::skin::stretch::{Cut, Ends, cuts, end_pieces, stretches};
use crate::skin::strip::Strip;

/// What laying reads beside the strip: the shell, the rules, the head joints along the strip, whether its whole
/// cells are picked for raised tiles (courses, not caps), the crown (where no tile goes) and the crest seams.
#[derive(Clone, Copy, Debug)]
pub struct Lay<'a> {
    /// The shell.
    pub shell: &'a ShellData,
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

/// Where a strip split at a seam: the seam, its crossings of the two edges, and the parts laid on each side.
#[derive(Clone, Debug, PartialEq)]
pub struct SeamSplit {
    /// The seam's index in [`Lay::seams`].
    pub seam: usize,
    /// Where it crosses edge 0 and edge 1.
    pub at: [Vec2; 2],
    /// The parts of the stretch before it.
    pub before: Range<usize>,
    /// The parts of the stretch after it.
    pub after: Range<usize>,
    /// The plates meeting there (the last before, the first after).
    pub plates: [Option<Spec>; 2],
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
}

/// `_lay(lay, strip, poly)`: one strip's plates over every stretch of its centre inside the polygon; a strip with a
/// stretch where an edge is never inside is laid as its two halves instead.
pub fn lay_strip(lay: &Lay, out: &mut LayOut, strip: &Strip, poly: &[Vec2]) -> Result<(), RoofError> {
    let found = stretches(strip, poly)?;
    if found.iter().any(|s| s.2.is_none())
        && let Some((a, b)) = strip.halves()
    {
        lay_strip(lay, out, &a, poly)?;
        return lay_strip(lay, out, &b, poly);
    }
    for (c0, c1, ends) in found {
        let Some(ends) = ends else {
            out.dropped.push(format!(
                "{:?}: an edge is never inside over t {c0:.1} to {c1:.1}",
                strip.tag.strip
            ));
            continue;
        };
        let t0 = strip.t_of(ends[0][0])?.max(strip.t_of(ends[1][0])?).max(strip.t_min);
        let t1 = strip.t_of(ends[0][1])?.min(strip.t_of(ends[1][1])?);
        if t1 - t0 < MIN_STRETCH {
            out.dropped
                .push(format!("{:?}: no full-width stretch at t {c0:.1}", strip.tag.strip));
            continue;
        }
        lay_split(lay, out, strip, poly, ends, (t0, t1))?;
    }
    Ok(())
}

/// One stretch split at every seam crossing it, each piece laid as its own stretch with the seam's crossings of the
/// edges as its ends there (square stop and wedge, decision 12), and the corner fill only at the domain's boundary.
fn lay_split(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    poly: &[Vec2],
    ends: Ends,
    ts: (f64, f64),
) -> Result<(), RoofError> {
    let centre = (strip.point(ts.0)?, strip.point(ts.1)?);
    let mut cross = Vec::new();
    for (i, s) in lay.seams.iter().enumerate() {
        let meets = segments_meet(s.outer, s.inner, centre.0, centre.1)
            || (0..2).any(|k| segments_meet(s.outer, s.inner, ends[k][0], ends[k][1]));
        if !meets {
            continue;
        }
        if let Some(at) = crossing(strip, s) {
            cross.push((strip.t_of(at[0])?.min(strip.t_of(at[1])?), i, at));
        }
    }
    cross.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut from = ends.map(|e| e[0]);
    let mut start = (ts.0, true);
    for (_, seam, at) in cross {
        let piece_ends = [[from[0], at[0]], [from[1], at[1]]];
        let t1 = strip.t_of(at[0])?.min(strip.t_of(at[1])?);
        let first = out.parts.len();
        let specs = lay_stretch(lay, out, strip, poly, piece_ends, (start.0, t1), [start.1, false])?;
        if let Some(prev) = out.splits.last_mut()
            && !start.1
        {
            prev.after = first..out.parts.len();
            prev.plates[1] = specs.first().copied();
        }
        let mid = out.parts.len();
        out.splits.push(SeamSplit {
            seam,
            at,
            before: first..mid,
            after: mid..mid,
            plates: [specs.last().copied(), None],
        });
        from = at;
        start = (strip.t_of(at[0])?.max(strip.t_of(at[1])?), false);
    }
    let piece_ends = [[from[0], ends[0][1]], [from[1], ends[1][1]]];
    let first = out.parts.len();
    let specs = lay_stretch(lay, out, strip, poly, piece_ends, (start.0, ts.1), [start.1, true])?;
    if let Some(prev) = out.splits.last_mut()
        && !start.1
    {
        prev.after = first..out.parts.len();
        prev.plates[1] = specs.first().copied();
    }
    Ok(())
}

/// One stretch's plates (`_lay`'s body): its cuts refined, chained and opened, the boxes written, the corner fill at
/// each end on the domain's boundary (`bounded`), the cells. The plates are returned.
#[allow(clippy::too_many_arguments)]
fn lay_stretch(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    poly: &[Vec2],
    ends: Ends,
    ts: (f64, f64),
    bounded: [bool; 2],
) -> Result<Vec<Spec>, RoofError> {
    let (t0, t1) = ts;
    if t1 - t0 < MIN_STRETCH {
        out.dropped.push(format!(
            "{:?}: no full-width piece at t {t0:.1} beside a seam",
            strip.tag.strip
        ));
        return Ok(Vec::new());
    }
    let cut = cuts(t0, t1, lay.joints, lay.rules.piece_max(), end_pieces(strip, t0, t1)?);
    let refined = refine(lay, strip, &cut)?;
    let chained = chain(lay, out, strip, &ends, &refined, t0)?;
    let specs = joints(lay, out, &chained);
    let wmin = lay.rules.wedge_min();
    for sp in &specs {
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
    let open = [t0 > strip.t_min && bounded[0], bounded[1]];
    fill(lay, out, strip, poly, &ends, &specs, open)?;
    if strip.whole && lay.pick {
        cells(lay, out, strip, &specs)?;
    }
    Ok(specs)
}

/// `_cells(lay, strip, specs)`: the strip's whole cells (between head joints on neighbouring rays), each recorded once
/// and raised on its longest plate when `raised` picks it and no cap lies over it.
fn cells(lay: &Lay, out: &mut LayOut, strip: &Strip, specs: &[Spec]) -> Result<(), RoofError> {
    let mut groups: Vec<((i64, i64), Vec<&Spec>)> = Vec::new();
    for s in specs {
        let (Some(ja), Some(jb)) = s.cell else { continue };
        if (ja - jb).abs() != 1 {
            continue;
        }
        match groups.iter_mut().find(|g| g.0 == (ja, jb)) {
            Some(g) => g.1.push(s),
            None => groups.push(((ja, jb), vec![s])),
        }
    }
    let course = strip.tag.course.unwrap_or(0);
    let wmin = lay.rules.wedge_min();
    for ((ja, jb), group) in groups {
        let cell = ja.min(jb);
        let Some(s) = group
            .iter()
            .copied()
            .reduce(|a, b| if b.x1 - b.x0 > a.x1 - a.x0 { b } else { a })
        else {
            continue;
        };
        let picked = raised(
            course,
            cell,
            i64::from(RoofDims::TILE_A),
            i64::from(RoofDims::TILE_B),
            i64::from(RoofDims::TILE_MOD),
        )
        .ok_or(RoofError::Fact("the raised tiles' scatter overflows"))?;
        let lap = if course.rem_euclid(2) == 1 {
            0.0
        } else {
            RoofDims::SHINGLE_LAP
        };
        let inset = s.pl.half_across(RAISED_LIP + lap);
        let (length, half_w) = (s.x1 - s.x0 - 2.0 * RAISED_LIP, s.hz - inset);
        let centre = s.pl.at(Xz::new((s.x0 + s.x1) / 2.0, 0.0));
        let tiled = picked
            && length >= lay.rules.min_plate()
            && 2.0 * half_w >= lay.rules.min_plate()
            && lay.crown.clear(centre.plan(), (length / 2.0).hypot(half_w));
        out.cells.push(Cell {
            lobe: strip.tag.lobe,
            r: geom::pymath::dist(centre.plan(), lay.shell.root),
            picked,
            tiled,
        });
        if tiled {
            let tag = Tag {
                cell: Some(cell),
                ..strip.tag.clone()
            };
            let xs = (s.x0 + RAISED_LIP, s.x1 - RAISED_LIP);
            let t = (
                RoofDims::RAISED_PROUD,
                (RoofDims::SHINGLE_T + RoofDims::RAISED_PROUD) / 2.0,
            );
            out.parts
                .extend(plate_box(PartKind::Raised, &s.pl, xs, (-half_w, half_w), t, &tag, wmin));
        }
    }
    Ok(())
}
