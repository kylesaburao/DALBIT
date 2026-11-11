//! The uncacheable suites (the director's condition (c): reported): every suite of the repo whose closure the scan
//! marks, with the reason, from a closure manifest.

use std::path::Path;

use crate::app::tree_listing;
use crate::closure::{ClosureSource, Manifest};
use crate::discover::{self, Suite};
use crate::key::KeyContext;
use crate::patterns::Patterns;
use crate::repo::{self, Disk};

/// Prints `uncacheable <name>: <reason>` per marked suite and a count line; the exit code.
///
/// # Errors
/// When the manifest, discovery or the scan fails.
pub fn list_uncacheable(root: &Path, manifest: &Path) -> Result<i32, String> {
    let text = std::fs::read_to_string(manifest).map_err(|e| e.to_string())?;
    let listing = tree_listing(root).map_err(|e| e.to_string())?;
    let source = Manifest::parse(&text, root, &listing).map_err(|e| e.to_string())?;
    let patterns = Patterns::new().map_err(|e| e.to_string())?;
    let tests = discover::test_files(&repo::studio_files(root).map_err(|e| e.to_string())?);
    let suites: Vec<Suite> = discover::discover(&patterns, &tests, &Disk::new(root)).map_err(|e| e.to_string())?;
    let context = KeyContext::new(root, source.infra(), source.kit_files()).map_err(|e| e.to_string())?;
    let mut marked = 0;
    for suite in &suites {
        let closure = source.closure(suite)?;
        if let Some(why) = context.uncacheable(suite, &closure) {
            marked += 1;
            println!("uncacheable {}: {why}", suite.name);
        }
    }
    println!("uncacheable DONE {marked} of {} suites", suites.len());
    Ok(0)
}
