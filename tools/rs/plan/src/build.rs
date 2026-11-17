//! The plan's build (`build` in render_plan.py): draws the floors in the Python's order, which fills the clearance
//! registries ([`Registry`]) the TARGETS block and the checks read.
//!
//! [`page`] assembles the whole sheet (render_plan.py:3739 `build`): the frame and title block, the main floor with its
//! north arrow and scale, the lower floor, the section, the legend and the notes, inside the `<svg>` wrapper and
//! [`DEFS`].

use crate::consts::{BRASS, DEFS, INK, PAPER};
use crate::draw::legend::{legend, north_scale, notes};
use crate::draw::restrooms::{lower_plan, main_plan};
use crate::draw::section::section;
use crate::num::Num;
use crate::registry::Registry;
use crate::stext;
use crate::svg::View;

/// The sheet's width in pixels.
pub const SHEET_W: i64 = 2520;
/// The sheet's height in pixels.
pub const SHEET_H: i64 = 1860;
/// The title block's secondary text colour.
const TITLE_GREY: &str = "#5a544d";

/// The main floor's view: `View(ox=150, oy=290, sc=4.5)`.
#[must_use]
pub fn main_view() -> View {
    View::new(150, 290, 4.5)
}

/// The lower floor's view: `View(ox=1450, oy=250, sc=2.75)`.
#[must_use]
pub fn lower_view() -> View {
    View::new(1450, 250, 2.75)
}

/// What the two floor plans produce.
#[derive(Clone, Debug)]
pub struct Floors {
    /// The registries `main_plan` then `lower_plan` filled.
    pub registry: Registry,
    /// `main_plan`'s elements.
    pub main: Vec<String>,
    /// `lower_plan`'s elements.
    pub lower: Vec<String>,
    /// The section line's y, which `main_plan` returns for the others.
    pub sec_y: Num,
}

/// Runs `main_plan(v1)` then `lower_plan(v2, sec_y)`, as `build` does.
#[must_use]
pub fn floors() -> Floors {
    let mut registry = Registry::new();
    let (main, sec_y) = main_plan(&mut registry, &main_view());
    let lower = lower_plan(&mut registry, &lower_view(), sec_y);
    Floors {
        registry,
        main,
        lower,
        sec_y,
    }
}

/// The section's view: `View(ox=1450, oy=1000, sc=3.4, top=92)`.
#[must_use]
pub fn section_view() -> View {
    View::with_top(1450, 1000, 3.4, 92)
}

/// The frame, the title block and the rules (the sheet's first and last lines before the floors).
fn header(body: &mut Vec<String>) {
    let (w, h) = (SHEET_W, SHEET_H);
    body.push(format!("<rect width=\"{w}\" height=\"{h}\" fill=\"{PAPER}\"/>"));
    body.push(format!(
        "<rect x=\"30\" y=\"30\" width=\"{}\" height=\"{}\" fill=\"none\" stroke=\"{INK}\" stroke-width=\"2\"/>",
        w - 60,
        h - 60
    ));
    body.push(format!(
        "<line x1=\"30\" y1=\"130\" x2=\"{}\" y2=\"130\" stroke=\"{INK}\" stroke-width=\"1.2\"/>",
        w - 30
    ));
    body.push(stext!(70, 92, "DALBIT", size = 38, weight = 700, spacing = 6));
    body.push(stext!(
        500,
        92,
        "SKY JUNCTION · ~600 m · SEOUL MEGATALL, 2100",
        size = 20,
        weight = 500,
        spacing = 3,
        fill = TITLE_GREY
    ));
    body.push(stext!(
        w - 70,
        78,
        "STRUCTURAL & SPATIAL PLAN · DESIGN DRAFT C3",
        size = 15,
        anchor = "end",
        weight = 700,
        spacing = 2
    ));
    body.push(stext!(
        w - 70,
        102,
        "Quiet future · built-in materials only · studs",
        size = 13,
        anchor = "end",
        fill = TITLE_GREY,
        spacing = 1
    ));
}

/// render_plan.py:3739 `build`: the whole sheet's SVG text from the floors' elements.
#[must_use]
pub fn page(floors: &Floors) -> String {
    let (w, v1) = (SHEET_W, main_view());
    let mut body = Vec::new();
    header(&mut body);

    body.extend(floors.main.iter().cloned());
    body.push(stext!(150, 1430, "01", size = 26, weight = 700, fill = BRASS));
    body.push(stext!(
        195,
        1430,
        "MAIN FLOOR PLAN  ·  HWA  ·  +20",
        size = 18,
        weight = 700,
        spacing = 3
    ));
    body.extend(north_scale(1020, 1424, v1.sc));

    body.extend(floors.lower.iter().cloned());
    body.push(stext!(1450, 940, "02", size = 22, weight = 700, fill = BRASS));
    body.push(stext!(
        1490,
        940,
        "LOWER FLOOR PLAN  ·  HWA · UMBRA · ECLIPSE  ·  ±0",
        size = 16,
        weight = 700,
        spacing = 3
    ));

    body.extend(section(&section_view(), floors.sec_y));
    body.push(stext!(1450, 1430, "03", size = 22, weight = 700, fill = BRASS));
    body.push(stext!(
        1490,
        1430,
        "SECTION A–A  ·  looking north",
        size = 16,
        weight = 700,
        spacing = 3
    ));

    body.push(format!(
        "<line x1=\"30\" y1=\"1480\" x2=\"{}\" y2=\"1480\" stroke=\"{INK}\" stroke-width=\"1.2\"/>",
        w - 30
    ));
    body.extend(legend(70, 1525));
    body.extend(notes(800, 1525));

    format!(
        "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"{w}\" height=\"{SHEET_H}\" viewBox=\"0 0 {w} {SHEET_H}\">{}{}</svg>",
        *DEFS,
        body.join("\n")
    )
}
