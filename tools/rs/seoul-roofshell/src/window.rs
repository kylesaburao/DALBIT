//! `seoul_roof_window.py`: the outline window's R at the return's corners and at a tower edge's beaks. R comes in as a
//! function of bearing (the Shell's `edge_radius`), which may fail.

use seoul_core::facts::shell::{BridgeKind, WindowBridge};

use crate::error::Result;

/// `corner_rise(radius, ray, h)`: how much R's slope in bearing rises across the ray (its second difference over h),
/// else 0.
pub fn corner_rise(radius: &impl Fn(f64) -> Result<f64>, ray: f64, h: f64) -> Result<f64> {
    Ok(0.0_f64.max((radius(ray + h)? - 2.0 * radius(ray)? + radius(ray - h)?) / h))
}

/// `corner_fall(radius, ray, h)`: how much R's slope in bearing falls across the ray, else 0.
pub fn corner_fall(radius: &impl Fn(f64) -> Result<f64>, ray: f64, h: f64) -> Result<f64> {
    Ok(0.0_f64.max(-(radius(ray + h)? - 2.0 * radius(ray)? + radius(ray - h)?) / h))
}

/// `eased(radius_at, jump, x, span)`: R less E's ease x past E's ray, `jump x (1 - x / span) ** 2`, nothing from
/// span on.
#[must_use]
pub fn eased(radius_at: f64, jump: f64, x: f64, span: f64) -> f64 {
    if x >= span {
        return radius_at;
    }
    radius_at - jump * x * (1.0 - x / span).powf(2.0)
}

/// `Bridge.radius(off)`: the bridge's R `off` past its start.
#[must_use]
pub fn bridge_radius(b: &WindowBridge, off: f64) -> f64 {
    let t = off / b.width;
    let (t2, t3) = (t * t, t * t * t);
    (2.0 * t3 - 3.0 * t2 + 1.0) * b.r0
        + (t3 - 2.0 * t2 + t) * b.width * b.d0
        + (3.0 * t2 - 2.0 * t3) * b.r1
        + (t3 - t2) * b.width * b.d1
}

/// `bridge_of(radius, start, end, h)`: the bridge from bearing start to end, meeting R's value at both, its slope at
/// start across it and at end from past it, each over h.
pub fn bridge_of(
    radius: &impl Fn(f64) -> Result<f64>,
    kind: BridgeKind,
    start: f64,
    end: f64,
    h: f64,
) -> Result<WindowBridge> {
    let width = end - start;
    Ok(WindowBridge {
        kind,
        start,
        width,
        r0: radius(start)?,
        r1: radius(end)?,
        d0: (radius(start + h)? - radius(start - h)?) / (2.0 * h),
        d1: (radius(end + h)? - radius(end)?) / h,
    })
}

/// `blended(radius_at, bridged, depth, band)`: the R the window reads `depth` in from the outline under a bridge.
#[must_use]
pub fn blended(radius_at: f64, bridged: f64, depth: f64, band: f64) -> f64 {
    let c = radius_at - bridged;
    if band <= 0.0 || depth <= 0.0 || c == 0.0 {
        return radius_at;
    }
    radius_at - c * (1.0 - (-depth / c.abs()).exp())
}
