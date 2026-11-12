//! A strip along a line against a disc (`seoul_landscape_geom.py`): the strip is the line `p + u t` (`u` a unit vector)
//! widened over `d0 <= d <= d1` along `n = (u.y, -u.x)` (`u` turned right). [`disc_span`] gives where along the line
//! the strip meets the disc, [`disc_clear`] what of a length of it stays clear of the disc.

use geom::Vec2;

/// The `(t0, t1)` along the line `p + u t` where the strip over `d0..=d1` meets the disc (`centre`, `radius`), or
/// `None` (`disc_span` of `seoul_landscape_geom.py`).
#[must_use]
pub fn disc_span(centre: Vec2, radius: f64, p: Vec2, u: Vec2, d0: f64, d1: f64) -> Option<(f64, f64)> {
    let n = Vec2::new(u.y, -u.x);
    let (fx, fy) = (centre.x - p.x, centre.y - p.y);
    let tc = fx * u.x + fy * u.y;
    let dc = fx * n.x + fy * n.y;
    let m = dc.max(d0).min(d1);
    let h2 = radius * radius - (dc - m) * (dc - m);
    if h2 <= 0.0 {
        return None;
    }
    let h = h2.sqrt();
    Some((tc - h, tc + h))
}

/// What of the strip over `t` (`t0..t1` along the line) and `d` (`d0..d1` across it) stays clear of the disc: the
/// ranges `(d0, d1)` across it, each at least `min_piece` (`disc_clear` of `seoul_landscape_geom.py`).
#[must_use]
pub fn disc_clear(
    centre: Vec2,
    radius: f64,
    p: Vec2,
    u: Vec2,
    t: (f64, f64),
    d: (f64, f64),
    min_piece: f64,
) -> Vec<(f64, f64)> {
    let n = Vec2::new(u.y, -u.x);
    let (fx, fy) = (centre.x - p.x, centre.y - p.y);
    let tc = fx * u.x + fy * u.y;
    let dc = fx * n.x + fy * n.y;
    let near = tc.max(t.0).min(t.1) - tc;
    if near * near >= radius * radius {
        return vec![d];
    }
    let w = (radius * radius - near * near).sqrt();
    [(d.0, d.1.min(dc - w)), (d.0.max(dc + w), d.1)]
        .into_iter()
        .filter(|(a, b)| b - a >= min_piece)
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const EPS: f64 = 1e-12;

    #[test]
    fn a_strip_through_the_centre_spans_the_diameter_and_one_past_it_misses() {
        let c = Vec2::new(10.0, 0.0);
        let u = Vec2::new(1.0, 0.0);
        let (t0, t1) = disc_span(c, 5.0, Vec2::new(0.0, 0.0), u, -1.0, 1.0).unwrap();
        assert!((t0 - 5.0).abs() < EPS && (t1 - 15.0).abs() < EPS);
        // n = (0, -1): d 6..7 lies at y -6..-7, past the radius.
        assert!(disc_span(c, 5.0, Vec2::new(0.0, 0.0), u, 6.0, 7.0).is_none());
        // the strip's near edge at y -3: half chord 4.
        let (t0, t1) = disc_span(c, 5.0, Vec2::new(0.0, 0.0), u, 3.0, 7.0).unwrap();
        assert!((t0 - 6.0).abs() < EPS && (t1 - 14.0).abs() < EPS);
    }

    #[test]
    fn a_length_over_the_disc_keeps_what_lies_past_it_across() {
        let c = Vec2::new(10.0, 0.0);
        let u = Vec2::new(1.0, 0.0);
        let p = Vec2::new(0.0, 0.0);
        // far along the line: the whole width stays
        assert_eq!(
            disc_clear(c, 5.0, p, u, (20.0, 30.0), (-1.0, 1.0), 1.0),
            vec![(-1.0, 1.0)]
        );
        // over the centre: dc 0, w 5; d -8..8 keeps -8..-5 and 5..8
        let keep = disc_clear(c, 5.0, p, u, (9.0, 11.0), (-8.0, 8.0), 1.0);
        assert_eq!(keep, vec![(-8.0, -5.0), (5.0, 8.0)]);
        // a sliver under min_piece goes
        assert!(disc_clear(c, 5.0, p, u, (9.0, 11.0), (-5.5, 5.5), 1.0).is_empty());
    }
}
