//! The lowering's tolerances and part limits, each named once.

/// Two boxes whose matrices differ by no more than this in every element are one box (the plan's section 5:
/// NEEDLE's two piers per course vertex).
pub const COINCIDENT: f64 = 1e-4;

/// Lengths closer than this are equal, and a slope that rises less is flat (studs; the study's coordinates are a few
/// thousand studs, computed in f64).
pub const EPS: f64 = 1e-6;

/// A box matrix whose normalized columns have a dot product above this is sheared, which no part can be.
pub const SHEAR: f64 = 1e-9;

/// The study's thinnest part (the plan's section 5): no lowered part is thinner, and a section slope that rises less
/// than this over a slab is laid flat at its mean (the half rise recorded as the section gap).
pub const MIN_THICKNESS: f64 = 0.135;

/// Roblox's largest part size: no lowered part is longer.
pub const MAX_PART: f64 = 2048.0;

/// The depth of a panel (a glass face or a loose quad) behind the face the study draws: the study's own thinnest
/// glass, the balustrades' and hanji screens' `fbox` depth.
pub const PANEL_DEPTH: f64 = 0.5;

/// A ring segment's face within this of its plane is one plate cut in that plane; a face twisted further is two
/// triangles (b6's bound for the plate route).
pub const PLATE_FIT: f64 = 0.05;

/// The corners of a ring segment's section (every profile the study sweeps has four points).
pub const SECTION_CORNERS: usize = 4;
