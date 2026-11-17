//! The sheet's SVG helpers (render_plan.py's `attrs`, `View` and `stext`): element strings built from stud
//! coordinates, printed as Python prints them (`.2f` coordinates, `str` attribute values, `html.escape` text).
//!
//! - [`attrs!`](crate::attrs) is the kwargs of a Python call (`fill=OAK, stroke_width=lw`): the names in call order,
//!   each value through [`Attr`] (Python's `str`), so an int prints `1` and a float `1.2`.
//! - [`View`] maps stud coordinates onto sheet pixels; its elements take coordinates as [`Num`] (anything that
//!   converts into one) so the arithmetic keeps Python's int and float types.
//! - [`text!`](crate::text) is `View.text` and `stext` with their keyword defaults ([`TextOpts`], [`SheetTextOpts`]).

use crate::consts::{FONT, INK, PAPER, PLATE};
use crate::num::Num;
use crate::py;
use crate::pyfmt::{escape, fixed};

/// A value as Python's `str` prints it inside an attribute.
pub trait Attr {
    /// `str(self)`.
    fn attr(&self) -> String;
}

impl Attr for &str {
    fn attr(&self) -> String {
        (*self).to_owned()
    }
}

impl Attr for String {
    fn attr(&self) -> String {
        self.clone()
    }
}

impl Attr for Num {
    fn attr(&self) -> String {
        crate::pyfmt::repr(*self)
    }
}

impl Attr for f64 {
    fn attr(&self) -> String {
        Num::Float(*self).attr()
    }
}

impl Attr for i64 {
    fn attr(&self) -> String {
        Num::Int(*self).attr()
    }
}

impl Attr for i32 {
    fn attr(&self) -> String {
        Num::Int(i64::from(*self)).attr()
    }
}

/// The keyword arguments of an element call: name and text, in call order.
pub type Attrs = Vec<(&'static str, String)>;

/// Keyword arguments as [`Attrs`]: `attrs![fill = OAK, stroke_width = lw]`.
#[macro_export]
macro_rules! attrs {
    ($($k:ident = $v:expr),* $(,)?) => {
        vec![$((stringify!($k), $crate::svg::Attr::attr(&$v))),*]
    };
}

/// render_plan.py:653 `attrs`: ` name="value"` pairs joined by spaces; a name drops its trailing underscores and
/// writes `-` for `_`.
#[must_use]
pub fn attrs(a: &Attrs) -> String {
    a.iter()
        .map(|(k, v)| format!("{}=\"{v}\"", k.trim_end_matches('_').replace('_', "-")))
        .collect::<Vec<_>>()
        .join(" ")
}

/// The keyword arguments of `View.text`, with the Python's defaults.
#[derive(Clone, Copy, Debug)]
pub struct TextOpts {
    /// `size`.
    pub size: Num,
    /// `anchor`.
    pub anchor: &'static str,
    /// `weight`.
    pub weight: Num,
    /// `fill`.
    pub fill: &'static str,
    /// `spacing` (letter spacing).
    pub spacing: Num,
    /// `rotate` (degrees; 0 writes no transform).
    pub rotate: Num,
    /// `halo`: a paper-coloured stroke under the glyphs.
    pub halo: bool,
}

impl Default for TextOpts {
    fn default() -> Self {
        TextOpts {
            size: Num::Int(12),
            anchor: "middle",
            weight: Num::Int(500),
            fill: INK,
            spacing: Num::Float(1.2),
            rotate: Num::Int(0),
            halo: true,
        }
    }
}

/// The keyword arguments of `stext`, with the Python's defaults.
#[derive(Clone, Copy, Debug)]
pub struct SheetTextOpts {
    /// `size`.
    pub size: Num,
    /// `anchor`.
    pub anchor: &'static str,
    /// `weight`.
    pub weight: Num,
    /// `fill`.
    pub fill: &'static str,
    /// `spacing` (letter spacing).
    pub spacing: Num,
}

impl Default for SheetTextOpts {
    fn default() -> Self {
        SheetTextOpts {
            size: Num::Int(12),
            anchor: "start",
            weight: Num::Int(500),
            fill: INK,
            spacing: Num::Float(1.0),
        }
    }
}

/// `View.text(x, y, t, size=..., ...)` with its keywords: `text!(v, x, y, "T", size = 7, weight = 700)`.
#[macro_export]
macro_rules! text {
    ($v:expr, $x:expr, $y:expr, $t:expr $(, $k:ident = $val:expr)* $(,)?) => {{
        #[allow(unused_mut)]
        let mut o = $crate::svg::TextOpts::default();
        $(o.$k = $val.into();)*
        $v.text($x, $y, $t, o)
    }};
}

/// `stext(x, y, t, size=..., ...)` with its keywords.
#[macro_export]
macro_rules! stext {
    ($x:expr, $y:expr, $t:expr $(, $k:ident = $val:expr)* $(,)?) => {{
        #[allow(unused_mut)]
        let mut o = $crate::svg::SheetTextOpts::default();
        $(o.$k = $val.into();)*
        $crate::svg::stext($x, $y, $t, o)
    }};
}

/// render_plan.py:697 `stext`: a text at sheet pixels (no view, no halo), the coordinates printed as given.
#[must_use]
pub fn stext(x: impl Into<Num>, y: impl Into<Num>, t: &str, o: SheetTextOpts) -> String {
    format!(
        "<text x=\"{}\" y=\"{}\" font-family=\"{FONT}\" font-size=\"{}\" font-weight=\"{}\" fill=\"{}\" \
         text-anchor=\"{}\" letter-spacing=\"{}\">{}</text>",
        x.into().attr(),
        y.into().attr(),
        o.size.attr(),
        o.weight.attr(),
        o.fill,
        o.anchor,
        o.spacing.attr(),
        escape(t)
    )
}

/// render_plan.py:660 `View`: maps stud coordinates (x east, y up) onto sheet pixels.
#[derive(Clone, Copy, Debug)]
pub struct View {
    /// Pixel x of stud 0.
    pub ox: Num,
    /// Pixel y of the top edge.
    pub oy: Num,
    /// Pixels per stud.
    pub sc: Num,
    /// The stud y at the top edge.
    pub top: Num,
}

impl View {
    /// A view with the top edge at the plate's edge (`top=PLATE`).
    #[must_use]
    pub fn new(ox: impl Into<Num>, oy: impl Into<Num>, sc: impl Into<Num>) -> View {
        View::with_top(ox, oy, sc, PLATE)
    }

    /// A view with its top edge at stud y `top`.
    #[must_use]
    pub fn with_top(ox: impl Into<Num>, oy: impl Into<Num>, sc: impl Into<Num>, top: impl Into<Num>) -> View {
        View {
            ox: ox.into(),
            oy: oy.into(),
            sc: sc.into(),
            top: top.into(),
        }
    }

    /// `X(x)`: the pixel x of stud x.
    #[must_use]
    pub fn x(&self, x: impl Into<Num>) -> Num {
        self.ox + x.into() * self.sc
    }

    /// `Y(y)`: the pixel y of stud y.
    #[must_use]
    pub fn y(&self, y: impl Into<Num>) -> Num {
        self.oy + (self.top - y.into()) * self.sc
    }

    /// `rect(x0, y0, x1, y1, **a)`.
    #[must_use]
    pub fn rect(
        &self,
        x0: impl Into<Num>,
        y0: impl Into<Num>,
        x1: impl Into<Num>,
        y1: impl Into<Num>,
        a: Attrs,
    ) -> String {
        let (x0, y0, x1, y1) = (x0.into(), y0.into(), x1.into(), y1.into());
        format!(
            "<rect x=\"{}\" y=\"{}\" width=\"{}\" height=\"{}\" {}/>",
            fixed(self.x(py::min(x0, x1)), 2),
            fixed(self.y(py::max(y0, y1)), 2),
            fixed((x1 - x0).abs() * self.sc, 2),
            fixed((y1 - y0).abs() * self.sc, 2),
            attrs(&a)
        )
    }

    /// `rect(*r, **a)`.
    #[must_use]
    pub fn rect4(&self, r: &[Num], a: Attrs) -> String {
        self.rect(r[0], r[1], r[2], r[3], a)
    }

    /// `circle(x, y, r, **a)`.
    #[must_use]
    pub fn circle(&self, x: impl Into<Num>, y: impl Into<Num>, r: impl Into<Num>, a: Attrs) -> String {
        format!(
            "<circle cx=\"{}\" cy=\"{}\" r=\"{}\" {}/>",
            fixed(self.x(x), 2),
            fixed(self.y(y), 2),
            fixed(r.into() * self.sc, 2),
            attrs(&a)
        )
    }

    /// `line(x0, y0, x1, y1, **a)`.
    #[must_use]
    pub fn line(
        &self,
        x0: impl Into<Num>,
        y0: impl Into<Num>,
        x1: impl Into<Num>,
        y1: impl Into<Num>,
        a: Attrs,
    ) -> String {
        format!(
            "<line x1=\"{}\" y1=\"{}\" x2=\"{}\" y2=\"{}\" {}/>",
            fixed(self.x(x0), 2),
            fixed(self.y(y0), 2),
            fixed(self.x(x1), 2),
            fixed(self.y(y1), 2),
            attrs(&a)
        )
    }

    /// `line(*seg, **a)`.
    #[must_use]
    pub fn line4(&self, s: &[Num], a: Attrs) -> String {
        self.line(s[0], s[1], s[2], s[3], a)
    }

    /// A `<path>` from one stud point to another at `.1f` (`M x,y L x,y`), followed by the given attribute text.
    #[must_use]
    pub fn path(&self, from: [Num; 2], to: [Num; 2], rest: &str) -> String {
        format!(
            "<path d=\"M{},{} L{},{}\" {rest}/>",
            fixed(self.x(from[0]), 1),
            fixed(self.y(from[1]), 1),
            fixed(self.x(to[0]), 1),
            fixed(self.y(to[1]), 1)
        )
    }

    /// `poly(pts, **a)`.
    #[must_use]
    pub fn poly(&self, pts: &[[Num; 2]], a: Attrs) -> String {
        format!("<polygon points=\"{}\" {}/>", self.points(pts, " "), attrs(&a))
    }

    /// The points as `x,y` pairs at `.2f`, joined by `sep`.
    #[must_use]
    pub fn points(&self, pts: &[[Num; 2]], sep: &str) -> String {
        pts.iter()
            .map(|&[x, y]| format!("{},{}", fixed(self.x(x), 2), fixed(self.y(y), 2)))
            .collect::<Vec<_>>()
            .join(sep)
    }

    /// `text(x, y, t, ...)` (use [`text!`](crate::text) for the keywords).
    #[must_use]
    pub fn text(&self, x: impl Into<Num>, y: impl Into<Num>, t: &str, o: TextOpts) -> String {
        let (px, py_) = (self.x(x), self.y(y));
        let transform = if o.rotate == 0 {
            String::new()
        } else {
            format!(
                " transform=\"rotate({} {} {})\"",
                o.rotate.attr(),
                fixed(px, 2),
                fixed(py_, 2)
            )
        };
        let halo = if o.halo {
            format!(" stroke=\"{PAPER}\" stroke-width=\"3.5\" paint-order=\"stroke\" stroke-linejoin=\"round\"")
        } else {
            String::new()
        };
        format!(
            "<text x=\"{}\" y=\"{}\" font-family=\"{FONT}\" font-size=\"{}\" font-weight=\"{}\" fill=\"{}\" \
             text-anchor=\"{}\" dominant-baseline=\"middle\" letter-spacing=\"{}\"{halo}{transform}>{}</text>",
            fixed(px, 2),
            fixed(py_, 2),
            o.size.attr(),
            o.weight.attr(),
            o.fill,
            o.anchor,
            o.spacing.attr(),
            escape(t)
        )
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::num::{Float, Int};

    #[test]
    fn attrs_keep_call_order_and_python_spelling() {
        let a = attrs![fill = "red", stroke_width = Float(1.5), class_ = 2];
        assert_eq!(attrs(&a), "fill=\"red\" stroke-width=\"1.5\" class=\"2\"");
    }

    #[test]
    fn a_view_maps_studs_to_pixels() {
        let v = View::new(150, 290, 4.5);
        assert_eq!(v.x(Int(10)), Float(195.0));
        assert_eq!(v.y(Int(0)), Float(290.0 + 4.5 * 240.0));
        let s = v.rect(0, 0, 2, 3, attrs![fill = "x"]);
        assert_eq!(
            s,
            "<rect x=\"150.00\" y=\"1356.50\" width=\"9.00\" height=\"13.50\" fill=\"x\"/>"
        );
    }

    #[test]
    fn text_prints_the_python_defaults() {
        let v = View::new(0, 0, 1);
        let t = text!(v, 1, 2, "a<b");
        assert!(t.contains("font-size=\"12\" font-weight=\"500\""));
        assert!(t.contains("letter-spacing=\"1.2\" stroke=\"#f3efe7\""));
        assert!(t.ends_with(">a&lt;b</text>"));
        let r = text!(v, 1, 2, "r", rotate = -90, halo = false);
        assert!(r.contains(" transform=\"rotate(-90 1.00 238.00)\""));
    }
}
