//! A lobe's shingle courses (`seoul_roof_skin._courses`, `_clip`, the spine set-back of `_lobe_poly`): the strips
//! between neighbouring rays of the lobe's first tower's pencil at the course step, each with its head joints where
//! every HEAD_STRIDE-th ray of the next tower's pencil crosses its centre, numbered by a running counter across lobes.
//! Even courses lie low and odd courses high, SHINGLE_LAP wider each side (the laps).

use geom::Vec2;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;
use seoul_roofshell::plane::unit2;

use crate::error::RoofError;
use crate::lattice::lines::rib_step;
use crate::skin::consts::{HEAD_STRIDE, SkinRules};
use crate::skin::part::{StripId, Tag};
use crate::skin::stretch::Cut;
use crate::skin::strip::{CourseStrip, Pencil, Split, Strip, course_strip, hits, pencil};

/// `_clip(poly, o, e, off)`: the polygon's part at least `off` to the left of the line o + s e.
#[must_use]
pub fn clip(poly: &[Vec2], o: Vec2, e: Vec2, off: f64) -> Vec<Vec2> {
    let f = |p: Vec2| e.cross(p - o) - off;
    let mut out = Vec::new();
    for (i, &p) in poly.iter().enumerate() {
        let q = poly[(i + 1) % poly.len()];
        let (fp, fq) = (f(p), f(q));
        if fp >= 0.0 {
            out.push(p);
        }
        if (fp >= 0.0) != (fq >= 0.0) {
            let u = fp / (fp - fq);
            out.push(p + (q - p) * u);
        }
    }
    out
}

/// The polygon less `spine_setback` along both of lobe k's spines' lines (`_lobe_poly`'s clips).
pub fn off_spines(shell: &ShellData, k: usize, poly: &[Vec2], rules: &SkinRules) -> Result<Vec<Vec2>, RoofError> {
    let n = shell.seats.len();
    let mut out = poly.to_vec();
    for (i, side) in [(k, 1.0), ((k + 1) % n, -1.0)] {
        let e = unit2(shell.spine_foot(i)? - shell.root, "skin spine line")?;
        out = clip(&out, shell.root, e * side, rules.spine_setback());
    }
    Ok(out)
}

/// A lobe's two pencils over its domain: its courses (the lobe's tower, at the course step) and its head joints (the
/// next tower, every HEAD_STRIDE-th course ray).
pub fn pencils(shell: &ShellData, k: usize, poly: &[Vec2]) -> Result<(Pencil, Pencil), RoofError> {
    let step = rib_step(shell) / f64::from(RoofDims::COURSE_DIV);
    let n = shell.seats.len();
    Ok((
        pencil(shell, poly, k, -1.0, step)?,
        pencil(shell, poly, (k + 1) % n, 1.0, step * HEAD_STRIDE)?,
    ))
}

/// One course to lay: its strip and its head joints along its centre.
#[derive(Clone, Debug, PartialEq)]
pub struct Course {
    /// The strip.
    pub strip: Strip,
    /// The head joints, in t order.
    pub joints: Vec<Cut>,
}

/// Lobe k's courses over its domain, numbered on from `count` (the courses of the lobes before it).
pub fn courses(k: usize, pens: (Pencil, Pencil), rules: &SkinRules, count: u32) -> Result<Vec<Course>, RoofError> {
    let (courses, heads) = pens;
    let mut out = Vec::new();
    let mut number = count;
    for i in courses.first..courses.last {
        number += 1;
        let high = i.rem_euclid(2) == 1;
        let lap = if high { RoofDims::SHINGLE_LAP } else { 0.0 };
        // Course 0's edge is ray 0, the spine's own line.
        let laps = (if i == 0 { -rules.spine_setback() } else { lap }, lap);
        let base = Split {
            pen: courses,
            lo: 0.0,
            hi: 0.0,
            laps,
            depth: 0,
            coplanar_set: rules.coplanar_set,
            joint_gap: rules.joint_gap(),
        };
        #[allow(clippy::cast_precision_loss)]
        let (lo, hi) = (i as f64, (i + 1) as f64);
        let c = CourseStrip {
            lo,
            hi,
            laps,
            lift: if high { rules.high_lift() } else { 0.0 },
            depth: 0,
        };
        let tag = Tag {
            strip: StripId::Course(number),
            lobe: Some(k),
            course: Some(i),
            cell: None,
        };
        let strip = course_strip(&base, c, &tag);
        let joints = hits(strip.centre()?, &heads)
            .into_iter()
            .map(|(t, j)| (t, Some(j)))
            .collect();
        out.push(Course { strip, joints });
    }
    Ok(out)
}
