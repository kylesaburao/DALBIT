//! A glyph's SVG elements as shapes on the grid: `<circle>` a ring, `<rect>` a ring rect (its rotation about another
//! point moving its centre first), `<path>` and `<ellipse>` line segments, and a subpath shorter than [`DOT_LENGTH`]
//! (the spec's `h.01` dots) a dot.

use crate::geometry::{Point, ellipse_subpath, hypot};
use crate::path::{parse_number, patterns, subpaths};
use crate::svg::{Element, elements};

/// Grid units: a subpath shorter than this is a dot.
pub const DOT_LENGTH: f64 = 0.05;
/// Grid units: a segment no longer than this is dropped.
const MIN_SEGMENT: f64 = 1e-9;

/// The SVG elements a glyph may hold.
const CIRCLE: &str = "circle";
const RECT: &str = "rect";
const ELLIPSE: &str = "ellipse";
const PATH: &str = "path";
/// The one transform a rect may carry, as `rotate(a)` or `rotate(a cx cy)`.
const ROTATE_OPEN: &str = "rotate(";
const ROTATE_CLOSE: &str = ")";
/// A rotate's argument count when it turns about a point.
const ROTATE_ABOUT_POINT: usize = 3;

/// A glyph's shapes, each kind in the spec's element order.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct Shapes {
    /// Rings: `cx, cy, r`.
    pub rings: Vec<[f64; 3]>,
    /// Ring rects: `x, y, w, h, rx, rot`.
    pub rects: Vec<[f64; 6]>,
    /// Segments: `x1, y1, x2, y2`.
    pub lines: Vec<[f64; 4]>,
    /// Dots: `x, y`.
    pub dots: Vec<[f64; 2]>,
}

/// The glyph `name`'s shapes from its SVG markup. An error is the reason, which the caller prefixes with the
/// generator's name.
pub fn glyph_shapes(name: &str, svg: &str) -> Result<Shapes, String> {
    let mut shapes = Shapes::default();
    for el in elements(svg).map_err(|e| e.0)? {
        match el.tag.as_str() {
            CIRCLE => shapes
                .rings
                .push([num(&el, "cx", None)?, num(&el, "cy", None)?, num(&el, "r", None)?]),
            RECT => shapes.rects.push(rect_shape(&el)?),
            ELLIPSE => {
                let centre = (num(&el, "cx", None)?, num(&el, "cy", None)?);
                add_polyline(
                    &ellipse_subpath(centre, num(&el, "rx", None)?, num(&el, "ry", None)?),
                    &mut shapes,
                );
            }
            PATH => {
                for sub in subpaths(el.get("d").unwrap_or(""))? {
                    add_polyline(&sub, &mut shapes);
                }
            }
            other => return Err(format!("glyph {name} has an element this tool doesn't draw: <{other}>")),
        }
    }
    Ok(shapes)
}

/// Attribute `name` as a number, or `default` when it is missing (an error when there is none).
fn num(el: &Element, name: &str, default: Option<f64>) -> Result<f64, String> {
    match (el.get(name), default) {
        (Some(v), _) => parse_number(v.trim()),
        (None, Some(d)) => Ok(d),
        (None, None) => Err(format!("<{}> without {name}", el.tag)),
    }
}

/// A rect as `x, y, w, h, rx, rot`: the top-left before its rotation about its own centre.
fn rect_shape(el: &Element) -> Result<[f64; 6], String> {
    let (mut x, mut y) = (num(el, "x", None)?, num(el, "y", None)?);
    let (w, h) = (num(el, "width", None)?, num(el, "height", None)?);
    let rx = num(el, "rx", Some(0.0))?;
    let mut rot = 0.0;
    if let Some(transform) = el.get("transform") {
        let inner = transform
            .trim()
            .strip_prefix(ROTATE_OPEN)
            .and_then(|t| t.strip_suffix(ROTATE_CLOSE))
            .filter(|t| !t.contains(')'))
            .ok_or_else(|| {
                format!(
                    "a rect transform other than rotate: {}",
                    crate::path::py_repr(transform)
                )
            })?;
        let args = patterns()?
            .number
            .find_iter(inner)
            .map(|m| parse_number(m.as_str()))
            .collect::<Result<Vec<f64>, String>>()?;
        let Some(&angle) = args.first() else {
            return Err(format!("a rotate with no angle: {}", crate::path::py_repr(transform)));
        };
        rot = angle;
        if args.len() == ROTATE_ABOUT_POINT {
            let (px, py) = (args[1], args[2]);
            let (cx, cy) = (x + w / 2.0, y + h / 2.0);
            let t = geom::pymath::radians(rot);
            let ncx = px + (cx - px) * t.cos() - (cy - py) * t.sin();
            let ncy = py + (cx - px) * t.sin() + (cy - py) * t.cos();
            x = ncx - w / 2.0;
            y = ncy - h / 2.0;
        }
    }
    Ok([x, y, w, h, rx, rot])
}

/// A polyline as segments, or as a dot when shorter than DOT_LENGTH.
fn add_polyline(pts: &[Point], shapes: &mut Shapes) {
    let length: f64 = pts
        .windows(2)
        .map(|p| hypot(p[1].0 - p[0].0, p[1].1 - p[0].1))
        .fold(0.0, |s, l| s + l);
    if length < DOT_LENGTH {
        if let Some(first) = pts.first() {
            shapes.dots.push([first.0, first.1]);
        }
        return;
    }
    for p in pts.windows(2) {
        let (a, b) = (p[0], p[1]);
        if hypot(b.0 - a.0, b.1 - a.1) > MIN_SEGMENT {
            shapes.lines.push([a.0, a.1, b.0, b.1]);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn draws_each_element_kind() {
        let s = glyph_shapes(
            "t",
            "<circle cx=\"12\" cy=\"12\" r=\"9\"/><rect x=\"1\" y=\"2\" width=\"3\" height=\"4\"/>\
             <path d=\"M12 7.5v.01M6 6l12 12\"/>",
        )
        .unwrap();
        assert_eq!(s.rings, vec![[12.0, 12.0, 9.0]]);
        assert_eq!(s.rects, vec![[1.0, 2.0, 3.0, 4.0, 0.0, 0.0]]);
        assert_eq!(s.dots, vec![[12.0, 7.5]]);
        assert_eq!(s.lines, vec![[6.0, 6.0, 18.0, 18.0]]);
    }

    #[test]
    fn a_rect_turned_about_another_point_moves_its_centre() {
        let s = glyph_shapes(
            "t",
            "<rect x=\"10\" y=\"0\" width=\"4\" height=\"2\" transform=\"rotate(180 12 12)\"/>",
        )
        .unwrap();
        let r = s.rects[0];
        assert!((r[0] - 10.0).abs() < 1e-9 && (r[1] - 22.0).abs() < 1e-9 && r[5] == 180.0);
    }

    #[test]
    fn refuses_an_element_it_does_not_draw() {
        assert_eq!(
            glyph_shapes("t", "<line x1=\"0\"/>").unwrap_err(),
            "glyph t has an element this tool doesn't draw: <line>"
        );
    }
}
