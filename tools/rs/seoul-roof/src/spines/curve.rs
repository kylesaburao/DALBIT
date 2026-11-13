//! A spine's centre curve (`seoul_roof.spine_curves_of`): S less half the spine's depth along the Shell's spine line,
//! eased over `SPINE_EASE` from the spring's height, kept under S (rule A2) and cut where its end plate last leaves the
//! tower's `fixture` keep-outs (rule A3). Design decision 1 leaves no fin hole, so nothing else cuts it.
//!
//! - [`eased`]: the Shell's spine line less h/2, eased to the spring's height (the Python's `pts`).
//! - [`under_s`] (A2): the Python's `_under_s` pass, iterated until no chord's flat top, `w` wide, stands over S by
//!   more than `SPINE_OVER_S` at `SPINE_UNDER_AT` (the drop only lowers, and each pass cuts the worst chord's height
//!   over S by at least a quarter, so it converges; a pass that doesn't is an error). The spring end keeps its height
//!   (the Python's `drop[0] = 0`), so its own samples are left out of the measure: no drop reaches them, and where they
//!   stand over S ([`over_at_spring`]) the Python's three passes keep lowering the next point without settling.
//! - [`cut_end`] (A3): the end plate (`w` across, `RoofDims::FIT_TOL` along, `h` plumb, square to the curve's plan direction)
//!   swept along each chord against the keep-outs exactly ([`swept_overlap`]); the curve starts at the last exit,
//!   leaving out the next point when the exit lies past its chord's middle (no sliver bay).

use geom::prepared::Prepared;
use geom::pymath::dist;
use geom::solid::prism::Prism;
use geom::{Solid, Vec2, Vec3};
use keepout::{KeepOutClass, KeepOutSource};
use seoul_core::consts::roof_dims::RoofDims;
use seoul_core::facts::shell::{Seat, ShellData};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{MemberSection, SpineCurve};
use seoul_roofshell::ShellEval;
use seoul_roofshell::plane::unit2;

use crate::spines::consts::{SPINE_OVER_S, SPINE_SAMPLES, SPINE_UNDER_AT};
use crate::spines::error::{Result, SpineError};
use crate::spines::sweep::swept_overlap;

/// The share of a chord past which the cut leaves the chord's far point out (`_cut_end`'s `hi > 0.5`).
const SKIP_PAST: f64 = 0.5;
/// The sides of the spine's flat top, about its centre line (`_under_s`'s `side`).
const SIDES: [f64; 2] = [-1.0, 1.0];
/// The end plate's corners as (along, across) signs (`_plate`'s order).
const PLATE_SIGNS: [(f64, f64); 4] = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)];

/// The seat's index in the Shell's order.
pub fn seat_index(shell: &ShellData, seat: &Seat) -> Result<usize> {
    shell
        .seats
        .iter()
        .position(|s| s.key == seat.key)
        .ok_or(SpineError::NoSeat(seat.key))
}

/// The Shell's spine line `i` (`SPINE_SAMPLES` intervals) less h/2, eased from the spring's height over `SPINE_EASE`.
pub fn eased(shell: &ShellData, i: usize, section: MemberSection) -> Result<Vec<Vec3>> {
    let h = section.h;
    let z = shell.seats[i].deck_z - h / 2.0;
    let line = shell.spine(i, SPINE_SAMPLES)?;
    let first = line
        .first()
        .copied()
        .ok_or(SpineError::ShortCurve(shell.seats[i].key))?;
    let off = z - (first.z - h / 2.0);
    Ok(line
        .iter()
        .map(|p| {
            let share = (1.0 - dist(p.plan(), first.plan()) / RoofDims::SPINE_EASE).max(0.0);
            Vec3::new(p.x, p.y, p.z - h / 2.0 + off * share)
        })
        .collect())
}

/// A chord's height over S: its flat top at `SPINE_UNDER_AT` either side, the worst, leaving out its start's samples
/// when `pinned` (the spring end, which keeps its height); `None` for a chord of no plan length.
fn chord_over(shell: &ShellData, a: Vec3, b: Vec3, s: MemberSection, pinned: bool) -> Result<Option<f64>> {
    let length = dist(a.plan(), b.plan());
    if length <= 0.0 {
        return Ok(None);
    }
    let across = Vec2::new(-(b.y - a.y) / length * s.w / 2.0, (b.x - a.x) / length * s.w / 2.0);
    let mut worst = f64::NEG_INFINITY;
    for t in SPINE_UNDER_AT {
        if pinned && t == 0.0 {
            continue;
        }
        for side in SIDES {
            let p = Vec2::new(
                a.x + (b.x - a.x) * t + side * across.x,
                a.y + (b.y - a.y) * t + side * across.y,
            );
            worst = worst.max(a.z + (b.z - a.z) * t + s.h / 2.0 - shell.height(p)?);
        }
    }
    Ok(Some(worst))
}

/// Rule A2 (module doc): `pts` lowered until every chord's top stands at most `SPINE_OVER_S` over S, the spring end's
/// own samples aside (it keeps its height, so no drop reaches them).
pub fn under_s(shell: &ShellData, i: usize, pts: &[Vec3], s: MemberSection) -> Result<Vec<Vec3>> {
    let tower = shell.seats[i].key;
    let mut out = pts.to_vec();
    let mut last = f64::INFINITY;
    loop {
        let mut drop = vec![0.0_f64; out.len()];
        let mut worst = f64::NEG_INFINITY;
        for k in 0..out.len().saturating_sub(1) {
            let Some(over) = chord_over(shell, out[k], out[k + 1], s, k == 0)? else {
                continue;
            };
            worst = worst.max(over);
            if over > SPINE_OVER_S {
                drop[k] = drop[k].max(over);
                drop[k + 1] = drop[k + 1].max(over);
            }
        }
        if worst <= SPINE_OVER_S {
            return Ok(out);
        }
        if worst >= last {
            return Err(SpineError::UnderStalled { tower, over: worst });
        }
        last = worst;
        drop[0] = 0.0;
        for (p, d) in out.iter_mut().zip(drop) {
            p.z -= d;
        }
    }
}

/// How far the spring end's own samples stand over S (rule A2 leaves them: the spring end keeps its height).
pub fn over_at_spring(shell: &ShellData, pts: &[Vec3], s: MemberSection) -> Result<f64> {
    let (Some(&a), Some(&b)) = (pts.first(), pts.get(1)) else {
        return Ok(f64::NEG_INFINITY);
    };
    let length = dist(a.plan(), b.plan());
    let across = Vec2::new(-(b.y - a.y) / length * s.w / 2.0, (b.x - a.x) / length * s.w / 2.0);
    let mut worst = f64::NEG_INFINITY;
    for side in SIDES {
        let p = Vec2::new(a.x + side * across.x, a.y + side * across.y);
        worst = worst.max(a.z + s.h / 2.0 - shell.height(p)?);
    }
    Ok(worst)
}

/// The end plate centred at `c`, square to the plan direction `u` (`_plate`), as a plumb prism `h` tall.
pub fn plate(c: Vec3, u: Vec2, s: MemberSection) -> Result<Prepared> {
    let left = Vec2::new(-u.y * s.w / 2.0, u.x * s.w / 2.0);
    let half = RoofDims::FIT_TOL / 2.0;
    let corners: Vec<Vec2> = PLATE_SIGNS
        .iter()
        .map(|&(su, sl)| Vec2::new(c.x + su * u.x * half + sl * left.x, c.y + su * u.y * half + sl * left.y))
        .collect();
    let prism = Prism::new(&corners, c.z - s.h / 2.0, c.z + s.h / 2.0)?;
    Ok(Prepared::new(&Solid::Prism(prism))?)
}

/// Where the curve's end plate last leaves the keep-outs: the chord and the share along it, or `None` when it never
/// meets one.
fn last_exit<S: KeepOutSource + ?Sized>(
    pts: &[Vec3],
    s: MemberSection,
    keep: &S,
    classes: &[KeepOutClass],
) -> Result<Option<(usize, f64)>> {
    let (Some(first), Some(end)) = (pts.first(), pts.last()) else {
        return Ok(None);
    };
    let u = unit2(end.plan() - first.plan(), "a spine's plan direction")?;
    let mut best: Option<(usize, f64)> = None;
    for k in 0..pts.len().saturating_sub(1) {
        let (a, b) = (pts[k], pts[k + 1]);
        let start = plate(a, u, s)?;
        let reach = start.aabb().union(plate(b, u, s)?.aabb());
        for hit in keep.near(&reach, classes)? {
            let Some((lo, hi)) = swept_overlap(&start, b - a, &*hit.prepare()?) else {
                continue;
            };
            if hi <= 0.0 || lo >= 1.0 {
                continue;
            }
            let share = hi.min(1.0);
            if best.is_none_or(|(j, t)| (k, share) > (j, t)) {
                best = Some((k, share));
            }
        }
    }
    Ok(best)
}

/// Rule A3 (module doc): the curve from its last exit from `classes`' keep-outs, or `None` when no keep-out meets it.
pub fn cut_end<S: KeepOutSource + ?Sized>(
    tower: TowerKey,
    pts: &[Vec3],
    s: MemberSection,
    keep: &S,
    classes: &[KeepOutClass],
) -> Result<Option<Vec<Vec3>>> {
    let Some((k, t)) = last_exit(pts, s, keep, classes)? else {
        return Ok(None);
    };
    if k + 2 >= pts.len() && t >= 1.0 {
        return Err(SpineError::EndsInStop(tower));
    }
    let (a, b) = (pts[k], pts[k + 1]);
    let at = Vec3::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);
    let rest = if t > SKIP_PAST { k + 2 } else { k + 1 };
    let mut out = vec![at];
    out.extend_from_slice(pts.get(rest..).unwrap_or_default());
    Ok(Some(out))
}

/// The tower's spine curve (module doc): its stages in order, cut against the `fixture` keep-outs `keep` holds.
pub fn spine_curve<S: KeepOutSource + ?Sized>(
    shell: &ShellData,
    seat: &Seat,
    keep: &S,
    fixture: &KeepOutClass,
) -> Result<SpineCurve> {
    let i = seat_index(shell, seat)?;
    let section = seat.spine_section;
    let under = under_s(shell, i, &eased(shell, i, section)?, section)?;
    let (spring, points) = match cut_end(seat.key, &under, section, keep, std::slice::from_ref(fixture))? {
        Some(kept) => (kept.first().copied().ok_or(SpineError::ShortCurve(seat.key))?, kept),
        None => (seat.spring.at_z(shell.seats[i].deck_z - section.h / 2.0), under),
    };
    Ok(SpineCurve {
        tower: seat.key,
        spring,
        points,
        section,
    })
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;
    use graph::NodeId;
    use keepout::{Clearance, KeepOut};

    const SECTION: MemberSection = MemberSection { w: 2.0, h: 2.0 };

    /// A thin slanted wall whose box meets the chord's sweep but which the plate meets only past the chord's end.
    fn wall_past_the_end() -> Vec<KeepOut> {
        let poly = [
            Vec2::new(12.0, -5.0),
            Vec2::new(12.2, -5.0),
            Vec2::new(10.2, 5.0),
            Vec2::new(10.0, 5.0),
        ];
        let raw = Solid::Prism(Prism::new(&poly, -5.0, 5.0).unwrap());
        let owner = NodeId::new("seoul.roof.keepoff.test").unwrap();
        let class = crate::names::keepout::class(crate::names::keepout::FIXTURE).unwrap();
        vec![KeepOut::inflated(owner, class, &raw, Clearance::new("FIXTURE_CLEAR", 0.0).unwrap()).unwrap()]
    }

    #[test]
    fn a_keep_out_past_the_chords_end_cuts_nothing() {
        let keep = wall_past_the_end();
        let class = keep[0].class().clone();
        let pts = [Vec3::new(0.0, 0.0, 0.0), Vec3::new(10.0, 0.0, 0.0)];
        let got = cut_end(TowerKey::Needle, &pts, SECTION, keep.as_slice(), &[class]).unwrap();
        assert!(got.is_none());
    }

    #[test]
    fn the_curve_starts_at_the_last_exit() {
        let keep = wall_past_the_end();
        let class = keep[0].class().clone();
        let pts = [
            Vec3::new(0.0, 0.0, 0.0),
            Vec3::new(10.0, 0.0, 0.0),
            Vec3::new(20.0, 0.0, 0.0),
        ];
        let got = cut_end(TowerKey::Needle, &pts, SECTION, keep.as_slice(), &[class])
            .unwrap()
            .unwrap();
        // The wall's far side runs from (12.2, -5) to (10.2, 5): at the plate's corner y = -1 it stands at x = 11.4,
        // which the plate's back face, `RoofDims::FIT_TOL` / 2 behind its centre, leaves last.
        assert!(
            (got[0].x - (11.4 + RoofDims::FIT_TOL / 2.0)).abs() < 1e-9,
            "{:?}",
            got[0]
        );
        assert_eq!(
            got.len(),
            2,
            "the exit lies before the chord's middle: its far point kept"
        );
    }
}
