//! The show's lines from the study's pieces: each a role's strips in sample order, before numbering ([`super::order`]).
//!
//! - An eave line is one `ring` call's played segments: a maximal stretch of consecutive ring segments in `prims` with
//!   one builder, helper and site (a band draws its giwa, line and rail rings in turn, so no two lip rings of one site
//!   are adjacent). Its strips turn counter-clockwise in plan (the placement mirrors the study's frame, so a ring drawn
//!   counter-clockwise in the study may turn clockwise in plan, and is then reversed). Where one segment's end isn't
//!   the next one's start the ring is broken (an open run the study skips): it starts after the break; a whole ring
//!   starts at the segment whose start bears least from the study's +x.
//! - A chamfer line is the played boxes of one site at one plan position (the same `fbox` on the same face, tier after
//!   tier: their positions are the same numbers), bottom up. Boxes are merged first as the lowering merges them, and
//!   each is cut as the lowering cuts it ([`boxes::parts`], by length at the run's sample when it has one), so a strip
//!   is a part the lowering writes: one box's strips are its parts in the lowering's order, bottom up.

use std::collections::BTreeMap;

use geom::Vec3;

use super::order::bearing;
use super::{RING_MIN, ShowPart, ShowRole, ShowRun, play_of_box, play_of_ring};
use crate::Result;
use crate::lower::Placement;
use crate::lower::boxes::{self, StudyBox};
use crate::lower::error::LowerError;
use crate::lower::limits::{EPS, SECTION_CORNERS};
use crate::lower::ring;
use crate::lower::solid::Solid;
use crate::names::{Builder, ElementId, Helper, Mat};
use crate::study::{PieceTag, Prim, Tower};

/// A three.js matrix's translation: x, y and z (column-major `elements`).
const TX: usize = 12;
const TY: usize = 13;
const TZ: usize = 14;
/// A half.
const HALF: f64 = 0.5;

/// One strip: lowered parts of one study piece (all of an eave segment's, one of a cut chamfer box's), and where the
/// line runs through it (plan; its start and end).
#[derive(Clone, Debug)]
pub(super) struct Strip {
    /// The piece.
    pub tag: PieceTag,
    /// The index of its first part among the piece's lowered parts.
    pub first: usize,
    /// Its parts, in the lowering's order.
    pub parts: Vec<Solid>,
    /// Where the line enters it.
    pub start: Vec3,
    /// Where it leaves.
    pub end: Vec3,
}

/// One line: its strips in sample order and whether it closes on itself.
#[derive(Clone, Debug)]
pub(super) struct Line {
    /// The strips.
    pub strips: Vec<Strip>,
    /// A whole ring, unbroken.
    pub closed: bool,
}

impl Line {
    /// The run of `role` with id `id` in `element`: each strip a sample, from 1.
    pub fn into_run(self, role: ShowRole, id: String, element: ElementId) -> ShowRun {
        let sample_count = count(self.strips.len());
        let closed = self.closed;
        let mut parts = Vec::new();
        for (k, strip) in self.strips.into_iter().enumerate() {
            let sample = count(k).saturating_add(1);
            parts.extend(strip.parts.into_iter().enumerate().map(|(i, solid)| ShowPart {
                tag: strip.tag,
                part: strip.first + i,
                domain: id.clone(),
                sample,
                solid,
            }));
        }
        ShowRun {
            id,
            element,
            role,
            topology: role.topology(),
            sample_count,
            closed,
            parts,
        }
    }
}

/// A count as a sample number (a tower's strips are far fewer than `u32::MAX`; it saturates rather than wraps).
pub(super) fn count(n: usize) -> u32 {
    u32::try_from(n).unwrap_or(u32::MAX)
}

/// The mean of points.
fn mean(points: &[Vec3]) -> Vec3 {
    let sum = points.iter().fold(Vec3::ZERO, |acc, p| acc + *p);
    sum * (1.0 / points.len().max(1) as f64)
}

/// The eave lines: the played ring segments, one line per ring call.
pub(super) fn eave_lines(prims: &[Prim], place: &Placement) -> Result<Vec<Line>> {
    let mut lines = Vec::new();
    let mut call: Option<(Builder, Helper, u32)> = None;
    let mut strips: Vec<Strip> = Vec::new();
    for prim in prims {
        let played = match prim {
            Prim::RingSegment {
                mat,
                tag,
                corners,
                lifted,
            } if play_of_ring(*mat, tag) == Some(ShowRole::Eave) => Some((*mat, *tag, corners, *lifted)),
            _ => None,
        };
        let key = played.map(|(_, tag, _, _)| (tag.builder, tag.helper, tag.site));
        if key != call && !strips.is_empty() {
            lines.push(eave_line(std::mem::take(&mut strips), place)?);
        }
        call = key;
        if let Some((mat, tag, corners, lifted)) = played {
            strips.push(segment_strip(mat, tag, corners, lifted, place)?);
        }
    }
    if !strips.is_empty() {
        lines.push(eave_line(strips, place)?);
    }
    Ok(lines)
}

/// A ring segment's strip: its lowered parts, the line entering through its first section's centre and leaving
/// through its second's.
fn segment_strip(mat: Mat, tag: PieceTag, corners: &[[f64; 3]; 8], lifted: bool, place: &Placement) -> Result<Strip> {
    let pts: Vec<Vec3> = corners.iter().map(|c| place.point(*c)).collect();
    let (r0, r1) = pts.split_at(SECTION_CORNERS);
    let lowered = ring::segment(mat, corners, lifted, tag, place)?;
    Ok(Strip {
        tag,
        first: 0,
        parts: lowered.parts.into_iter().map(|(_, solid)| solid).collect(),
        start: mean(r0),
        end: mean(r1),
    })
}

/// One ring's strips in sample order (the module doc): counter-clockwise in plan, from its break or its first bearing.
fn eave_line(mut strips: Vec<Strip>, place: &Placement) -> Result<Line> {
    if let Some(first) = strips.first().filter(|_| strips.len() < RING_MIN) {
        return Err(LowerError::Degenerate {
            tag: first.tag,
            what: "a show ring of fewer strips than a ring takes",
        }
        .into());
    }
    let [cx, cy] = place.centre;
    let centre = Vec3::new(cx, cy, 0.0);
    let turn: f64 = strips
        .iter()
        .map(|s| (s.start - centre).plan().cross((s.end - centre).plan()))
        .sum();
    if turn < 0.0 {
        strips.reverse();
        for s in &mut strips {
            std::mem::swap(&mut s.start, &mut s.end);
        }
    }
    let n = strips.len();
    let first = (0..n)
        .min_by(|&a, &b| bearing(strips[a].start, place).total_cmp(&bearing(strips[b].start, place)))
        .unwrap_or(0);
    let breaks = |i: usize| (strips[i].end - strips[(i + 1) % n].start).length() > EPS;
    let gap = (0..n).map(|k| (first + n - 1 + k) % n).find(|&i| breaks(i));
    let start = gap.map_or(first, |i| (i + 1) % n);
    strips.rotate_left(start);
    Ok(Line {
        strips,
        closed: gap.is_none(),
    })
}

/// The chamfer lines: the played boxes (after the lowering's merge) by site and plan position, bottom up, each cut at
/// `sample` when given.
pub(super) fn chamfer_lines(t: &Tower, place: &Placement, sample: Option<f64>) -> Result<Vec<Line>> {
    let lines: Vec<StudyBox> = boxes::study_boxes(t)
        .into_iter()
        .filter(|b| b.mat == Mat::Line)
        .collect();
    let (kept, _) = boxes::merge(&lines);
    type Key = (Builder, Helper, u32, u64, u64);
    let mut by_line: BTreeMap<Key, Vec<StudyBox>> = BTreeMap::new();
    for b in kept
        .into_iter()
        .filter(|b| play_of_box(b.mat, &b.tag) == Some(ShowRole::Chamfer))
    {
        let key = (
            b.tag.builder,
            b.tag.helper,
            b.tag.site,
            b.m[TX].to_bits(),
            b.m[TZ].to_bits(),
        );
        by_line.entry(key).or_default().push(b);
    }
    let mut out = Vec::new();
    for (_, mut stack) in by_line {
        stack.sort_by(|a, b| a.m[TY].total_cmp(&b.m[TY]).then(a.tag.cmp(&b.tag)));
        let mut strips = Vec::new();
        for b in &stack {
            strips.extend(box_strips(b, place, sample)?);
        }
        out.push(Line { strips, closed: false });
    }
    Ok(out)
}

/// A box's strips: each of its parts ([`boxes::parts`]) one strip, bottom up, the line running up the part's upright
/// axis from its bottom face's centre to its top's.
fn box_strips(b: &StudyBox, place: &Placement, sample: Option<f64>) -> Result<Vec<Strip>> {
    let parts = boxes::parts(b, place, sample)?;
    Ok(parts
        .into_iter()
        .enumerate()
        .map(|(first, solid)| {
            let (k, up) = boxes::upright(&solid);
            let half = up * (solid.size[k] * HALF);
            Strip {
                tag: b.tag,
                first,
                parts: vec![solid],
                start: solid.centre - half,
                end: solid.centre + half,
            }
        })
        .collect())
}
