//! Ports the study's bars on a face (html lines 384 to 422): `bracket` (a gongpo-like stepped cluster under an eave),
//! `hbar`, `vbar` and `vline`, `frameBars`, and the lattices `diagBars` (bitsal), `gridBars` (tteulsal) and `ajaCell`
//! (ajasal). `u` runs along the face's edge, `y` up and `d` out.

use std::f64::consts::{FRAC_PI_4, SQRT_2};

use crate::Result;
use crate::names::{Helper, Mat};
use crate::study::Tower;
use crate::study::fbox::fbox;
use crate::study::jsmath::js_round;
use crate::study::poly::Edge;

/// The halving divisor (a bar's middle, `(a + b) / 2`).
const HALF: f64 = 2.0;
/// `bracket`'s oak steps, top down: width, height and depth (html line 385, `st`).
const BRACKET_STEPS: [[f64; 3]; 3] = [[8.0, 5.0, 10.0], [15.0, 5.0, 18.0], [22.0, 5.0, 26.0]];
/// The top step's drop below `yTop` (html line 386, `12.5 - 5 * i`).
const BRACKET_DROP: f64 = 12.5;
/// Each step's rise over the one before (html line 386, `5 * i`).
const BRACKET_RISE: f64 = 5.0;
/// A step's setback from its half depth (html line 386, `st[i][2] / 2 - 2`).
const BRACKET_SET: f64 = 2.0;
/// `bracket`'s bronze arms: drop below `yTop`, distance out and width (html lines 387 and 388).
const BRACKET_ARMS: [[f64; 3]; 2] = [[6.5, 13.0, 36.0], [11.5, 7.0, 24.0]];
/// A bronze arm's height (html lines 387 and 388, `2.6 * s`).
const BRACKET_ARM_H: f64 = 2.6;
/// A bronze arm's depth (html lines 387 and 388, `4 * s`).
const BRACKET_ARM_T: f64 = 4.0;
/// A light line's width (html line 392).
const VLINE_W: f64 = 3.0;
/// A light line's depth (html line 392).
const VLINE_T: f64 = 1.2;
/// A lattice frame's bar width over the lattice's (html lines 406 and 412, `bw * 1.6`).
const FRAME_BW: f64 = 1.6;
/// A lattice frame's bar depth over the lattice's (html lines 406 and 412, `bt * 1.3`).
const FRAME_BT: f64 = 1.3;
/// The shortest diagonal `diagBars` draws (html line 401, `s1 - s0 < 2`).
const DIAG_MIN: f64 = 2.0;
/// The fewest cells `gridBars` divides a side into (html line 409, `Math.max(1, ...)`).
const GRID_MIN: f64 = 1.0;
/// `ajaCell`'s cross outline's inset, a share of the cell (html line 415, `w * 0.16`).
const AJA_IN: f64 = 0.16;
/// `ajaCell`'s cross outline's far side, a share of the cell (html line 415, `w * 0.84`).
const AJA_OUT: f64 = 0.84;
/// The thirds `ajaCell`'s cross arms take (html line 416, `/ 3`).
const AJA_THIRDS: f64 = 3.0;

/// `bracket(T, f, u, yTop, s)`: three oak steps and two bronze arms under an eave at `y_top`, scaled `s`.
pub fn bracket(t: &mut Tower, f: &Edge, u: f64, y_top: f64, s: f64) -> Result<()> {
    t.within(Helper::Bracket, |t| {
        for (i, [w, h, deep]) in BRACKET_STEPS.into_iter().enumerate() {
            let rise = BRACKET_RISE * i as f64;
            let (y, d) = (y_top - (BRACKET_DROP - rise) * s, (deep / HALF - BRACKET_SET) * s);
            fbox(t, Mat::Oak, f, u, y, d, w * s, h * s, deep * s, 0.0, 0.0, 0.0)?;
        }
        for [drop, out, w] in BRACKET_ARMS {
            let (h, th) = (BRACKET_ARM_H * s, BRACKET_ARM_T * s);
            fbox(
                t,
                Mat::Bronze,
                f,
                u,
                y_top - drop * s,
                out * s,
                w * s,
                h,
                th,
                0.0,
                0.0,
                0.0,
            )?;
        }
        Ok(())
    })
}

/// `hbar(T, mat, f, ua, ub, y, d, bw, bt)`: a horizontal bar from `ua` to `ub` at `y`, `bw` square and `bt` deep,
/// running past each end by half its width.
#[allow(clippy::too_many_arguments)]
pub fn hbar(t: &mut Tower, mat: Mat, f: &Edge, ua: f64, ub: f64, y: f64, d: f64, bw: f64, bt: f64) -> Result<()> {
    t.within(Helper::Hbar, |t| {
        fbox(
            t,
            mat,
            f,
            (ua + ub) / HALF,
            y,
            d,
            (ub - ua).abs() + bw,
            bw,
            bt,
            0.0,
            0.0,
            0.0,
        )
    })
}

/// `vbar(T, mat, f, u, ya, yb, d, bw, bt)`: a vertical bar at `u` from `ya` to `yb`.
#[allow(clippy::too_many_arguments)]
pub fn vbar(t: &mut Tower, mat: Mat, f: &Edge, u: f64, ya: f64, yb: f64, d: f64, bw: f64, bt: f64) -> Result<()> {
    t.within(Helper::Vbar, |t| {
        fbox(
            t,
            mat,
            f,
            u,
            (ya + yb) / HALF,
            d,
            bw,
            (yb - ya).abs() + bw,
            bt,
            0.0,
            0.0,
            0.0,
        )
    })
}

/// `vline(T, f, u, ya, yb, d)`: a vertical light line at `u` from `ya` to `yb`.
pub fn vline(t: &mut Tower, f: &Edge, u: f64, ya: f64, yb: f64, d: f64) -> Result<()> {
    t.within(Helper::Vline, |t| {
        fbox(
            t,
            Mat::Line,
            f,
            u,
            (ya + yb) / HALF,
            d,
            VLINE_W,
            yb - ya,
            VLINE_T,
            0.0,
            0.0,
            0.0,
        )
    })
}

/// `frameBars(T, mat, f, u0, u1, y0, y1, d, bw, bt)`: the bars round a rectangle: bottom, top, left, right.
#[allow(clippy::too_many_arguments)]
pub fn frame_bars(
    t: &mut Tower,
    mat: Mat,
    f: &Edge,
    u0: f64,
    u1: f64,
    y0: f64,
    y1: f64,
    d: f64,
    bw: f64,
    bt: f64,
) -> Result<()> {
    t.within(Helper::FrameBars, |t| {
        hbar(t, mat, f, u0, u1, y0, d, bw, bt)?;
        hbar(t, mat, f, u0, u1, y1, d, bw, bt)?;
        vbar(t, mat, f, u0, y0, y1, d, bw, bt)?;
        vbar(t, mat, f, u1, y0, y1, d, bw, bt)
    })
}

/// `diagBars(T, mat, f, u0, u1, y0, y1, sp, d, bw, bt)` (bitsal): diagonals both ways every `sp` across the rectangle,
/// then its frame.
#[allow(clippy::too_many_arguments)]
pub fn diag_bars(
    t: &mut Tower,
    mat: Mat,
    f: &Edge,
    u0: f64,
    u1: f64,
    y0: f64,
    y1: f64,
    sp: f64,
    d: f64,
    bw: f64,
    bt: f64,
) -> Result<()> {
    t.within(Helper::DiagBars, |t| {
        let (w, h, step) = (u1 - u0, y1 - y0, sp * SQRT_2);
        let mut c = -h + step / HALF;
        while c < w {
            let (s0, s1) = (0.0_f64.max(-c), h.min(w - c));
            if s1 - s0 >= DIAG_MIN {
                let (sm, len) = ((s0 + s1) / HALF, (s1 - s0) * SQRT_2);
                fbox(t, mat, f, u0 + c + sm, y0 + sm, d, bw, len, bt, 0.0, -FRAC_PI_4, 0.0)?;
                fbox(t, mat, f, u0 + c + sm, y1 - sm, d, bw, len, bt, 0.0, FRAC_PI_4, 0.0)?;
            }
            c += step;
        }
        frame_bars(t, mat, f, u0, u1, y0, y1, d, bw * FRAME_BW, bt * FRAME_BT)
    })
}

/// `gridBars(T, mat, f, u0, u1, y0, y1, cell, d, bw, bt)` (tteulsal): a grid of about `cell` across the rectangle,
/// the verticals then the horizontals, then its frame.
#[allow(clippy::too_many_arguments)]
pub fn grid_bars(
    t: &mut Tower,
    mat: Mat,
    f: &Edge,
    u0: f64,
    u1: f64,
    y0: f64,
    y1: f64,
    cell: f64,
    d: f64,
    bw: f64,
    bt: f64,
) -> Result<()> {
    t.within(Helper::GridBars, |t| {
        let nx = GRID_MIN.max(js_round((u1 - u0) / cell));
        let ny = GRID_MIN.max(js_round((y1 - y0) / cell));
        let mut i = 1.0;
        while i < nx {
            vbar(t, mat, f, u0 + (u1 - u0) * i / nx, y0, y1, d, bw, bt)?;
            i += 1.0;
        }
        let mut i = 1.0;
        while i < ny {
            hbar(t, mat, f, u0, u1, y0 + (y1 - y0) * i / ny, d, bw, bt)?;
            i += 1.0;
        }
        frame_bars(t, mat, f, u0, u1, y0, y1, d, bw * FRAME_BW, bt * FRAME_BT)
    })
}

/// `ajaCell(T, mat, f, u0, y0, w, h, d, bw, bt)` (ajasal): a cross outline in a `w` by `h` cell, tied to the cell's
/// frame by four bars, then the frame.
#[allow(clippy::too_many_arguments)]
pub fn aja_cell(
    t: &mut Tower,
    mat: Mat,
    f: &Edge,
    u0: f64,
    y0: f64,
    w: f64,
    h: f64,
    d: f64,
    bw: f64,
    bt: f64,
) -> Result<()> {
    t.within(Helper::AjaCell, |t| {
        let (x0, x1, a0, a1) = (u0 + w * AJA_IN, u0 + w * AJA_OUT, y0 + h * AJA_IN, y0 + h * AJA_OUT);
        let (xa, xb) = (x0 + (x1 - x0) / AJA_THIRDS, x1 - (x1 - x0) / AJA_THIRDS);
        let (ya, yb) = (a0 + (a1 - a0) / AJA_THIRDS, a1 - (a1 - a0) / AJA_THIRDS);
        let hb = |t: &mut Tower, p: f64, q: f64, y: f64| hbar(t, mat, f, p, q, y, d, bw, bt);
        let vb = |t: &mut Tower, u: f64, p: f64, q: f64| vbar(t, mat, f, u, p, q, d, bw, bt);
        hb(t, xa, xb, a0)?;
        vb(t, xb, a0, ya)?;
        hb(t, xb, x1, ya)?;
        vb(t, x1, ya, yb)?;
        hb(t, xb, x1, yb)?;
        vb(t, xb, yb, a1)?;
        hb(t, xa, xb, a1)?;
        vb(t, xa, yb, a1)?;
        hb(t, x0, xa, yb)?;
        vb(t, x0, ya, yb)?;
        hb(t, x0, xa, ya)?;
        vb(t, xa, a0, ya)?;
        vb(t, (xa + xb) / HALF, y0, a0)?;
        vb(t, (xa + xb) / HALF, a1, y0 + h)?;
        hb(t, u0, x0, (ya + yb) / HALF)?;
        hb(t, x1, u0 + w, (ya + yb) / HALF)?;
        frame_bars(t, mat, f, u0, u0 + w, y0, y0 + h, d, bw, bt)
    })
}
