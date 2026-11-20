//! One side's Kit sources (the entry module, the siblings its text requires, the plan module and the stubs' host), read
//! through a caller's reader: git at the base, the working tree at the head.

use crate::consts::{KIT_ENTRY, KIT_MODULES, KIT_STUBS_HOST, LUAU_EXT, PLAN_FILE};

/// The placeholder for a module's name in `kit::REQUIRE_FORM`.
const NAME_PLACEHOLDER: &str = "{}";

/// A module's name: its file name without LUAU_EXT, as Kit requires it (`kit_source.py` `require_text`).
pub fn module_name(path: &str) -> &str {
    let name = path.rsplit('/').next().unwrap_or(path);
    name.strip_suffix(LUAU_EXT).unwrap_or(name)
}

/// One side's Kit sources.
#[derive(Debug, Clone)]
pub struct KitSources {
    /// The entry module's text.
    pub entry: String,
    /// Each sibling the entry requires: its path and text, in KIT_MODULES order.
    pub siblings: Vec<(&'static str, String)>,
    /// The plan module's text.
    pub plan: String,
    /// The stubs' host's text (its BEGIN STUBS block is the Roblox stand-ins).
    pub stubs_host: String,
}

impl KitSources {
    /// Reads every source through `read` (a repo path to its text, or why it can't be read). A sibling counts only
    /// where the entry's text requires it, so a revision from before a sibling existed reads without it.
    pub fn read(read: impl Fn(&str) -> Result<String, String>) -> Result<Self, String> {
        let entry = read(KIT_ENTRY)?;
        let mut siblings = Vec::new();
        for &path in &KIT_MODULES[1..] {
            if entry.contains(&kit::REQUIRE_FORM.replace(NAME_PLACEHOLDER, module_name(path))) {
                siblings.push((path, read(path)?));
            }
        }
        Ok(Self {
            siblings,
            plan: read(PLAN_FILE)?,
            stubs_host: read(KIT_STUBS_HOST)?,
            entry,
        })
    }

    /// Each source with its repo path.
    pub fn files(&self) -> Vec<(&str, &str)> {
        let mut files = vec![(KIT_ENTRY, self.entry.as_str())];
        files.extend(self.siblings.iter().map(|(path, text)| (*path, text.as_str())));
        files.push((PLAN_FILE, self.plan.as_str()));
        files.push((KIT_STUBS_HOST, self.stubs_host.as_str()));
        files
    }
}
