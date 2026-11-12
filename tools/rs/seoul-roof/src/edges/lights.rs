//! A spine's uplights (`seoul_roof_edges._spine_lights`): at (q + 1/2) L / n along its centre curve, n = L /
//! `UPLIGHT_PITCH` rounded, a housing each side, its inner face on the spine's oak side, `UPLIGHT_LIFT` over the
//! spine's underside, its top under the ribs' ends (`RIB_H` and `COPLANAR_SET` under the spine's top). Decision 1: no
//! station is left out at a fin.

use geom::Vec3;
use seoul_core::consts::RoofDims;
use seoul_core::facts::SpineCurve;

use crate::edges::consts::{EdgeKit, SPINE_SIDES, UPLIGHT_D, UPLIGHT_H, UPLIGHT_LIFT, UPLIGHT_W};
use crate::edges::error::{EdgesError, Result};
use crate::edges::vecs::{dist, flat, left, unit, unit2, up_of};
use crate::names::rows::{model, tower_model};

/// A spine's uplights (`SpineLights`).
#[derive(Clone, Debug, PartialEq)]
pub struct SpineLights {
    /// The tower's index in the shell's order.
    pub i: usize,
    /// Its model's name.
    pub name: String,
    /// The housings' axis ends, a pair (`SPINE_SIDES`) per station.
    pub housings: Vec<[Vec3; 2]>,
    /// The stations.
    pub stations: usize,
}

/// `_spine_lights`: spine i's uplights along its curve.
pub fn spine_lights(i: usize, curve: &SpineCurve, kit: &EdgeKit) -> Result<SpineLights> {
    let pts = &curve.points;
    let (sw, sh) = (curve.section.w, curve.section.h);
    if -sh / 2.0 + UPLIGHT_LIFT + UPLIGHT_H > sh / 2.0 - RoofDims::RIB_H - kit.coplanar_set {
        return Err(EdgesError::Shallow(curve.tower, sh));
    }
    let mut run = vec![0.0];
    for w in pts.windows(2) {
        run.push(run[run.len() - 1] + dist(w[0], w[1]));
    }
    let total = run[run.len() - 1];
    let n = (total / RoofDims::UPLIGHT_PITCH).round_ties_even().max(1.0) as usize;
    let mut housings = Vec::with_capacity(n * SPINE_SIDES.len());
    for q in 0..n {
        let target = (q as f64 + 0.5) * total / n as f64;
        let j = (0..pts.len() - 1)
            .find(|&k| run[k + 1] >= target)
            .ok_or(EdgesError::ZeroLength("a spine curve"))?;
        let u = unit(pts[j + 1] - pts[j], "a spine curve's chord")?;
        let c = pts[j] + u * (target - run[j]);
        let across = flat(left(unit2(u.plan(), "a spine curve's plan run")?), 0.0);
        let low = c + up_of(u)? * (-sh / 2.0 + UPLIGHT_LIFT + UPLIGHT_H / 2.0);
        for side in SPINE_SIDES {
            let h = low + across * (side * (sw / 2.0 + UPLIGHT_D / 2.0));
            housings.push([h - u * (UPLIGHT_W / 2.0), h + u * (UPLIGHT_W / 2.0)]);
        }
    }
    Ok(SpineLights {
        i,
        name: tower_model(model::SPINE_LIGHTS, &[curve.tower]),
        housings,
        stations: n,
    })
}
