//! [`Finishes`]: every finish key resolved through the `kit` crate, Kit for `P:` and `K:` keys and the context module
//! (Context.luau, read the same way) for `F:` keys, each key's swatch a graph source item under kit's fingerprint of
//! its path.

use std::path::Path;
use std::sync::Arc;

use cache::Fingerprint;
use graph::encode;
use kit::Kit;

use crate::error::Result;
use crate::finishes::error::FinishError;
use crate::finishes::key::{FinishKey, FinishSource};
use crate::finishes::swatch::Swatch;
use crate::finishes::{CONTEXT_NAME, CONTEXT_PATH};
use crate::sources::SourceItem;

/// What resolves a finish key to its swatch: [`Finishes`] from the sources, or a node's [`crate::finishes::FinishSet`].
pub trait Swatches {
    /// The swatch of `key` (its tone ignored).
    fn swatch_of(&self, key: &FinishKey) -> std::result::Result<Swatch, FinishError>;
}

/// The finish keys' swatches, read from Kit and the context module.
#[derive(Debug, Clone)]
pub struct Finishes {
    kit: Arc<Kit>,
    context: Arc<Kit>,
}

impl Finishes {
    /// Loads Kit and the context module ([`CONTEXT_PATH`]) under `repo`.
    pub fn load(repo: &Path) -> Result<Self> {
        Self::with_kit(repo, Arc::new(Kit::load(repo)?))
    }

    /// Over an already loaded Kit, loading the context module under `repo`.
    pub fn with_kit(repo: &Path, kit: Arc<Kit>) -> Result<Self> {
        let context = Arc::new(Kit::load_module(repo, CONTEXT_PATH, CONTEXT_NAME)?);
        Ok(Self { kit, context })
    }

    /// The module a key's swatch is read from.
    fn module(&self, key: &FinishKey) -> &Kit {
        match key.source {
            FinishSource::Context(_) => &self.context,
            _ => &self.kit,
        }
    }

    /// The swatch of `key` (`Finishes.swatch`), or why it has none.
    pub fn swatch(&self, key: &FinishKey) -> std::result::Result<Swatch, FinishError> {
        let text = key.base().to_string();
        let value = self
            .module(key)
            .value(&key.path())
            .map_err(|source| FinishError::Unknown {
                key: text.clone(),
                source,
            })?;
        Swatch::of_value(&text, &value)
    }

    /// Whether a part of `key` hides what lies inside it (`Finishes.opaque`).
    pub fn opaque(&self, key: &FinishKey) -> std::result::Result<bool, FinishError> {
        Ok(self.swatch(key)?.opaque())
    }

    /// The fingerprint of the text that decides `key`'s swatch (kit's fingerprint of its path; its tone ignored).
    pub fn fingerprint(&self, key: &FinishKey) -> std::result::Result<Fingerprint, FinishError> {
        self.module(key)
            .fingerprint(&key.path())
            .map_err(|source| FinishError::Unknown {
                key: key.base().to_string(),
                source,
            })
    }

    /// `key`'s swatch as a graph source item ([`FinishKey::source_id`], [`Finishes::fingerprint`], the encoded
    /// [`Swatch`]): a key that doesn't resolve is an error here, before any node runs.
    pub fn source(&self, key: &FinishKey) -> Result<SourceItem> {
        let swatch = self.swatch(key)?;
        Ok((key.source_id()?, self.fingerprint(key)?, encode(&swatch)?))
    }

    /// The source items of `keys`, each swatch once (tones removed), in key order.
    pub fn sources<'a>(&self, keys: impl IntoIterator<Item = &'a FinishKey>) -> Result<Vec<SourceItem>> {
        let bases: std::collections::BTreeSet<FinishKey> = keys.into_iter().map(FinishKey::base).collect();
        bases.iter().map(|key| self.source(key)).collect()
    }
}

impl Swatches for Finishes {
    fn swatch_of(&self, key: &FinishKey) -> std::result::Result<Swatch, FinishError> {
        self.swatch(key)
    }
}
