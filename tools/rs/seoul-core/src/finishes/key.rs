//! [`FinishKey`]: a finish key's parts, by the rows' one grammar ([`crate::rows::is_finish`]).

use std::fmt;

use graph::SourceId;

use crate::error::Result;
use crate::finishes::error::FinishError;
use crate::finishes::{FINISH_TABLE, PALETTE_TABLE};
use crate::rows::names::{FINISH_CONTEXT, FINISH_KIT, FINISH_KIT_SEP, FINISH_PALETTE, FINISH_TONE_SEP};
use crate::rows::{Finish, is_finish};
use crate::sources::{context_path, kit_path};

/// Where a finish key's swatch lives.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum FinishSource {
    /// `P:<entry>`: Kit.Palette[entry].
    Palette(String),
    /// `F:<entry>`: Context.Finish[entry].
    Context(String),
    /// `K:<table>.<entry>`: Kit[table].Finish[entry].
    Kit {
        /// The Kit table.
        table: String,
        /// The entry of its Finish table.
        entry: String,
    },
}

/// A parsed finish key: its swatch's source and its tone step.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct FinishKey {
    /// The swatch's source.
    pub source: FinishSource,
    /// The tone step after `@`, when the key has one (it changes only the colour).
    pub tone: Option<i64>,
}

impl FinishKey {
    /// Parses a key's text; text that isn't a finish key is [`FinishError::NotAKey`].
    pub fn parse(text: &str) -> std::result::Result<Self, FinishError> {
        let not_a_key = || FinishError::NotAKey { key: text.to_owned() };
        if !is_finish(text) {
            return Err(not_a_key());
        }
        let (base, tone) = match text.split_once(FINISH_TONE_SEP) {
            Some((base, step)) => (base, Some(step.parse::<i64>().map_err(|_| not_a_key())?)),
            None => (text, None),
        };
        let source = if let Some(entry) = base.strip_prefix(FINISH_PALETTE) {
            FinishSource::Palette(entry.to_owned())
        } else if let Some(entry) = base.strip_prefix(FINISH_CONTEXT) {
            FinishSource::Context(entry.to_owned())
        } else {
            let rest = base.strip_prefix(FINISH_KIT).ok_or_else(not_a_key)?;
            let (table, entry) = rest.split_once(FINISH_KIT_SEP).ok_or_else(not_a_key)?;
            FinishSource::Kit {
                table: table.to_owned(),
                entry: entry.to_owned(),
            }
        };
        Ok(Self { source, tone })
    }

    /// The key of a row's finish.
    pub fn of(finish: &Finish) -> std::result::Result<Self, FinishError> {
        Self::parse(finish.as_str())
    }

    /// The same swatch without a tone: the key a node declares and a source item stands for.
    #[must_use]
    pub fn base(&self) -> Self {
        Self {
            source: self.source.clone(),
            tone: None,
        }
    }

    /// The path of its swatch: in Kit for `P:` and `K:` (`["Palette", entry]`, `[table, "Finish", entry]`), in the
    /// context module for `F:` (`["Finish", entry]`).
    #[must_use]
    pub fn path(&self) -> Vec<&str> {
        match &self.source {
            FinishSource::Palette(entry) => vec![PALETTE_TABLE, entry],
            FinishSource::Context(entry) => vec![FINISH_TABLE, entry],
            FinishSource::Kit { table, entry } => vec![table, FINISH_TABLE, entry],
        }
    }

    /// The graph source id of its swatch: `kit.<path>` for `P:` and `K:`, `context.<path>` for `F:`.
    pub fn source_id(&self) -> Result<SourceId> {
        match self.source {
            FinishSource::Context(_) => context_path(&self.path()),
            _ => kit_path(&self.path()),
        }
    }
}

impl fmt::Display for FinishKey {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match &self.source {
            FinishSource::Palette(entry) => write!(f, "{FINISH_PALETTE}{entry}")?,
            FinishSource::Context(entry) => write!(f, "{FINISH_CONTEXT}{entry}")?,
            FinishSource::Kit { table, entry } => write!(f, "{FINISH_KIT}{table}{FINISH_KIT_SEP}{entry}")?,
        }
        match self.tone {
            Some(step) => write!(f, "{FINISH_TONE_SEP}{step}"),
            None => Ok(()),
        }
    }
}
