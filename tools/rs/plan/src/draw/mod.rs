//! The sheet's drawing functions (render_plan.py's `main_plan`, `lower_plan` and what they call), each building its
//! element strings and registering what it draws in a [`crate::registry::Registry`], statement for statement in the
//! Python's order.
//!
//! - [`furniture`]: the grill table, the rafts, the columns, the core's registration.
//! - [`shell`]: the core, the façade fins and the stair.
//! - [`dining`]: the dining zones, ledges and platform.
//! - [`extras`]: the main floor's 5c3 extras.
//! - [`main_floor`]: `main_plan` as the Python's wrapper leaves it.
//! - [`restrooms`]: the restroom pair and lift lobby pieces, and the wrapped `main_plan` and `lower_plan`.

pub mod dining;
pub mod eclipse;
pub mod extras;
pub mod furniture;
pub mod hwa_lounge;
pub mod hwa_rooms;
pub mod lower_floor;
pub mod main_floor;
pub mod main_labels;
pub mod main_portal;
pub mod restrooms;
pub mod shell;
pub mod umbra;
