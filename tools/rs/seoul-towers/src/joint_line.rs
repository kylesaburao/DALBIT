//! The drum's joint line (`studio/context/seoul_stadium_wall_dims.py` `pier_r`, `joint_line_apothem`, `joint_line`;
//! brief 60): the `PIER_COUNT`-gon with a facet centred on each pier bearing that a tower's collar is placed against.
//! Plan studs. Its home is `seoul_core::consts::wall`, which the Stadium's wall reads too.

pub use seoul_core::consts::wall::{JointLine, joint_line, joint_line_apothem, pier_r};
