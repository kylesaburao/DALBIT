//! Stage B's entrance courts (b6's design, `docs/detail-notes/64/rust-facades.md` section 8 item 8: "Each entrance gets
//! a paved forecourt the canopy's width (30) with benches and planters"). No Python file holds them; the walk round each
//! tower is `D["walk"]` (`consts::base::D_WALK`), which item 8 keeps.

/// A court's width across its door's axis: the canopy's (item 8).
pub const COURT_W: f64 = 30.0;
/// A court's depth past the walk's outer edge (b5's ruling, 2026-11-12: square to [`COURT_W`]).
pub const COURT_D: f64 = 30.0;
/// The first planter's seed; each court's planters run on from its tower's [`COURT_SEED_STRIDE`] block.
pub const COURT_SEED: u64 = 20_261_112;
/// The seeds each tower's court may take: its planters' seeds are `COURT_SEED + tower index * this + n`.
pub const COURT_SEED_STRIDE: u64 = 16;
