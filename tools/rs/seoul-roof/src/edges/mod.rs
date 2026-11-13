//! The edges (layer 2, package P10; `studio/context/seoul_roof_edges.py` and `seoul_roof_edges_return.py`): the end
//! frames, the mouths and the arrival with its return, the tower edges and the spines' uplights. The mouths, arrival
//! and tower edges reserve every part they lay as `structure` (the ribs, nodes, skin and deck clear them); each mouth
//! (the arrival's too) also reserves its trim as `mouth-trim` and the space under its line lights as `line-front`, and
//! exports its ends and trim for Stadium's forks ([`ends`], [`trim`]).
//!
//! The plan ports the Python's arithmetic in its order, so it equals the Python's given the same Shell, spine curves
//! and wall shoes (the oracle test, `tests/edges_oracle.rs`), with the design's rules where they differ: rule A8 (the
//! springing length's direction in closed form, [`frames`]), decision 1 (no fin trims a tower edge or drops a spine
//! light) and decision 6 (one tower-edge node, its spine gap from the spine curve). The blocking checks of decision 14
//! are asserted where the parts are laid ([`checks`]).
//!
//! - [`frames`]: a beam's end at a spring and the end frames; [`mouth`]: a mouth's beam; [`ends`]: its ends as the
//!   forks read them; [`trim`]: its trim and the keep-outs it adds; [`line`]: its light line;
//!   [`uplights`]: its housings; [`arrival`]: the arrival run and its return; [`lineband`]: the return's light band;
//!   [`chords`], [`clip`] and [`tower`]: a tower edge; [`lights`]: a spine's uplights; [`checks`]: the blocking checks;
//!   [`emit`] and [`pieces`]: the rows; [`consts`]: the edges' values; [`vecs`]: vector helpers; [`error`]; the
//!   nodes.

pub mod arrival;
pub mod checks;
pub mod chords;
pub mod clip;
pub mod consts;
pub mod emit;
pub mod ends;
pub mod error;
pub mod frames;
pub mod lights;
pub mod line;
pub mod lineband;
pub mod mouth;
pub mod pieces;
pub mod tower;
pub mod trim;
pub mod uplights;
pub mod vecs;

mod nodes;

pub use nodes::{
    arrival_node, build_arrival, build_end_frames, build_mouth, build_spine_lights, build_tower_edge, end_frames_id,
    end_frames_node, mouth_node, spine_lights_node, tower_edge_node, wall_shoes,
};
