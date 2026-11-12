//! The uncacheable suites (the director's condition (c): reported): every suite of the repo whose closure the scan
//! marks, with the reason, from the in-process walk ([`crate::closure::Closures`]).

use std::path::Path;
use std::time::Instant;

use crate::closure::Closures;
use crate::key::KeyContext;
use crate::patterns::Patterns;
use crate::select;

/// Prints `uncacheable <name>: <reason>` per marked suite and a count line, with the walk's seconds on stderr; the
/// exit code.
///
/// # Errors
/// When discovery, the walk or the scan fails.
pub fn list_uncacheable(root: &Path) -> Result<i32, String> {
    let patterns = Patterns::new().map_err(|e| e.to_string())?;
    let suites = select::found(root, &patterns).map_err(|e| e.to_string())?.suites;
    let started = Instant::now();
    let closures = Closures::walk(root, &patterns, &suites).map_err(|e| e.to_string())?;
    eprintln!(
        "walk: {} suites in {:.3} s",
        suites.len(),
        started.elapsed().as_secs_f64()
    );
    let context = KeyContext::new(root).map_err(|e| e.to_string())?;
    let mut marked = 0;
    for suite in &suites {
        let closure = closures
            .get(suite)
            .ok_or_else(|| format!("{} was not walked", suite.name))?;
        if let Some(why) = context.uncacheable(suite, closure) {
            marked += 1;
            println!("uncacheable {}: {why}", suite.name);
        }
    }
    println!("uncacheable DONE {marked} of {} suites", suites.len());
    Ok(0)
}
