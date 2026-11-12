//! The oracle fixtures' inputs, so an oracle test is hermetic. A fixture (`tests/fixtures/<name>.json`, a Python dump)
//! holds the Python's outputs for the repo's data at the commit it was dumped at; the Rust side recomputes them from
//! the live data. Each fixture has a sidecar (`<name>.inputs`) holding the fingerprint of the inputs it was dumped from,
//! the ones its test names in one const list of [`OracleInput`]s, each under the fingerprint the graph's source for it
//! uses. When the live inputs' fingerprint differs from the sidecar's, the data moved since the dump: [`check`] prints
//! `STALE ORACLE <name>: inputs <old> -> <new>` and the test passes without comparing, so an unrelated Kit or archive
//! change never fails `cargo test` and nobody needs a Python run to make it pass. A code change still fails it.
//!
//! Recording, the step after a Python dump (each dump script's docstring says it): copy or sample the dump into
//! `tests/fixtures`, then run the test with [`RECORD_VAR`] set (`SEOUL_ORACLE_RECORD=1 cargo test -p <crate> --test
//! <test>`), which rewrites the sidecar from the live inputs before comparing.

use std::collections::BTreeSet;
use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::Arc;

use cache::{Fingerprint, FingerprintBuilder};
use datum::{Datum, Item};
use kit::Kit;

use crate::archive::Archive;
use crate::error::{Result, SeoulError};
use crate::finishes::{FinishKey, Finishes};
use crate::sources::{archive_object, kit_path};

/// The environment variable that rewrites a fixture's sidecar from the live inputs.
pub const RECORD_VAR: &str = "SEOUL_ORACLE_RECORD";
/// The sidecar's extension, beside its fixture.
pub const SIDECAR_EXT: &str = "inputs";
/// The domain of an inputs fingerprint.
const ORACLE_DOMAIN: &str = "seoul.oracle.inputs";
/// The label of an archive role's input.
const ROLE_LABEL: &str = "role";

/// One input an oracle test reads from the repo, fingerprinted as its graph source is.
#[derive(Debug, Clone, Copy)]
pub enum OracleInput {
    /// A Kit value by path, under kit's fingerprint of it (the `kit.<path>` source's).
    Kit(&'static [&'static str]),
    /// A datum item, under the `datum.<NAME>` source's fingerprint.
    Datum(Item),
    /// A Plan scalar, under the `datum.P.<KEY>` source's fingerprint.
    Plan(&'static str),
    /// An archive object by id, under the `archive.<id>` source's fingerprint.
    Object(&'static str),
    /// Every archive object with this role, each id and fingerprint in id order.
    Role(&'static str),
}

/// Whether a fixture's dump matches the live inputs.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Freshness {
    /// The sidecar's fingerprint is the live one: compare.
    Fresh,
    /// The inputs moved since the dump: don't compare.
    Stale {
        /// The sidecar's.
        old: Fingerprint,
        /// The live inputs'.
        new: Fingerprint,
    },
}

/// The fingerprint of `inputs` read from the repo at `repo`, in the given order. Kit, the datum and the archive are
/// loaded only when an input needs them.
pub fn inputs_fingerprint(repo: &Path, inputs: &[OracleInput]) -> Result<Fingerprint> {
    let mut kit: Option<Arc<Kit>> = None;
    let mut datum: Option<Datum> = None;
    let mut archive: Option<Archive> = None;
    let mut builder = FingerprintBuilder::new(ORACLE_DOMAIN).u64(inputs.len() as u64);
    for input in inputs {
        let (label, fingerprint) = match *input {
            OracleInput::Kit(path) => (
                kit_path(path)?.as_str().to_owned(),
                loaded_kit(repo, &mut kit)?.fingerprint(path)?,
            ),
            OracleInput::Datum(item) => {
                let source = loaded_datum(repo, &mut kit, &mut datum)?.source(item)?;
                (source.id.as_str().to_owned(), source.fingerprint)
            }
            OracleInput::Plan(key) => {
                let source = loaded_datum(repo, &mut kit, &mut datum)?.plan_source(key)?;
                (source.id.as_str().to_owned(), source.fingerprint)
            }
            OracleInput::Object(id) => {
                let object = loaded_archive(repo, &mut archive)?.object(id)?;
                (archive_object(id)?.as_str().to_owned(), object.fingerprint())
            }
            OracleInput::Role(role) => {
                let objects = loaded_archive(repo, &mut archive)?.role(role);
                let mut role_builder = FingerprintBuilder::new(ORACLE_DOMAIN).u64(objects.len() as u64);
                for object in objects {
                    role_builder = role_builder.str(&object.id).fingerprint(&object.fingerprint());
                }
                (format!("{ROLE_LABEL}.{role}"), role_builder.finish())
            }
        };
        builder = builder.str(&label).fingerprint(&fingerprint);
    }
    Ok(builder.finish())
}

/// The fingerprint of finish keys' swatch sources, as [`inputs_fingerprint`] makes one: each key once (tones
/// removed), in key order, labelled by its source id under [`Finishes::fingerprint`]. For an oracle over a fixture's
/// own keys, passed to [`check`].
pub fn finishes_fingerprint<'a>(
    finishes: &Finishes,
    keys: impl IntoIterator<Item = &'a FinishKey>,
) -> Result<Fingerprint> {
    let bases: BTreeSet<FinishKey> = keys.into_iter().map(FinishKey::base).collect();
    let mut builder = FingerprintBuilder::new(ORACLE_DOMAIN).u64(bases.len() as u64);
    for key in &bases {
        builder = builder
            .str(key.source_id()?.as_str())
            .fingerprint(&finishes.fingerprint(key)?);
    }
    Ok(builder.finish())
}

/// The sidecar of the fixture at `fixture`.
#[must_use]
pub fn sidecar(fixture: &Path) -> PathBuf {
    fixture.with_extension(SIDECAR_EXT)
}

/// The line a stale fixture prints.
#[must_use]
pub fn stale_line(name: &str, old: &Fingerprint, new: &Fingerprint) -> String {
    format!("STALE ORACLE {name}: inputs {} -> {}", old.to_hex(), new.to_hex())
}

/// Checks the fixture `name` at `fixture` against `live`, its inputs' fingerprint now: with [`RECORD_VAR`] set it
/// writes `live` to the sidecar first. A stale fixture's line goes straight to the process's stderr, past the test
/// harness's capture, so `cargo test` shows it. A missing or malformed sidecar is an error.
pub fn check(name: &str, fixture: &Path, live: Fingerprint) -> Result<Freshness> {
    let path = sidecar(fixture);
    if std::env::var_os(RECORD_VAR).is_some() {
        fs::write(&path, format!("{}\n", live.to_hex())).map_err(|source| SeoulError::Io {
            path: path.clone(),
            source,
        })?;
    }
    let text = fs::read_to_string(&path).map_err(|source| SeoulError::Io {
        path: path.clone(),
        source,
    })?;
    let old = Fingerprint::from_hex(text.trim()).map_err(|e| SeoulError::Io {
        path: path.clone(),
        source: io::Error::new(io::ErrorKind::InvalidData, e.to_string()),
    })?;
    if old == live {
        return Ok(Freshness::Fresh);
    }
    // A failed write to stderr only loses the notice; the test still skips.
    let _ = writeln!(io::stderr(), "{}", stale_line(name, &old, &live));
    Ok(Freshness::Stale { old, new: live })
}

/// [`inputs_fingerprint`] of `inputs` under `repo`, then [`check`]: true when the test should compare.
pub fn fresh(name: &str, fixture: &Path, repo: &Path, inputs: &[OracleInput]) -> Result<bool> {
    let live = inputs_fingerprint(repo, inputs)?;
    Ok(check(name, fixture, live)? == Freshness::Fresh)
}

/// Kit, loaded once.
fn loaded_kit<'a>(repo: &Path, kit: &'a mut Option<Arc<Kit>>) -> Result<&'a Arc<Kit>> {
    let loaded = match kit.take() {
        Some(loaded) => loaded,
        None => Arc::new(Kit::load(repo)?),
    };
    Ok(kit.insert(loaded))
}

/// The datum, loaded once over the same Kit.
fn loaded_datum<'a>(repo: &Path, kit: &mut Option<Arc<Kit>>, datum: &'a mut Option<Datum>) -> Result<&'a Datum> {
    let loaded = match datum.take() {
        Some(loaded) => loaded,
        None => Datum::from_kit(Arc::clone(loaded_kit(repo, kit)?))?,
    };
    Ok(datum.insert(loaded))
}

/// The archive, loaded once.
fn loaded_archive<'a>(repo: &Path, archive: &'a mut Option<Archive>) -> Result<&'a Archive> {
    let loaded = match archive.take() {
        Some(loaded) => loaded,
        None => Archive::load(repo)?,
    };
    Ok(archive.insert(loaded))
}
