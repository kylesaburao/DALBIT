//! W8, SKY GATE only: transoms across its own open frames, on the tteulsal module.
//!
//! SKY GATE fills a frame with a tteulsal screen or leaves it open behind three mullions at its quarters
//! (`study::gate::frames`). An open frame is read from its mullions as built: three in a row at one site, so the
//! frame's clear width is four of their spacings and its clear height the mullions'. Its transoms are bars of the
//! mullions' own width across the clear width, within the mullions' depth ([`INSET`] inside their front and back),
//! in the frames' steel.
//!
//! **The module** is the screens' own: in each block, the spacing of a tteulsal's horizontals as built (the median
//! over the block's screens, [`module`]). A frame takes the lines a screen of its height would have, and of those every
//! `k`th, the least `k` that leaves no more than [`MOST`], so an open frame reads as a window with a few transoms on
//! its neighbours' lines and not as another grid. A frame with a loggia in it, or in a block with no screen, gets
//! none; the opening's inner faces have no mullions and get none.

use std::collections::BTreeMap;

use super::pieces::{HALF, StudyBox, by_helper, by_site, follows};
use super::sink::{Item, Sink};
use crate::lower::finish::finish;
use crate::lower::limits::EPS;
use crate::names::{Builder, Helper, Mat};
use crate::study::gate::sites::frames;

/// SKY GATE's mullions: `fbox(T, si >= 2 ? 'sig_bronze' : 'bronze', f, iu0 + W * q / 4, ...)` for `q` 1 to 3.
pub(super) const MULLIONS: (Builder, u32) = (Builder::Gate, frames::MULLION);
/// A frame's mullions (`q < 4`), at its quarters.
const PER_FRAME: usize = 3;
/// The mullions' spacings across a frame's clear width.
const QUARTERS: f64 = 4.0;
/// The most transoms in one frame (the detail plan's section 2, W8: "2 to 3 each").
const MOST: usize = 3;
/// A transom's front and back inside the mullions', studs.
const INSET: f64 = 0.2;
/// A transom's ends inside the frame's clear width, in coplanar sets.
const END_SETS: f64 = 1.0;

/// Whether a bar runs along its face: longer along than up.
fn level(b: &StudyBox) -> bool {
    b.upright() && b.size[0] > b.size[1]
}

/// Each block's tteulsal module: the median spacing of two horizontals one screen draws one after the other.
fn module(sink: &Sink<'_>) -> BTreeMap<u32, f64> {
    let inputs = sink.inputs;
    let bars: Vec<StudyBox> = by_helper(inputs.t, Helper::GridBars)
        .into_iter()
        .filter(|b| b.tag.builder == MULLIONS.0)
        .collect();
    let mut steps: BTreeMap<u32, Vec<f64>> = BTreeMap::new();
    for pair in bars.windows(2) {
        let (a, b) = (&pair[0], &pair[1]);
        let step = a.local(b.centre)[1];
        let alike = (a.size[0] - b.size[0]).abs() <= EPS && (a.size[1] - b.size[1]).abs() <= EPS;
        if level(a)
            && level(b)
            && follows(a, b)
            && alike
            && step > EPS
            && let Some(slot) = a.slot(inputs.map)
        {
            steps.entry(slot.b).or_default().push(step);
        }
    }
    steps
        .into_iter()
        .map(|(block, mut steps)| {
            steps.sort_by(f64::total_cmp);
            (block, steps[steps.len() / 2])
        })
        .collect()
}

/// The transoms' heights over the foot of a clear height `h` on module `pitch` (module doc).
pub fn lines(h: f64, pitch: f64) -> Vec<f64> {
    let cells = (h / pitch).round().max(1.0);
    // `cells` is a whole count of at least one.
    let n = cells as usize;
    let every = (n - 1).div_ceil(MOST).max(1);
    (1..n)
        .filter(|i| i % every == 0)
        .map(|i| h * i as f64 / cells)
        .collect()
}

/// Every open frame's transoms.
pub fn transoms(sink: &mut Sink<'_>) {
    let inputs = sink.inputs;
    let steel = finish(Mat::Dark, inputs.place.tower);
    let mullions = by_site(inputs.t, MULLIONS);
    if mullions.is_empty() {
        return;
    }
    let pitches = module(sink);
    let loggias = by_helper(inputs.t, Helper::Loggia);
    for frame in mullions.as_chunks::<PER_FRAME>().0 {
        let (first, mid) = (&frame[0], &frame[PER_FRAME / 2]);
        if !mid.upright() || !frame.windows(2).all(|p| follows(&p[0], &p[1])) {
            continue;
        }
        let Some(slot) = mid.slot(inputs.map) else {
            continue;
        };
        let Some(pitch) = pitches.get(&slot.b) else {
            continue;
        };
        let spacing = mid.local(first.centre)[0].abs();
        let clear = spacing * QUARTERS;
        let [member, h, deep] = mid.size;
        let inside = |b: &StudyBox| {
            let [u, y, d] = mid.local(b.centre);
            u.abs() < clear / HALF && y.abs() < h / HALF && d.abs() < deep
        };
        if loggias.iter().any(inside) {
            continue;
        }
        let basis = mid.basis(inputs.place);
        let ends = END_SETS * inputs.coplanar.set;
        for y in lines(h, *pitch) {
            let solid = basis.boxed(
                [0.0, y - h / HALF, 0.0],
                [clear - ends * HALF, member, deep - INSET * HALF],
            );
            sink.add(Item::Transom, &slot, solid, &steel, mid.tag);
        }
    }
}
