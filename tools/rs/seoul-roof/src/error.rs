//! The crate's one error type, [`RoofError`]; a node's build maps it to `graph::BuildError::Failed` with its text.

use std::fmt;

use graph::NodeId;

use crate::edges::error::EdgesError;
use crate::joint::JointError;
use crate::names::kinds::Layer;
use crate::primaries::error::PrimaryError;
use crate::spines::error::SpineError;

/// What went wrong.
#[derive(Debug)]
pub enum RoofError {
    /// A node kind whose build isn't ported yet: its kind.
    Unported(&'static str),
    /// A name or id that isn't well formed, or that the tables don't hold.
    Name(String),
    /// A node reading a node of a later layer.
    Layer {
        /// The reader's layer.
        reader: Layer,
        /// The input.
        input: NodeId,
        /// The input's layer.
        layer: Layer,
    },
    /// seoul-core failed.
    Core(seoul_core::SeoulError),
    /// A keep-out failed.
    KeepOut(keepout::KeepOutError),
    /// The graph refused a node.
    Graph(graph::GraphError),
    /// The code hash didn't parse.
    Cache(cache::CacheError),
    /// A joint (the lattice's corners, mitres, pads and wedges) failed where the Python would raise.
    Joint(JointError),
    /// A primary (the trusses, band, a tower, its keep-outs, its seat or the shell) failed where the Python would
    /// raise.
    Primary(PrimaryError),
    /// The spines' curve, layout or crown failed.
    Spine(Box<SpineError>),
    /// The edges' plan or rows failed where the Python would raise, or a blocking check of theirs failed.
    Edges(EdgesError),
    /// The Shell's evaluator failed.
    Shell(seoul_roofshell::ShellError),
    /// A fact the Roof exports can't be made: why.
    Fact(&'static str),
    /// A solid or frame failed.
    Geom(geom::GeomError),
    /// A plan polygon operation failed.
    Poly(poly::PolyError),
    /// A rib's frames failed where the Python would raise: what.
    Rib(&'static str),
    /// A lattice crossing's rib has no run.
    NoRun {
        /// The lobe.
        lobe: usize,
        /// The rib's family.
        family: u32,
        /// The rib's place in its family's lines.
        index: usize,
    },
}

impl fmt::Display for RoofError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Unported(kind) => write!(f, "roof.{kind}: unported (its package hasn't filled its build)"),
            Self::Name(reason) => f.write_str(reason),
            Self::Layer { reader, input, layer } => {
                write!(f, "a {reader:?} node can't read {input}, a {layer:?} node")
            }
            Self::Core(e) => write!(f, "seoul-core: {e}"),
            Self::KeepOut(e) => write!(f, "keep-out: {e}"),
            Self::Graph(e) => write!(f, "graph: {e}"),
            Self::Cache(e) => write!(f, "cache: {e}"),
            Self::Joint(e) => e.fmt(f),
            Self::Primary(e) => write!(f, "primary: {e}"),
            Self::Spine(e) => e.fmt(f),
            Self::Edges(e) => e.fmt(f),
            Self::Shell(e) => write!(f, "shell: {e}"),
            Self::Fact(reason) => write!(f, "seoul_roof: {reason}"),
            Self::Geom(e) => write!(f, "geom: {e}"),
            Self::Poly(e) => write!(f, "poly: {e}"),
            Self::Rib(what) => write!(f, "rib frames: {what}"),
            Self::NoRun { lobe, family, index } => {
                write!(f, "lobe {lobe}: no run for family {family} rib {index}")
            }
        }
    }
}

impl std::error::Error for RoofError {}

impl From<seoul_core::SeoulError> for RoofError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<keepout::KeepOutError> for RoofError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

impl From<graph::GraphError> for RoofError {
    fn from(e: graph::GraphError) -> Self {
        Self::Graph(e)
    }
}

impl From<cache::CacheError> for RoofError {
    fn from(e: cache::CacheError) -> Self {
        Self::Cache(e)
    }
}

impl From<JointError> for RoofError {
    fn from(e: JointError) -> Self {
        Self::Joint(e)
    }
}

impl From<PrimaryError> for RoofError {
    fn from(e: PrimaryError) -> Self {
        Self::Primary(e)
    }
}

impl From<SpineError> for RoofError {
    fn from(e: SpineError) -> Self {
        Self::Spine(Box::new(e))
    }
}

impl From<EdgesError> for RoofError {
    fn from(e: EdgesError) -> Self {
        Self::Edges(e)
    }
}

impl From<seoul_roofshell::ShellError> for RoofError {
    fn from(e: seoul_roofshell::ShellError) -> Self {
        Self::Shell(e)
    }
}

impl From<geom::GeomError> for RoofError {
    fn from(e: geom::GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<poly::PolyError> for RoofError {
    fn from(e: poly::PolyError) -> Self {
        Self::Poly(e)
    }
}

impl From<RoofError> for graph::BuildError {
    fn from(e: RoofError) -> Self {
        Self::Failed(e.to_string())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_joint_error_is_a_roof_error_with_its_text() {
        let e = RoofError::from(JointError::Empty("closers"));
        assert!(matches!(e, RoofError::Joint(JointError::Empty("closers"))));
        assert_eq!(e.to_string(), JointError::Empty("closers").to_string());
    }
}
