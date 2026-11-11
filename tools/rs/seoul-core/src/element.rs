//! Elements: [`ElementId`] (a graph [`NodeId`], `seoul.<section>.<kind>.<key>`) and [`ElementRows`], one element's
//! rows in element-local form: string values, references to the element's own rows by local index or to another
//! element's by its id, every number on the lattice. Page assembly ([`crate::assemble`]) numbers them globally.

use std::collections::BTreeMap;
use std::fmt;

use cache::Fingerprint;
use graph::NodeId;
use serde::{Deserialize, Deserializer, Serialize, Serializer};

use crate::error::{Result, SeoulError};
use crate::rows::{Meta, Model, Part, Row, RowKey};

/// The tool segment of every Seoul element id.
pub const TOOL: &str = "seoul";

/// An element's id: a graph node id whose tool is [`TOOL`].
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct ElementId(NodeId);

impl ElementId {
    /// Validates `text` as `seoul.<section>.<kind>.<key>` (a [`NodeId`] whose tool is [`TOOL`]).
    pub fn new(text: impl Into<String>) -> Result<Self> {
        let text = text.into();
        let id = NodeId::new(text.clone()).map_err(|e| SeoulError::Element {
            id: text.clone(),
            reason: e.to_string(),
        })?;
        if id.tool() != TOOL {
            return Err(SeoulError::Element {
                id: text,
                reason: format!("its tool segment isn't {TOOL}"),
            });
        }
        Ok(Self(id))
    }

    /// The id of `seoul.<section>.<kind>.<key>`.
    pub fn of(section: &str, kind: &str, key: &str) -> Result<Self> {
        Self::new(format!("{TOOL}.{section}.{kind}.{key}"))
    }

    /// The text.
    #[must_use]
    pub fn as_str(&self) -> &str {
        self.0.as_str()
    }

    /// The graph node id.
    #[must_use]
    pub fn node_id(&self) -> &NodeId {
        &self.0
    }

    /// The section segment.
    #[must_use]
    pub fn section(&self) -> &str {
        self.0.section()
    }

    /// The kind segment.
    #[must_use]
    pub fn kind(&self) -> &str {
        self.0.kind()
    }

    /// The key.
    #[must_use]
    pub fn key(&self) -> &str {
        self.0.key()
    }
}

impl fmt::Display for ElementId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.as_str())
    }
}

impl fmt::Debug for ElementId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "ElementId({:?})", self.as_str())
    }
}

impl Serialize for ElementId {
    fn serialize<S: Serializer>(&self, s: S) -> std::result::Result<S::Ok, S::Error> {
        s.serialize_str(self.as_str())
    }
}

impl<'de> Deserialize<'de> for ElementId {
    fn deserialize<D: Deserializer<'de>>(d: D) -> std::result::Result<Self, D::Error> {
        let text = String::deserialize(d)?;
        Self::new(text).map_err(serde::de::Error::custom)
    }
}

/// One element's rows (element-local form, module doc): the models it declares, its Meta rows (in its own order,
/// the unused ones included), its parts and its per-part rows by key (only non-empty keys are present).
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ElementRows {
    /// The id.
    pub id: ElementId,
    /// The models it declares.
    pub models: Vec<Model>,
    /// Its Meta rows.
    pub meta: Vec<Meta>,
    /// Its parts.
    pub parts: Vec<Part>,
    /// Its per-part rows by key, each key present only with rows.
    pub rows: BTreeMap<RowKey, Vec<Row>>,
}

impl ElementRows {
    /// An element with no rows.
    #[must_use]
    pub fn new(id: ElementId) -> Self {
        Self {
            id,
            models: Vec::new(),
            meta: Vec::new(),
            parts: Vec::new(),
            rows: BTreeMap::new(),
        }
    }

    /// A key's rows (none when absent).
    #[must_use]
    pub fn rows(&self, key: RowKey) -> &[Row] {
        self.rows.get(&key).map_or(&[], Vec::as_slice)
    }

    /// Adds a row of `key`; returns its 1-based index.
    pub fn push_row(&mut self, key: RowKey, row: Row) -> Result<u32> {
        let list = self.rows.entry(key).or_default();
        list.push(row);
        count_u32(list.len())
    }

    /// Its Meta rows' sourceIds, in its Meta order, each once.
    #[must_use]
    pub fn source_ids(&self) -> Vec<&str> {
        let mut out: Vec<&str> = Vec::new();
        for m in &self.meta {
            if !out.contains(&m.source_id.as_str()) {
                out.push(&m.source_id);
            }
        }
        out
    }

    /// The output hash: the sha256 of the graph's encoding of the rows ([`graph::encode`]), the hash a node's
    /// manifest gives for this output.
    pub fn output_hash(&self) -> Result<Fingerprint> {
        Ok(Fingerprint::of_bytes(graph::encode(self)?.as_bytes()))
    }
}

/// A list length as a 1-based row index; an error past `u32::MAX` rows.
pub(crate) fn count_u32(n: usize) -> Result<u32> {
    u32::try_from(n).map_err(|_| SeoulError::Row {
        place: "a row list".to_owned(),
        reason: format!("{n} rows, past a u32 index"),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_are_seoul_node_ids() {
        let id = ElementId::of("roof", "deck", "lobe2.run031").unwrap();
        assert_eq!(id.as_str(), "seoul.roof.deck.lobe2.run031");
        assert_eq!((id.section(), id.kind(), id.key()), ("roof", "deck", "lobe2.run031"));
        assert!(ElementId::new("district.a.b.c").is_err());
        assert!(ElementId::new("seoul.a.b").is_err());
        assert!(ElementId::new("seoul.a.b.c d").is_err());
    }

    #[test]
    fn rows_serialise_and_hash() {
        let mut e = ElementRows::new(ElementId::of("site", "x", "y").unwrap());
        let h0 = e.output_hash().unwrap();
        e.meta.push(Meta {
            source_id: "s".into(),
            group: "g".into(),
            component: "c".into(),
            placement: "p".into(),
        });
        assert_ne!(e.output_hash().unwrap(), h0);
        let back: ElementRows = graph::decode(graph::encode(&e).unwrap().as_bytes()).unwrap();
        assert_eq!(back, e);
        assert_eq!(e.source_ids(), ["s"]);
    }
}
