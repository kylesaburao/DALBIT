//! Spans on a line: intervals `(lo, hi)` less cut intervals, as the plan generators lay runs between obstacles.

/// The spans less the cuts, each cut applied to every span in turn: a span the cut misses (meeting it at an end
/// included) is kept, else its parts before and after the cut (`cut` of `skygarden_plan.py`).
#[must_use]
pub fn cut_spans(spans: &[(f64, f64)], cuts: &[(f64, f64)]) -> Vec<(f64, f64)> {
    let mut out = spans.to_vec();
    for &(c0, c1) in cuts {
        let mut next = Vec::with_capacity(out.len() + 1);
        for &(s0, s1) in &out {
            if c1 <= s0 || c0 >= s1 {
                next.push((s0, s1));
                continue;
            }
            if c0 > s0 {
                next.push((s0, c0));
            }
            if c1 < s1 {
                next.push((c1, s1));
            }
        }
        out = next;
    }
    out
}

/// The span `a..b` less the cuts ([`cut_spans`]), keeping the spans at least `min_piece` long (`free_spans` of
/// `seoul_landscape_geom.py`; [`crate::eps::MIN_PIECE`] is the site's `min_piece`).
#[must_use]
pub fn free_spans(a: f64, b: f64, cuts: &[(f64, f64)], min_piece: f64) -> Vec<(f64, f64)> {
    cut_spans(&[(a, b)], cuts)
        .into_iter()
        .filter(|(s0, s1)| s1 - s0 >= min_piece)
        .collect()
}
