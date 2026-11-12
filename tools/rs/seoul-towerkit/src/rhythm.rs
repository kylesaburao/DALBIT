//! The pier and slot rhythm (`seoul_towerkit_rhythm.py`) and the face query's designed slots on a main face
//! (`seoul_towerkit_face.py`'s `span_at`, `_run`, `_keep_every`, `_screen` and `_recesses` with no cuts). The outlines
//! don't depend on it; the section's edges do (pier stretches `EDGE_STONE`, slots `EDGE_RECESS` `GLASS_SET` deep).

use geom::pymath::dist;
use seoul_core::facts::stone::{FaceKit, TowerStoneSpec};

use crate::error::{Result, TowerKitError};
use crate::form::outline_at;
use crate::plan::{HALVES, py_max, py_min};

/// A stretch `(s0, s1)` along a face, from its first (CCW) point.
pub type Span = (f64, f64);
/// A recessed stretch `(s0, s1, depth)` along a face.
pub type Recess = (f64, f64, f64);

/// `_count(face_len)`: the slots a face that long takes.
fn count(kit: &FaceKit, face_len: f64) -> i64 {
    // floor of a finite plan length over the pitch: well inside i64.
    let n = ((face_len - kit.pier_w()) / kit.pitch()).floor() as i64;
    n.max(0)
}

/// `slots(face_len)`: the slot spans along a main face `face_len` long, centred, the remainder split into the two end
/// piers.
#[must_use]
pub fn slots(kit: &FaceKit, face_len: f64) -> Vec<Span> {
    let n = count(kit, face_len);
    if n == 0 {
        return Vec::new();
    }
    let start = end_pier(kit, face_len);
    (0..n)
        .map(|k| {
            let s0 = start + k as f64 * kit.pitch();
            (s0, s0 + kit.slot_w)
        })
        .collect()
}

/// `end_pier(face_len)`: each end pier's width (half the face when it takes no slot).
#[must_use]
pub fn end_pier(kit: &FaceKit, face_len: f64) -> f64 {
    let n = count(kit, face_len);
    if n == 0 {
        return face_len / HALVES;
    }
    let run = n as f64 * kit.slot_w + (n - 1) as f64 * kit.pier_w();
    (face_len - run) / HALVES
}

/// `kept_piers(count, keep_every)`: which of a face's `count` piers stand through a zone keeping every
/// `keep_every`-th: pier `k` when `min(k, count - 1 - k)` is a multiple of `keep_every`.
pub fn kept_piers(count: usize, keep_every: u32) -> Result<Vec<bool>> {
    if keep_every < 1 {
        return Err(TowerKitError::Zone { keep_every });
    }
    let every = keep_every as usize;
    Ok((0..count).map(|k| k.min(count - 1 - k) % every == 0).collect())
}

/// `span_at(spec, block_index, z)`: the span `(lo, hi)` of the block holding `z` (the frustum rule: its faces split at
/// its z0, its z1 and every band's bottom and top strictly between).
pub fn span_at(spec: &TowerStoneSpec, block_index: usize, z: f64) -> Result<Span> {
    let missing = TowerKitError::BlockHeight { block: block_index, z };
    let Some(block) = spec.form.blocks.get(block_index) else {
        return Err(missing);
    };
    if !(block.z0 <= z && z <= block.z1) {
        return Err(missing);
    }
    let mut marks: Vec<f64> = spec
        .bands
        .iter()
        .flat_map(|&top| [top - spec.kit.band_h, top])
        .filter(|&m| block.z0 < m && m < block.z1)
        .collect();
    marks.sort_by(f64::total_cmp);
    let mut bounds = vec![block.z0];
    bounds.extend(marks);
    bounds.push(block.z1);
    let lo = bounds[..bounds.len() - 1]
        .iter()
        .copied()
        .filter(|&b| b <= z)
        .reduce(py_max)
        .ok_or(TowerKitError::BlockHeight { block: block_index, z })?;
    let hi = bounds
        .iter()
        .copied()
        .filter(|&b| b > lo)
        .reduce(py_min)
        .ok_or(TowerKitError::BlockHeight { block: block_index, z })?;
    Ok((lo, hi))
}

/// `_keep_every(spec, z)`: the zone holding z's `keep_every`; 1 outside the zones.
fn keep_every(spec: &TowerStoneSpec, z: f64) -> u32 {
    spec.zones
        .iter()
        .find(|zone| zone.holds(z))
        .map_or(1, |zone| zone.keep_every)
}

/// `_screen(run, keep_every)`: the run with the piers `kept_piers` doesn't keep dropped.
fn screen(run: &[Span], keep_every: u32) -> Result<Vec<Span>> {
    let Some(&first) = run.first() else {
        return Ok(Vec::new());
    };
    let kept = kept_piers(run.len() + 1, keep_every)?;
    let mut out = vec![first];
    for i in 1..run.len() {
        if kept[i] {
            out.push(run[i]);
        } else if let Some(last) = out.last_mut() {
            last.1 = run[i].1;
        }
    }
    Ok(out)
}

/// `_recesses(spec, block_index, face_index, z, [])`: a main face's slots at z, ascending, each `GLASS_SET` deep.
pub fn recesses(spec: &TowerStoneSpec, block_index: usize, face_index: usize, z: f64) -> Result<Vec<Recess>> {
    let block = spec
        .form
        .blocks
        .get(block_index)
        .ok_or(TowerKitError::BlockHeight { block: block_index, z })?;
    let (lo, hi) = span_at(spec, block_index, z)?;
    let length = |at: f64| {
        let pts = outline_at(block, at);
        dist(pts[face_index], pts[(face_index + 1) % pts.len()])
    };
    let narrow = py_min(length(lo), length(hi));
    let shift = (length(z) - narrow) / HALVES;
    let run: Vec<Span> = slots(&spec.kit, narrow)
        .into_iter()
        .map(|(s0, s1)| (s0 + shift, s1 + shift))
        .collect();
    let mut out: Vec<Recess> = screen(&run, keep_every(spec, z))?
        .into_iter()
        .map(|(s0, s1)| (s0, s1, spec.kit.glass_set))
        .collect();
    out.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1)).then(a.2.total_cmp(&b.2)));
    Ok(out)
}
