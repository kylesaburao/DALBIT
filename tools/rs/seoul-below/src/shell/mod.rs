//! The port of the frozen kit's room shell (`studio/context/seoul_below_kit.py`, read only), as far as a lift lobby
//! needs it: [`frame`] (the frame and the id-minting writer), [`wall`] (walls, doors, leaves), [`ceiling`] (glow
//! lines, services, the interior zone), [`record`] (the Room record) and [`room`] (`room_shell`). Each function keeps its Python name and its float
//! arithmetic in the Python's order, so the rows land on the lattice as the committed ones do.

pub mod ceiling;
pub mod frame;
pub mod record;
pub mod room;
pub mod wall;
