//! Onset envelopes and the FFT, and the band lag, with CPython's arithmetic step for step.

use std::f64::consts::PI;

use crate::consts::{GRID, HOLE_MAX, LAG_MAX, SMOOTH_CELLS};
use crate::log::Point;
use crate::py::{self, fsum};

/// The mean level per GRID cell over `[0, duration]`, holes up to HOLE_MAX interpolated, `None` in a gap.
#[must_use]
pub fn grid(points: &[Point], duration: f64) -> Vec<Option<f64>> {
    let n = usize::try_from(py::int(duration / GRID) + 1).unwrap_or(0);
    let mut total = vec![0.0; n];
    let mut count = vec![0_usize; n];
    for &(t, v) in points {
        if let Ok(i) = usize::try_from(py::int(t / GRID))
            && i < n
        {
            total[i] += v;
            count[i] += 1;
        }
    }
    let mut out: Vec<Option<f64>> = (0..n)
        .map(|i| {
            if count[i] > 0 {
                Some(total[i] / count[i] as f64)
            } else {
                None
            }
        })
        .collect();
    let hole = usize::try_from(py::int(HOLE_MAX / GRID)).unwrap_or(0);
    let mut last: Option<usize> = None;
    let mut i = 0;
    while i < n {
        if out[i].is_some() {
            last = Some(i);
            i += 1;
            continue;
        }
        let mut j = i;
        while j < n && out[j].is_none() {
            j += 1;
        }
        if let Some(l) = last
            && j < n
            && j - i <= hole
            && let (Some(a), Some(b)) = (out[l], out[j])
        {
            for (k, cell) in out.iter_mut().enumerate().take(j).skip(i) {
                *cell = Some(a + (b - a) * (k - l) as f64 / (j - l) as f64);
            }
        }
        i = j;
    }
    out
}

/// The demeaned positive log-level difference per cell, and which cells are known.
#[must_use]
pub fn onset(levels: &[Option<f64>], quiet: f64) -> (Vec<f64>, Vec<bool>) {
    let logs: Vec<Option<f64>> = levels.iter().map(|v| v.map(|v| (v + quiet).log10())).collect();
    let n = logs.len();
    let mut raw = vec![0.0; n];
    let mut valid = vec![false; n];
    for i in 1..n {
        if let (Some(a), Some(b)) = (logs[i - 1], logs[i]) {
            valid[i] = true;
            raw[i] = py::max2(0.0, b - a);
        }
    }
    let known: Vec<f64> = (0..n).filter(|&i| valid[i]).map(|i| raw[i]).collect();
    let mean = if known.is_empty() {
        0.0
    } else {
        fsum(known.iter().copied()) / known.len() as f64
    };
    let env = (0..n).map(|i| if valid[i] { raw[i] - mean } else { 0.0 }).collect();
    (env, valid)
}

/// A complex number, with Python's `complex` arithmetic.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Complex {
    pub re: f64,
    pub im: f64,
}

impl Complex {
    #[must_use]
    pub fn real(re: f64) -> Self {
        Self { re, im: 0.0 }
    }

    /// `e ** (i * theta)`.
    #[must_use]
    pub fn turn(theta: f64) -> Self {
        Self {
            re: theta.cos(),
            im: theta.sin(),
        }
    }

    /// The complex conjugate.
    #[must_use]
    pub fn conj(self) -> Self {
        Self {
            re: self.re,
            im: -self.im,
        }
    }

    /// `self * k` for a real `k`.
    #[must_use]
    pub fn scale(self, k: f64) -> Self {
        Self {
            re: self.re * k,
            im: self.im * k,
        }
    }

    /// `abs(z)`: the C library's `hypot`.
    #[must_use]
    pub fn abs(self) -> f64 {
        self.re.hypot(self.im)
    }
}

impl std::ops::Add for Complex {
    type Output = Self;

    fn add(self, o: Self) -> Self {
        Self {
            re: self.re + o.re,
            im: self.im + o.im,
        }
    }
}

impl std::ops::Sub for Complex {
    type Output = Self;

    fn sub(self, o: Self) -> Self {
        Self {
            re: self.re - o.re,
            im: self.im - o.im,
        }
    }
}

impl std::ops::Mul for Complex {
    type Output = Self;

    fn mul(self, o: Self) -> Self {
        Self {
            re: self.re * o.re - self.im * o.im,
            im: self.re * o.im + self.im * o.re,
        }
    }
}

/// The iterative radix-2 FFT, forward and unnormalised, of a power-of-two length.
fn fft(values: Vec<Complex>) -> Vec<Complex> {
    let n = values.len();
    let mut out = values;
    let mut j = 0_usize;
    for i in 1..n {
        let mut bit = n >> 1;
        while j & bit != 0 {
            j ^= bit;
            bit >>= 1;
        }
        j ^= bit;
        if i < j {
            out.swap(i, j);
        }
    }
    let mut length = 2;
    while length <= n {
        let half = length / 2;
        // cmath.exp(-2j * math.pi * k / length): exp(0) times the cosine and sine of ((-2 pi) * k) / length
        let twiddles: Vec<Complex> = (0..half)
            .map(|k| {
                let theta = -2.0 * PI * k as f64 / length as f64;
                Complex {
                    re: theta.cos(),
                    im: theta.sin(),
                }
            })
            .collect();
        for start in (0..n).step_by(length) {
            for (k, &w) in twiddles.iter().enumerate() {
                let even = out[start + k];
                let odd = w * out[start + k + half];
                out[start + k] = even + odd;
                out[start + k + half] = even - odd;
            }
        }
        length *= 2;
    }
    out
}

/// The autocorrelation at every lag, normalised to 1 at lag 0.
#[must_use]
pub fn autocorrelation(values: &[f64]) -> Vec<f64> {
    let n = values.len();
    let mut size = 1;
    while size < 2 * n {
        size *= 2;
    }
    let padded = values
        .iter()
        .copied()
        .chain(std::iter::repeat_n(0.0, size - n))
        .map(Complex::real)
        .collect();
    let power = fft(padded)
        .into_iter()
        .map(|z| Complex::real(py::pow2(z.abs())))
        .collect();
    // the power spectrum is real and even, so its forward FFT is the inverse
    let back = fft(power);
    let ac: Vec<f64> = back[..n].iter().map(|z| z.re).collect();
    match ac.first() {
        Some(&a0) if a0 > 0.0 => ac.iter().map(|x| x / a0).collect(),
        _ => vec![0.0; n],
    }
}

/// `values` read at the fractional index `x`, linear between neighbours, the last value past the end.
#[must_use]
pub fn at(values: &[f64], x: f64) -> f64 {
    let i = py::int(x);
    match usize::try_from(i) {
        Ok(i) if i + 1 < values.len() => values[i] + (values[i + 1] - values[i]) * (x - i as f64),
        _ => values.last().copied().unwrap_or(0.0),
    }
}

/// The positive envelope under a triangular window of SMOOTH_CELLS either side.
#[must_use]
pub fn smoothed(env: &[f64], valid: &[bool]) -> Vec<f64> {
    let n = env.len();
    let pos: Vec<f64> = (0..n)
        .map(|i| if valid[i] { py::max2(env[i], 0.0) } else { 0.0 })
        .collect();
    let weights: Vec<f64> = (0..=2 * SMOOTH_CELLS)
        .map(|k| (SMOOTH_CELLS + 1 - k.abs_diff(SMOOTH_CELLS)) as f64)
        .collect();
    let total: f64 = weights.iter().sum();
    let mut out = vec![0.0; n];
    for i in SMOOTH_CELLS..n.saturating_sub(SMOOTH_CELLS) {
        out[i] = fsum(weights.iter().enumerate().map(|(k, w)| pos[i + k - SMOOTH_CELLS] * w)) / total;
    }
    out
}

/// The lag (s) at which the bass onset envelope best matches the rms's.
#[must_use]
pub fn band_lag(rms_env: &[f64], bass_env: &[f64]) -> f64 {
    let n = rms_env.len().min(bass_env.len());
    let mut best: Option<f64> = None;
    let mut lag = 0;
    for k in 0..=usize::try_from(py::int(LAG_MAX / GRID)).unwrap_or(0) {
        let score = fsum((0..n.saturating_sub(k)).map(|i| rms_env[i] * bass_env[i + k]));
        if best.is_none_or(|b| score > b) {
            best = Some(score);
            lag = k;
        }
    }
    lag as f64 * GRID
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn grid_fills_short_holes_only() {
        // cells 0, 2 and 9 known: the one-cell hole fills, the long one (past HOLE_MAX) stays a gap
        let points = [(0.001, 1.0), (0.021, 3.0), (0.091, 5.0)];
        let g = grid(&points, 0.095);
        assert_eq!(g[1], Some(2.0));
        assert_eq!(g[2], Some(3.0));
        assert!(g[3..9].iter().all(Option::is_none));
    }

    #[test]
    fn autocorrelation_is_one_at_lag_zero() {
        let ac = autocorrelation(&[1.0, 0.0, 1.0, 0.0]);
        assert_eq!(ac[0], 1.0);
        assert!((ac[2] - 0.5).abs() < 1e-12);
    }
}
