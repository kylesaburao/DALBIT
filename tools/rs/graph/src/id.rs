//! Ids: [`NodeId`] (`<tool>.<section>.<kind>.<key>`, the key itself possibly dotted), [`SourceId`] (a source item:
//! an archive object, a Kit field, a constant) and [`InputId`], either of them as a node's input.

use std::fmt;

use crate::error::GraphError;

/// The characters an id's segments may hold; segments are joined by [`SEGMENT_SEPARATOR`].
pub const ID_CHARS: &str = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-";
/// Joins an id's segments.
pub const SEGMENT_SEPARATOR: char = '.';
/// The fewest segments a node id has: tool, section, kind and at least one key segment.
pub const NODE_MIN_SEGMENTS: usize = 4;
/// The fewest segments a source id has: a namespace and a name.
pub const SOURCE_MIN_SEGMENTS: usize = 2;
/// The fewest segments a selection prefix has.
pub const PREFIX_MIN_SEGMENTS: usize = 1;
/// The position of each named segment in a node id.
const TOOL_SEGMENT: usize = 0;
const SECTION_SEGMENT: usize = 1;
const KIND_SEGMENT: usize = 2;
/// Segments before a node id's key.
const KEY_START: usize = 3;

/// Checks `text` is at least `min` non-empty segments of [`ID_CHARS`].
pub(crate) fn check_segments(text: &str, min: usize, what: &'static str) -> Result<(), GraphError> {
    let bad = |reason: &'static str| GraphError::BadId {
        what,
        text: text.to_owned(),
        reason,
    };
    let mut count = 0;
    for segment in text.split(SEGMENT_SEPARATOR) {
        if segment.is_empty() {
            return Err(bad("an empty segment"));
        }
        if !segment.chars().all(|c| ID_CHARS.contains(c)) {
            return Err(bad("a character outside ID_CHARS"));
        }
        count += 1;
    }
    if count < min {
        return Err(bad("too few segments"));
    }
    Ok(())
}

/// A node's id, `<tool>.<section>.<kind>.<key>`: at least [`NODE_MIN_SEGMENTS`] segments of [`ID_CHARS`], the key
/// being every segment after the kind. Ids order as strings; results and manifests are in that order.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct NodeId(String);

impl NodeId {
    /// Validates `text` as a node id.
    pub fn new(text: impl Into<String>) -> Result<Self, GraphError> {
        let text = text.into();
        check_segments(&text, NODE_MIN_SEGMENTS, "node id")?;
        Ok(Self(text))
    }

    /// The id's text.
    pub fn as_str(&self) -> &str {
        &self.0
    }

    fn segment(&self, index: usize) -> &str {
        self.0.split(SEGMENT_SEPARATOR).nth(index).unwrap_or_default()
    }

    /// The tool segment.
    pub fn tool(&self) -> &str {
        self.segment(TOOL_SEGMENT)
    }

    /// The section segment.
    pub fn section(&self) -> &str {
        self.segment(SECTION_SEGMENT)
    }

    /// The kind segment.
    pub fn kind(&self) -> &str {
        self.segment(KIND_SEGMENT)
    }

    /// The key: every segment after the kind, dots included.
    pub fn key(&self) -> &str {
        self.0
            .splitn(KEY_START + 1, SEGMENT_SEPARATOR)
            .nth(KEY_START)
            .unwrap_or_default()
    }

    /// True when the id's leading segments are `prefix`'s segments (so `a.roof` matches `a.roof.x.y` but not
    /// `a.roofing.x.y`).
    pub fn has_prefix(&self, prefix: &str) -> bool {
        self.0
            .strip_prefix(prefix)
            .is_some_and(|rest| rest.is_empty() || rest.starts_with(SEGMENT_SEPARATOR))
    }
}

/// A source item's id: at least [`SOURCE_MIN_SEGMENTS`] segments of [`ID_CHARS`] (for example `kit.Lights.Ceiling`
/// or `archive.object.17`). Its fingerprint comes from the caller, the hash of the item's own text.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct SourceId(String);

impl SourceId {
    /// Validates `text` as a source id.
    pub fn new(text: impl Into<String>) -> Result<Self, GraphError> {
        let text = text.into();
        check_segments(&text, SOURCE_MIN_SEGMENTS, "source id")?;
        Ok(Self(text))
    }

    /// The id's text.
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

/// One of a node's inputs: another node's output or a source item's value.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash, Debug)]
pub enum InputId {
    /// A node's output.
    Node(NodeId),
    /// A source item's value.
    Source(SourceId),
}

impl From<NodeId> for InputId {
    fn from(id: NodeId) -> Self {
        Self::Node(id)
    }
}

impl From<SourceId> for InputId {
    fn from(id: SourceId) -> Self {
        Self::Source(id)
    }
}

impl From<&NodeId> for InputId {
    fn from(id: &NodeId) -> Self {
        Self::Node(id.clone())
    }
}

impl From<&SourceId> for InputId {
    fn from(id: &SourceId) -> Self {
        Self::Source(id.clone())
    }
}

/// Writes ids as their text.
macro_rules! id_formatting {
    ($($id:ty),*) => {$(
        impl fmt::Display for $id {
            fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
                f.write_str(&self.0)
            }
        }
        impl fmt::Debug for $id {
            fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
                write!(f, "{}({:?})", stringify!($id), self.0)
            }
        }
    )*};
}
id_formatting!(NodeId, SourceId);

impl fmt::Display for InputId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Node(id) => write!(f, "node {id}"),
            Self::Source(id) => write!(f, "source {id}"),
        }
    }
}
