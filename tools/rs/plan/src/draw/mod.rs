//! The sheet's drawing functions (render_plan.py's `main_plan`, `lower_plan` and what they call), each building its
//! element strings and registering what it draws in a [`crate::registry::Registry`], statement for statement in the
//! Python's order.
//!
//! - [`furniture`]: the grill table, the rafts, the columns, the core's registration.
//! - [`shell`]: the core, the façade fins and the stair.
//! - [`dining`]: the dining zones, ledges and platform.
//! - [`extras`]: the main floor's 5c3 extras.
//! - Main floor: [`main_floor`] (`main_plan`'s drawing up to the dining), [`main_portal`] (the portal, east wing and
//!   façades) and [`main_labels`] (labels, grid, dimension strings and section mark).
//! - Lower floor: [`lower_floor`] (`lower_plan`: shell, night club and the order of the parts), [`eclipse`] (ECLIPSE's
//!   fitout and footprint helpers), [`umbra`] (the speakeasy), [`hwa_rooms`] (private rooms, platform, plates, communal
//!   counter, glass bar) and [`hwa_lounge`] (bar lounge, nook, column wraps, west nook, HWA extras).
//! - The page's parts: [`section`] (plan 03, the section A-A) and [`legend`] (the legend, the notes and the north
//!   arrow with its scale bar); [`crate::build::page`] assembles the sheet.
//! - [`restrooms`]: the restroom pair and lift lobby pieces, and the wrapped `main_plan` and `lower_plan` (the
//!   Python's 5c3 wrappers) that call the two floors' own drawing, then these.

pub mod dining;
pub mod eclipse;
pub mod extras;
pub mod furniture;
pub mod hwa_lounge;
pub mod hwa_rooms;
pub mod legend;
pub mod lower_floor;
pub mod main_floor;
pub mod main_labels;
pub mod main_portal;
pub mod restrooms;
pub mod section;
pub mod shell;
pub mod umbra;
