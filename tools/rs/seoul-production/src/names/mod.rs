//! Production's names, one constant table each, so no module writes a name inline: the node kinds and their layers
//! ([`kinds`]), node ids and the other sections' ids Production reads ([`ids`]), its own keep-out classes
//! ([`keepout`]) and the row names as the Python writes them ([`rows`]).

pub mod ids;
pub mod keepout;
pub mod kinds;
pub mod rows;

pub use keepout::KEEP_OUT;
pub use kinds::{KINDS, Kind, Layer};
