//! What went wrong in a check run.

use std::fmt;

/// A check run's error. Geometry, index and cache failures carry the failing crate's error; the rest are the caller's
/// input.
#[derive(Debug)]
pub enum ClashError {
    /// A solid's bounds or polyhedron couldn't be built, or a narrow test failed.
    Geom(geom::GeomError),
    /// The overlap predicate (`keepout::clash_prepared`) failed.
    KeepOut(keepout::KeepOutError),
    /// The coplanar test (`planar::coplanar_overlap`) failed.
    Planar(planar::PlanarError),
    /// The grid refused a cell size or a box.
    Spatial(spatial::SpatialError),
    /// The cache failed to read or write (a missing or corrupt entry is a miss, never this).
    Cache(cache::CacheError),
    /// A parameter isn't finite and at least zero: its name and value.
    InvalidParam {
        /// The parameter's name.
        name: &'static str,
        /// Its value.
        value: f64,
    },
    /// Two elements share an id (its display form).
    DuplicateElement(String),
    /// A part contact declared between a part and itself (its element's display form and its index).
    SelfContact(String, usize),
    /// A cached findings payload couldn't be encoded.
    Encode(String),
}

impl fmt::Display for ClashError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Geom(e) => write!(f, "clash: {e}"),
            Self::KeepOut(e) => write!(f, "clash: {e}"),
            Self::Planar(e) => write!(f, "clash: {e}"),
            Self::Spatial(e) => write!(f, "clash: {e}"),
            Self::Cache(e) => write!(f, "clash: {e}"),
            Self::InvalidParam { name, value } => {
                write!(f, "clash: {name} is {value}, not finite and at least zero")
            }
            Self::DuplicateElement(id) => write!(f, "clash: two elements have the id {id}"),
            Self::SelfContact(id, part) => write!(f, "clash: part {part} of {id} is declared in contact with itself"),
            Self::Encode(why) => write!(f, "clash: a cached pair's findings couldn't be encoded: {why}"),
        }
    }
}

impl std::error::Error for ClashError {}

impl From<geom::GeomError> for ClashError {
    fn from(e: geom::GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<keepout::KeepOutError> for ClashError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

impl From<planar::PlanarError> for ClashError {
    fn from(e: planar::PlanarError) -> Self {
        Self::Planar(e)
    }
}

impl From<spatial::SpatialError> for ClashError {
    fn from(e: spatial::SpatialError) -> Self {
        Self::Spatial(e)
    }
}

impl From<cache::CacheError> for ClashError {
    fn from(e: cache::CacheError) -> Self {
        Self::Cache(e)
    }
}

/// The crate's result.
pub type Result<T> = std::result::Result<T, ClashError>;

/// `value` unless it isn't finite and at least zero, then [`ClashError::InvalidParam`] naming it.
pub(crate) fn non_negative(name: &'static str, value: f64) -> Result<f64> {
    if value.is_finite() && value >= 0.0 {
        Ok(value)
    } else {
        Err(ClashError::InvalidParam { name, value })
    }
}

/// `value` unless it isn't finite and above zero (a grid cell), then [`ClashError::InvalidParam`] naming it.
pub(crate) fn positive(name: &'static str, value: f64) -> Result<f64> {
    if value.is_finite() && value > 0.0 {
        Ok(value)
    } else {
        Err(ClashError::InvalidParam { name, value })
    }
}
