"""Dependency-free DSP teaching references; not a full MP3/mood pipeline.

FFT and frame features run on PCM arrays. Audio decoding, trained models, beat/
section tracking, confidence calibration and corpus validation are NOT bundled.
"""
from __future__ import annotations
import cmath
import math
from typing import Sequence


def fft(samples: Sequence[complex | float]) -> list[complex]:
    """Iterative radix-2 FFT, forward transform unnormalized."""
    n = len(samples)
    if n < 2 or n & (n - 1):
        raise ValueError("FFT length must be a power of two >= 2")
    result = [complex(x) for x in samples]
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            result[i], result[j] = result[j], result[i]
    length = 2
    while length <= n:
        root = cmath.exp(-2j * math.pi / length)
        for start in range(0, n, length):
            w = 1 + 0j
            for offset in range(length // 2):
                even = result[start + offset]
                odd = w * result[start + offset + length // 2]
                result[start + offset], result[start + offset + length // 2] = even + odd, even - odd
                w *= root
        length *= 2
    return result


def percentile(values: Sequence[float], p: float) -> float:
    if not values or not 0 <= p <= 1 or not all(math.isfinite(v) for v in values):
        raise ValueError("Invalid percentile")
    x = sorted(values)
    index = (len(x) - 1) * p
    a, b = math.floor(index), math.ceil(index)
    return x[a] + (x[b] - x[a]) * (index - a)


def robust_normalize(values: Sequence[float], low: float = 0.1, high: float = 0.9) -> list[float]:
    if not 0 <= low < high <= 1:
        raise ValueError("Invalid percentile range")
    lo, hi = percentile(values, low), percentile(values, high)
    if hi - lo < 1e-12:
        return [0.0] * len(values)
    return [min(max((v - lo) / (hi - lo), 0), 1) for v in values]


def frame_features(samples: Sequence[float], sample_rate: float,
                   previous_magnitudes: Sequence[float] | None = None) -> dict:
    n = len(samples)
    if n < 2 or sample_rate <= 0 or not math.isfinite(sample_rate) or not all(math.isfinite(x) for x in samples):
        raise ValueError("Invalid PCM frame")
    window = [x * (0.5 - 0.5 * math.cos(2 * math.pi * i / (n - 1))) for i, x in enumerate(samples)]
    spectrum = fft(window)[:n // 2 + 1]
    magnitude = [abs(x) for x in spectrum]
    total = sum(magnitude)
    centroid = sum(i * sample_rate / n * m for i, m in enumerate(magnitude)) / total if total > 1e-12 else 0.0
    flux = 0.0
    if previous_magnitudes is not None:
        if len(previous_magnitudes) != len(magnitude):
            raise ValueError("Mismatched spectrum sizes")
        flux = sum(max(math.log1p(a) - math.log1p(b), 0) ** 2 for a, b in zip(magnitude, previous_magnitudes))
    band_edges = [(20, 150), (150, 2000), (2000, sample_rate / 2)]
    bands = [sum(m * m for i, m in enumerate(magnitude) if lo <= i * sample_rate / n < hi)
             for lo, hi in band_edges]
    return {"rms": math.sqrt(sum(x * x for x in samples) / n), "centroid_hz": centroid,
            "positive_log_flux": flux, "band_power": bands, "magnitudes": magnitude}


def correlation_offset(reference: Sequence[float], observed: Sequence[float], max_lag: int) -> tuple[int, float]:
    """Returns lag where observed[i+lag] best matches reference[i].

    Each overlap is demeaned and normalized; at least half the shorter sequence
    must overlap. Positive lag means playback features arrive later. Ambiguous
    periodic signals still need multiple anchors and manual verification.
    """
    if max_lag < 0 or min(len(reference), len(observed)) < 4:
        raise ValueError("Insufficient alignment data")
    best = (-math.inf, 0)
    required = max(4, min(len(reference), len(observed)) // 2)
    for lag in range(-max_lag, max_lag + 1):
        pairs = [(reference[i], observed[i + lag]) for i in range(len(reference)) if 0 <= i + lag < len(observed)]
        if len(pairs) < required:
            continue
        mean_a = sum(a for a, _ in pairs) / len(pairs)
        mean_b = sum(b for _, b in pairs) / len(pairs)
        numerator = sum((a - mean_a) * (b - mean_b) for a, b in pairs)
        denominator = math.sqrt(sum((a - mean_a) ** 2 for a, _ in pairs) * sum((b - mean_b) ** 2 for _, b in pairs))
        if denominator <= 1e-12:
            continue
        score = numerator / denominator
        if score > best[0]:
            best = (score, lag)
    if best[0] == -math.inf:
        raise ValueError("No nonconstant alignment overlap")
    return best[1], best[0]
