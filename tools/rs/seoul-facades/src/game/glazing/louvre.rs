//! W5: louvre stiles. The study draws a louvre face as slats alone (`study::pieces::recess::louvres`); this adds
//! [`STILES`] uprights to each, in the slats' finish, from the lowest slat's foot to the highest's top, evenly along
//! the slats and within their depth, their fronts [`STILE_IN`] behind the slats' fronts.
//!
//! A louvre face is the slats one `louvres` call drew: at one site, in call order, the slats that share a plan centre
//! and a width and stand one over the next at one pitch.

use super::pieces::{HALF, StudyBox, by_helper, follows};
use super::sink::{Item, Sink};
use crate::lower::finish::finish;
use crate::lower::limits::EPS;
use crate::names::{Helper, Mat};

/// The stiles of one louvre face (the detail plan's section 2, W5: "5 per louvre face").
pub const STILES: u32 = 5;
/// A stile's width along the slats, studs.
const STILE_W: f64 = 0.8;
/// A stile's depth as a share of the slats'.
const STILE_DEPTH_SHARE: f64 = 0.5;
/// A stile's front behind the slats' fronts, studs.
const STILE_IN: f64 = 0.1;
/// The fewest slats that make a louvre face.
const MIN_SLATS: usize = 2;

/// Whether `b` is the slat `a`'s call drew next over it, and how far over.
fn next_over(a: &StudyBox, b: &StudyBox) -> Option<f64> {
    let [du, dy, dd] = a.local(b.centre);
    let over = follows(a, b) && du.abs() <= EPS && dd.abs() <= EPS && (a.size[0] - b.size[0]).abs() <= EPS && dy > EPS;
    over.then_some(dy)
}

/// The louvre faces of `slats` (a `Louvres` helper's boxes in each site's call order): each run of slats one over
/// the next at one pitch, so two bands on one face are two louvre faces.
fn faces(slats: &[StudyBox]) -> Vec<&[StudyBox]> {
    let mut out = Vec::new();
    let mut from = 0;
    let mut pitch: Option<f64> = None;
    for i in 1..=slats.len() {
        let step = slats.get(i).and_then(|b| next_over(&slats[i - 1], b));
        let joins = match (step, pitch) {
            (Some(step), Some(pitch)) => (step - pitch).abs() <= EPS,
            (Some(_), None) => true,
            (None, _) => false,
        };
        if joins {
            pitch = pitch.or(step);
            continue;
        }
        if i - from >= MIN_SLATS {
            out.push(&slats[from..i]);
        }
        from = i;
        pitch = None;
    }
    out
}

/// Every louvre face's stiles.
pub fn stiles(sink: &mut Sink<'_>) {
    let inputs = sink.inputs;
    let steel = finish(Mat::Dark, inputs.place.tower);
    let slats: Vec<StudyBox> = by_helper(inputs.t, Helper::Louvres)
        .into_iter()
        .filter(StudyBox::upright)
        .collect();
    for face in faces(&slats) {
        let first = face[0];
        let Some(slot) = first.slot(inputs.map) else {
            continue;
        };
        let [w, _, deep] = first.size;
        let ends = face.iter().map(|s| (first.local(s.centre)[1], s.size[1] / HALF));
        let foot = ends.clone().map(|(y, h)| y - h).fold(f64::INFINITY, f64::min);
        let top = ends.map(|(y, h)| y + h).fold(f64::NEG_INFINITY, f64::max);
        let depth = deep * STILE_DEPTH_SHARE;
        let basis = first.basis(inputs.place);
        for i in 0..STILES {
            let u = w * ((f64::from(i) + 1.0 / HALF) / f64::from(STILES) - 1.0 / HALF);
            let solid = basis.boxed(
                [u, (foot + top) / HALF, deep / HALF - STILE_IN - depth / HALF],
                [STILE_W, top - foot, depth],
            );
            sink.add(Item::Stile, &slot, solid, &steel, first.tag);
        }
    }
}
