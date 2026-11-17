//! The plan's build (`build` in render_plan.py): draws the floors in the Python's order, which fills the clearance
//! registries ([`Registry`]) the TARGETS block and the checks read.
//!
//! The sheet's other parts (the section, the legend, the notes and the page) are a later stage's; the floors'
//! elements and the registries are complete.

use crate::draw::restrooms::{lower_plan, main_plan};
use crate::num::Num;
use crate::registry::Registry;
use crate::svg::View;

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
