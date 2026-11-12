//! `seoul_towerkit_eave.split`: an eave segment cut at a share of its length, for a break inside a segment (the face
//! query's eave above its level top cuts each segment its top line crosses).

use geom::{Vec2, Vec3};

use crate::eave::{EaveSegment, mitre};
use crate::error::{Result, TowerKitError};

fn lerp3(a: Vec3, b: Vec3, t: f64) -> Vec3 {
    Vec3::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
}

/// `split(seg, t)`: `seg` cut at the share `t` (`0 < t < 1`) of its length, every field interpolated; the cut's mitre
/// is straight (the segment's own normal).
pub fn split(seg: &EaveSegment, t: f64) -> Result<(EaveSegment, EaveSegment)> {
    if !(0.0 < t && t < 1.0) {
        return Err(TowerKitError::Eave {
            reason: format!("split: the share {t} isn't inside the segment"),
        });
    }
    let cut = |pair: &[Vec3; 2]| lerp3(pair[0], pair[1], t);
    let inner = Vec2::new(
        seg.inner[0].x + (seg.inner[1].x - seg.inner[0].x) * t,
        seg.inner[0].y + (seg.inner[1].y - seg.inner[0].y) * t,
    );
    let proj = seg.proj[0] + (seg.proj[1] - seg.proj[0]) * t;
    let lift = seg.lift[0] + (seg.lift[1] - seg.lift[0]) * t;
    let (b, tp, ti, bi) = (
        cut(&seg.bottom),
        cut(&seg.top),
        cut(&seg.top_inner),
        cut(&seg.bottom_inner),
    );
    let straight = mitre(seg.normal, seg.normal);
    let first = EaveSegment {
        side: seg.side,
        inner: [seg.inner[0], inner],
        bottom: [seg.bottom[0], b],
        top: [seg.top[0], tp],
        proj: [seg.proj[0], proj],
        lift: [seg.lift[0], lift],
        top_inner: [seg.top_inner[0], ti],
        bottom_inner: [seg.bottom_inner[0], bi],
        normal: seg.normal,
        mitre: [seg.mitre[0], straight],
        level: seg.level,
    };
    let second = EaveSegment {
        side: seg.side,
        inner: [inner, seg.inner[1]],
        bottom: [b, seg.bottom[1]],
        top: [tp, seg.top[1]],
        proj: [proj, seg.proj[1]],
        lift: [lift, seg.lift[1]],
        top_inner: [ti, seg.top_inner[1]],
        bottom_inner: [bi, seg.bottom_inner[1]],
        normal: seg.normal,
        mitre: [straight, seg.mitre[1]],
        level: seg.level,
    };
    Ok((first, second))
}
