//! The keep-outs' and the Towers checks' error: a peer page that doesn't read, or a failure in a crate they build on.

use std::fmt;

/// What went wrong reserving the keep-outs or running a Towers check.
#[derive(Debug)]
pub enum KeepError {
    /// A peer page's value missing or of the wrong shape: the section, the place in its table and why.
    Page {
        /// The section's key.
        section: &'static str,
        /// Where in its table.
        place: String,
        /// Why.
        reason: String,
    },
    /// A value the check needs that has no extent or no sense (an empty outline, a grid step of 0).
    Input {
        /// What it is.
        what: &'static str,
        /// Why.
        reason: String,
    },
    /// Reading or decoding a page, or reading Kit or the frames (`seoul_core`).
    Core(seoul_core::SeoulError),
    /// Parsing or resolving a page (`luaupage`).
    Luau(luaupage::Error),
    /// A keep-out (`keepout`).
    KeepOut(keepout::KeepOutError),
    /// A solid (`geom`).
    Geom(geom::GeomError),
    /// The index (`spatial`).
    Spatial(spatial::SpatialError),
    /// A node id (`graph`).
    Graph(graph::GraphError),
    /// A Kit or Plan value (`kit`).
    Kit(kit::KitError),
    /// The coplanar test (`planar`).
    Planar(planar::PlanarError),
    /// A check id, element id or message (`checks`).
    Check(::checks::Error),
    /// The drum's line or an outline's offset (`seoul_towers`).
    Towers(seoul_towers::TowersError),
}

/// The keep-outs' and checks' result.
pub type Result<T> = std::result::Result<T, KeepError>;

impl fmt::Display for KeepError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Page { section, place, reason } => write!(f, "{section} page: {place}: {reason}"),
            Self::Input { what, reason } => write!(f, "{what}: {reason}"),
            Self::Core(e) => e.fmt(f),
            Self::Luau(e) => e.fmt(f),
            Self::KeepOut(e) => e.fmt(f),
            Self::Geom(e) => e.fmt(f),
            Self::Spatial(e) => e.fmt(f),
            Self::Graph(e) => e.fmt(f),
            Self::Kit(e) => e.fmt(f),
            Self::Planar(e) => e.fmt(f),
            Self::Check(e) => e.fmt(f),
            Self::Towers(e) => e.fmt(f),
        }
    }
}

impl std::error::Error for KeepError {}

/// `From` for each wrapped error.
macro_rules! wrap {
    ($($variant:ident($ty:ty)),+ $(,)?) => {
        $(
            impl From<$ty> for KeepError {
                fn from(e: $ty) -> Self {
                    Self::$variant(e)
                }
            }
        )+
    };
}

wrap!(
    Core(seoul_core::SeoulError),
    Luau(luaupage::Error),
    KeepOut(keepout::KeepOutError),
    Geom(geom::GeomError),
    Spatial(spatial::SpatialError),
    Graph(graph::GraphError),
    Kit(kit::KitError),
    Planar(planar::PlanarError),
    Check(::checks::Error),
    Towers(seoul_towers::TowersError),
);
