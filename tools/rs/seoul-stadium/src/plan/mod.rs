//! The Stadium's plan (layer 1, package ST2): the spans and the arch ([`spans`], [`arch`]), the floors' openings
//! ([`openings`]), the pier table ([`grid`]), the joints' geometry ([`joints_geom`]), the end screens ([`screens`]),
//! what the drum's builders share ([`drum_plan`]) and the omitted archive objects ([`omitted`]). The keep-outs the
//! plan reserves beside these are `crate::keepouts`'.

pub mod arch;
pub mod drum_plan;
pub mod grid;
pub mod joints_geom;
pub mod omitted;
pub mod openings;
pub mod screens;
pub mod spans;
