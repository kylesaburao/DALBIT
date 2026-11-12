//! The fixture models (package PR5, `seoul_production_fixtures.py` with its `fixheads`, `fixlaser` and `fixgeom`
//! parts): one model per fixture row ([`model`]), the moving heads ([`heads`]), the lasers ([`laser`]) and the shared
//! geometry ([`geom`]).

pub mod geom;
pub mod heads;
pub mod laser;
pub mod model;
