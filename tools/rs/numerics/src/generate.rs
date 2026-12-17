//! The generation of the scene-numerics package (generate_numerics.py's default run, `main`'s generating branch and
//! `compile_tracks`, `write_package`): the compiler's tracks written as modules under `studio/club/client/PreparedNumerics`
//! and the manifest that records them.
//!
//! The compiles run side by side ([`crate::jobs`]): one compiler process lists the venues' tracks (the inventory, and
//! the Kit reads its setup made), then one process per track compiles it, the longest first, each under a slot of the
//! machine's pool. Every process reports the Kit values its own run read; the package records the union, each row
//! evaluated on a plain Kit, as one process that compiled every track would. A process's lines (the compiler's own, a
//! `PHASE parse record` pair per record but its Kit reads') are held and come out in track order, each process's lines
//! together, as soon as every earlier process's have, so the log reads the same on every run: the inventory process's
//! (both venues' coverage records) first, then each track's, then one `PHASE parse record` pair for the joined Kit reads.
//! (The one process of generate_numerics.py printed each venue's coverage record before its tracks and one pair for its
//! reads.)
//!
//! The package: each track's module and the shared scene modules ([`crate::modules`]), formatted by StyLua in batches side
//! by side ([`crate::format`]), then the manifest (`json.dumps(.., sort_keys=True, indent=2)`). A file in the generated
//! folder that no module names blocks the generation, after the modules are formatted and before any is written, with
//! generate_numerics.py's `generated directory inventory mismatch` and nothing removed. Prints `DONE scene numerics: <tracks> tracks, <modules>
//! modules, <bytes> raw source bytes`.

use std::collections::BTreeMap;
use std::fs;
use std::io::Write;
use std::path::Path;
use std::time::Instant;

use serde_json::{Map, Value};

use crate::check::validate;
use crate::compiler::{Compiler, Records, say};
use crate::deps::{kit_files, sha256_hex};
use crate::error::{self, Error, Result};
use crate::format::format_batch;
use crate::inputs::dependency_state;
use crate::inventory::directory_inventory;
use crate::jobs::Workers;
use crate::kitreads::{KitText, read_digests};
use crate::modules::build_modules;
use crate::names::{FIRST, FORMAT_VERSION, MANIFEST, MODE_ALL, MODE_FIRST, OUTPUT, SCOPE_ALL, SCOPE_FIRST, keys};
use crate::py;
use crate::pyjson::{dumps_indented, dumps_sorted};

/// What a generation is asked.
#[derive(Debug, Clone, Copy)]
pub struct Options {
    /// The first song only (a staging scope, never publish acceptance).
    pub first: bool,
    /// Luau's plain interpreter instead of native code.
    pub plain: bool,
}

/// The compiler's `only` argument for the run that compiles no track, and the separator in a track's.
const ONLY_NONE: &str = "";
const ONLY_SEPARATOR: &str = "/";
/// The compiler's data argument that names read paths (a generating mode takes none).
const NO_READ_PATHS: &str = "";
/// The fields of a track the manifest keeps (generate_numerics.py `write_package`'s `tracks`).
const TRACK_FIELDS: [&str; 7] = [
    keys::KIND,
    keys::VENUE_ID,
    keys::TRACK_KEY,
    "duration",
    "analysisRevision",
    "schemaVersion",
    "inputVersion",
];
/// A shared scene module's name prefix.
const SHARED_PREFIX: &str = "Shared";

/// A process's run: its lines and what it printed or how it failed.
struct Run {
    lines: Vec<u8>,
    records: Result<Records>,
}

/// One compiler process, its lines buffered.
fn run_process(compiler: &Compiler, job: usize, mode: &str, only: &str) -> Run {
    let mut lines = Vec::new();
    let records = compiler.run(Some(job), &[mode, NO_READ_PATHS, only], &mut lines);
    Run { lines, records }
}

/// The compiles: the coverage records, the prepared tracks in track order and the union of the Kit reads' rows.
struct Compiled {
    coverage: Vec<Value>,
    prepared: Vec<Value>,
    rows: BTreeMap<String, Value>,
}

/// The tracks `coverage` lists as `(venue, key, duration)`, or the first song's alone.
fn track_list(coverage: &[Value], first: bool) -> Result<Vec<(String, String, f64)>> {
    let mut tracks = Vec::new();
    for venue in coverage {
        let id = py::str_of(py::get(venue, keys::VENUE_ID)?);
        let by_key = py::get(venue, keys::TRACKS)?;
        for key in py::iter(py::get(venue, keys::KEYS)?)? {
            let key = py::str_of(&key);
            if first && (id.as_str(), key.as_str()) != FIRST {
                continue;
            }
            let duration = py::get(py::get(by_key, &key)?, "duration")?.as_f64().unwrap_or(0.0);
            tracks.push((id.clone(), key, duration));
        }
    }
    Ok(tracks)
}

/// Adds a run's Kit read rows to the union; a path two runs evaluate differently fails.
fn add_rows(rows: &mut BTreeMap<String, Value>, found: Vec<Value>) -> Result<()> {
    for row in found {
        let path = py::str_of(py::get(&row, keys::PATH)?);
        match rows.get(&path) {
            Some(have) if !py::eq(have, &row) => {
                return error::value(format!("Kit read {path} evaluated differently in two compiles"));
            }
            Some(_) => {}
            None => {
                rows.insert(path, row);
            }
        }
    }
    Ok(())
}

/// A run's records split into the coverage entries and the Kit read rows.
fn split_records(records: Records, rows: &mut BTreeMap<String, Value>) -> Result<Vec<Value>> {
    let mut coverage = Vec::new();
    for record in records.coverage {
        if py::contains(&record, keys::KIT_READS)? {
            add_rows(rows, py::iter(py::get(&record, keys::KIT_READS)?)?)?;
        } else {
            coverage.push(record);
        }
    }
    Ok(coverage)
}

/// generate_numerics.py `compile_tracks`: the inventory run, then every track side by side.
fn compile_tracks(compiler: &Compiler, options: Options, workers: &Workers, out: &mut dyn Write) -> Result<Compiled> {
    let mode = if options.first { MODE_FIRST } else { MODE_ALL };
    let mut inventory = workers.run(1, |_| Ok(run_process(compiler, 0, mode, ONLY_NONE)));
    let first_run = inventory
        .pop()
        .unwrap_or_else(|| error::value("the inventory did not run"))?;
    out.write_all(&first_run.lines).map_err(|e| error::os(&e, None))?;
    let mut rows = BTreeMap::new();
    let coverage = split_records(first_run.records?, &mut rows)?;
    let tracks = track_list(&coverage, options.first)?;
    let mut order: Vec<usize> = (0..tracks.len()).collect();
    order.sort_by(|&a, &b| tracks[b].2.total_cmp(&tracks[a].2));
    let mut finished: Vec<Option<Run>> = (0..tracks.len()).map(|_| None).collect();
    let mut failure: Option<(usize, Error)> = None;
    workers.each(
        &order,
        |job| {
            let (venue, key, _) = &tracks[job];
            Ok(run_process(
                compiler,
                job + 1,
                mode,
                &format!("{venue}{ONLY_SEPARATOR}{key}"),
            ))
        },
        |job, run| {
            match run {
                Ok(run) => finished[job] = Some(run),
                Err(e) => failure = lowest(failure.take(), job, e),
            }
            failure.is_none()
        },
    );
    let mut prepared = Vec::new();
    for (job, run) in finished.into_iter().enumerate() {
        let Some(run) = run else { break };
        out.write_all(&run.lines).map_err(|e| error::os(&e, None))?;
        match run.records {
            Ok(records) => {
                prepared.extend(records.prepared.iter().cloned());
                split_records(records, &mut rows)?;
            }
            Err(e) => {
                failure = lowest(failure.take(), job, e);
                break;
            }
        }
    }
    if let Some((_, e)) = failure {
        out.flush().map_err(|e| error::os(&e, None))?;
        return Err(e);
    }
    let joined = Instant::now();
    let record = Value::Object(Map::from_iter([(
        keys::KIT_READS.to_owned(),
        Value::Array(rows.values().cloned().collect()),
    )]));
    say(
        out,
        &format!(
            "PHASE parse record start transport_bytes={}",
            dumps_sorted(&record).len()
        ),
    )?;
    say(
        out,
        &format!("PHASE parse record done seconds={:.6}", joined.elapsed().as_secs_f64()),
    )?;
    Ok(Compiled {
        coverage,
        prepared,
        rows,
    })
}

/// The failure of the lowest-numbered job.
fn lowest(have: Option<(usize, Error)>, job: usize, e: Error) -> Option<(usize, Error)> {
    match have {
        Some((at, kept)) if at <= job => Some((at, kept)),
        _ => Some((job, e)),
    }
}

/// kit_reads.py `overall_digest`: the sha256 of the read digests as compact sorted JSON.
fn overall_digest(digests: &BTreeMap<String, String>) -> String {
    let table = Value::Object(
        digests
            .iter()
            .map(|(k, v)| (k.clone(), Value::String(v.clone())))
            .collect(),
    );
    sha256_hex(dumps_sorted(&table).as_bytes())
}

/// The manifest's `tracks`: each prepared track's identity fields and its scene names, sorted.
fn track_rows(prepared: &[Value]) -> Result<Vec<Value>> {
    let mut tracks = Vec::with_capacity(prepared.len());
    for record in prepared {
        let data = py::get(record, keys::DATA)?;
        let mut row = Map::new();
        for field in TRACK_FIELDS {
            row.insert(field.to_owned(), py::get(data, field)?.clone());
        }
        let mut scenes: Vec<String> = match py::get(data, keys::SCENES)? {
            Value::Object(map) => map.keys().cloned().collect(),
            other => py::iter(other)?.iter().map(py::str_of).collect(),
        };
        scenes.sort();
        row.insert(keys::SCENES.to_owned(), Value::from(scenes));
        tracks.push(Value::Object(row));
    }
    Ok(tracks)
}

/// The generation: compiles every track and writes the package.
pub fn generate(repo: &Path, options: Options, workers: &Workers, out: &mut dyn Write) -> Result<()> {
    let compiler = Compiler::new(repo, options.plain)?;
    let compiled = compile_tracks(&compiler, options, workers, out)?;
    let files = kit_files(compiler.snapshot())?;
    let whole: String = files.iter().map(|(_, text)| text.as_str()).collect();
    let entry = files.first().map_or("", |(_, text)| text.as_str());
    let rows: Vec<Value> = compiled.rows.values().cloned().collect();
    let digests = read_digests(&rows, &KitText::new(entry, &whole), out)?;
    write_package(repo, compiler.snapshot(), &compiled, &digests, options, workers, out)
}

/// generate_numerics.py `write_package`.
fn write_package(
    repo: &Path,
    snapshot: &Path,
    compiled: &Compiled,
    digests: &BTreeMap<String, String>,
    options: Options,
    workers: &Workers,
    out: &mut dyn Write,
) -> Result<()> {
    let Compiled { coverage, prepared, .. } = compiled;
    let tracks = track_rows(prepared)?;
    validate(coverage, &Value::Array(tracks.clone()), options.first)?;
    let (dependencies, source_digest) = dependency_state(snapshot, &overall_digest(digests))?;
    let sources = build_modules(prepared, &source_digest)?;
    let names: Vec<String> = sources.items().iter().map(|(name, _)| name.clone()).collect();
    let output = repo.join(OUTPUT);
    let input_bytes: usize = sources.items().iter().map(|(_, source)| source.len()).sum();
    say(
        out,
        &format!(
            "PHASE format batch start modules={} input_bytes={input_bytes}",
            names.len()
        ),
    )?;
    let started = Instant::now();
    let modules = format_batch(repo, sources.items(), workers)?;
    let output_bytes: usize = modules.iter().map(|(_, content)| content.len()).sum();
    say(
        out,
        &format!(
            "PHASE format batch done output_bytes={output_bytes} seconds={:.6}",
            started.elapsed().as_secs_f64()
        ),
    )?;
    directory_inventory(&output, &names, true)?;
    let actual_bytes = output_bytes as u64;
    let transport: u64 = prepared
        .iter()
        .map(|record| {
            record
                .get(keys::TRANSPORT_BYTES)
                .and_then(Value::as_u64)
                .unwrap_or_default()
        })
        .sum();
    let manifest = Manifest {
        coverage,
        tracks: &tracks,
        digests,
        dependencies: &dependencies,
        source_digest: &source_digest,
        modules: &modules,
        module_bytes: actual_bytes,
        transport_bytes: transport,
        options,
    };
    let metadata = manifest.value();
    publish(repo, snapshot, &modules, &metadata)?;
    say(
        out,
        &format!(
            "DONE scene numerics: {} tracks, {} modules, {output_bytes} raw source bytes",
            tracks.len(),
            modules.len()
        ),
    )
}

/// Validate the complete candidate outside the checkout. Publish its manifest last, restoring
/// only replaced files if another replacement fails.
fn publish(repo: &Path, snapshot: &Path, modules: &[(String, Vec<u8>)], metadata: &Value) -> Result<()> {
    let candidate = luaubundle::TempDir::new(crate::names::TEMP_PREFIX)?;
    let mut paths = Vec::new();
    for (name, bytes) in modules {
        let rel = Path::new(OUTPUT).join(name);
        stage(candidate.path(), &rel, bytes)?;
        paths.push(rel);
    }
    crate::inventory::verify_modules(candidate.path(), metadata)?;
    stage(
        candidate.path(),
        Path::new(MANIFEST),
        format!("{}\n", dumps_indented(metadata)).as_bytes(),
    )?;
    paths.push(MANIFEST.into());
    replace(repo, candidate.path(), &paths, || {
        crate::inputs::verify_snapshot(repo, snapshot)
    })
}

fn stage(root: &Path, rel: &Path, bytes: &[u8]) -> Result<()> {
    let path = root.join(rel);
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).map_err(|e| error::os(&e, Some(parent)))?;
    }
    fs::write(&path, bytes).map_err(|e| error::os(&e, Some(&path)))
}

/// Cross-volume scratch is fine for validation. Only rename from a temporary directory
/// inside each destination's parent, since even the manifest can be on another volume.
fn replace(
    repo: &Path,
    candidate: &Path,
    paths: &[std::path::PathBuf],
    validate: impl Fn() -> Result<()>,
) -> Result<()> {
    let mut staged = Vec::new();
    for rel in paths {
        let target = repo.join(rel);
        let parent = target
            .parent()
            .ok_or_else(|| Error::Value(format!("invalid target {}", target.display())))?;
        fs::create_dir_all(parent).map_err(|e| error::os(&e, Some(parent)))?;
        let dir = luaubundle::TempDir::new_in(parent, crate::names::TEMP_PREFIX)?;
        stage(dir.path(), Path::new("next"), &py::read_bytes(&candidate.join(rel))?)?;
        let existed = target.try_exists().map_err(|e| error::os(&e, Some(&target)))?;
        if existed {
            stage(dir.path(), Path::new("previous"), &py::read_bytes(&target)?)?;
        }
        staged.push((target, dir, existed));
    }
    validate()?;
    for (i, (target, dir, _)) in staged.iter().enumerate() {
        let ready = if i + 1 == staged.len() { validate() } else { Ok(()) };
        if let Err(e) =
            ready.and_then(|()| fs::rename(dir.path().join("next"), target).map_err(|e| error::os(&e, Some(target))))
        {
            let mut failures = vec![e.to_string()];
            for (target, dir, existed) in staged.drain(..i).rev() {
                let old = dir.path().join("previous");
                let restored = if existed {
                    fs::rename(&old, &target)
                } else {
                    fs::remove_file(&target)
                };
                if let Err(e) = restored {
                    let backup = if existed {
                        format!("; backup retained at {}", dir.keep().join("previous").display())
                    } else {
                        String::new()
                    };
                    failures.push(format!("restore {}: {e}{backup}", target.display()));
                }
            }
            return error::value(failures.join(", "));
        }
    }
    Ok(())
}

/// What the manifest records of a generation.
struct Manifest<'a> {
    coverage: &'a [Value],
    tracks: &'a [Value],
    digests: &'a BTreeMap<String, String>,
    dependencies: &'a BTreeMap<String, String>,
    source_digest: &'a str,
    modules: &'a [(String, Vec<u8>)],
    module_bytes: u64,
    transport_bytes: u64,
    options: Options,
}

impl Manifest<'_> {
    /// The manifest as the JSON object generate_numerics.py `write_package` builds (its keys sort when written).
    fn value(&self) -> Value {
        let shared = || self.modules.iter().filter(|(name, _)| name.starts_with(SHARED_PREFIX));
        let rows: Map<String, Value> = self
            .modules
            .iter()
            .map(|(name, content)| {
                let mut row = Map::new();
                row.insert(keys::BYTES.to_owned(), Value::from(content.len()));
                row.insert(keys::SHA256.to_owned(), Value::from(sha256_hex(content)));
                (name.clone(), Value::Object(row))
            })
            .collect();
        let scope = if self.options.first { SCOPE_FIRST } else { SCOPE_ALL };
        let mut metadata = Map::new();
        metadata.insert(keys::MODULE_BYTES.to_owned(), Value::from(self.module_bytes));
        metadata.insert(keys::FORMAT_VERSION.to_owned(), Value::from(FORMAT_VERSION));
        metadata.insert(keys::SCOPE.to_owned(), Value::from(scope));
        metadata.insert(keys::SOURCE_DIGEST.to_owned(), Value::from(self.source_digest));
        metadata.insert(keys::DEPENDENCIES.to_owned(), strings(self.dependencies));
        metadata.insert(keys::KIT_READS.to_owned(), strings(self.digests));
        metadata.insert(keys::COVERAGE.to_owned(), Value::Array(self.coverage.to_vec()));
        metadata.insert(keys::TRACKS.to_owned(), Value::Array(self.tracks.to_vec()));
        metadata.insert(
            keys::LUAU_MODE.to_owned(),
            Value::from(luaubundle::luau_mode(self.options.plain)),
        );
        metadata.insert(keys::TRANSPORT_BYTES.to_owned(), Value::from(self.transport_bytes));
        metadata.insert(keys::SHARED_MODULE_COUNT.to_owned(), Value::from(shared().count()));
        metadata.insert(
            keys::SHARED_BYTES.to_owned(),
            Value::from(shared().map(|(_, content)| content.len()).sum::<usize>()),
        );
        metadata.insert(keys::MODULES.to_owned(), Value::Object(rows));
        Value::Object(metadata)
    }
}

/// A table of strings as JSON.
fn strings(table: &BTreeMap<String, String>) -> Value {
    Value::Object(
        table
            .iter()
            .map(|(k, v)| (k.clone(), Value::String(v.clone())))
            .collect(),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::names::{MODE_COVERAGE, TEMP_PREFIX};
    use luaubundle::TempDir;
    use serde_json::json;

    #[test]
    fn reexport_during_compilation_preserves_the_prior_package() -> Result<()> {
        let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
        let input = TempDir::new(TEMP_PREFIX)?;
        let repo = input.path();
        let files = crate::inputs::compiler_inputs(&root)?;
        let count = luaubundle::tree::mirror_files(&root, repo, files.iter().map(std::path::PathBuf::as_path))?;
        eprintln!("compiler copied {count} dependencies");
        assert!(!repo.join(OUTPUT).exists());
        let plan = Path::new("studio/build/Plan.luau");
        let before = py::read_bytes(&repo.join(plan))?;
        let name = "fixture.luau";
        let module = Path::new(OUTPUT).join(name);
        stage(repo, &module, b"old")?;
        stage(repo, Path::new(MANIFEST), b"old manifest")?;
        let compiler = Compiler::new(repo, true)?;
        assert!(!compiler.snapshot().join(OUTPUT).exists());
        stage(repo, plan, b"return {}")?;
        let records = compiler.run(None, &[MODE_COVERAGE, ""], &mut Vec::new())?;
        assert!(!records.coverage.is_empty());
        assert_eq!(py::read_bytes(&compiler.snapshot().join(plan))?, before);
        let (dependencies, _) = dependency_state(compiler.snapshot(), "kit")?;
        assert_eq!(dependencies["studio/build/Plan.luau"], sha256_hex(&before));
        let modules = vec![(name.to_owned(), b"new".to_vec())];
        let data = json!({"modules":{(name):{"bytes":3,"sha256":sha256_hex(b"new")}},"moduleBytes":3});
        let result = publish(repo, compiler.snapshot(), &modules, &data);
        assert!(
            matches!(result,Err(Error::Value(ref message)) if message.contains("Plan.luau")),
            "{result:?}"
        );
        assert_eq!(py::read_bytes(&repo.join(&module))?, b"old");
        assert_eq!(py::read_bytes(&repo.join(MANIFEST))?, b"old manifest");
        stage(repo, plan, &before)?;
        publish(repo, compiler.snapshot(), &modules, &data)?;
        assert_eq!(py::read_bytes(&repo.join(&module))?, b"new");
        assert_eq!(crate::check::load_manifest(repo)?, data);
        Ok(())
    }

    #[test]
    fn failed_manifest_replacement_restores_prior_module() -> Result<()> {
        let repo = TempDir::new(TEMP_PREFIX)?;
        let candidate = TempDir::new(TEMP_PREFIX)?;
        let module = Path::new(OUTPUT).join("fixture.luau");
        stage(repo.path(), &module, b"old")?;
        stage(candidate.path(), &module, b"new")?;
        stage(candidate.path(), Path::new(MANIFEST), b"new manifest")?;
        let output = repo.path().join(OUTPUT);
        let calls = std::cell::Cell::new(0);
        let result = replace(
            repo.path(),
            candidate.path(),
            &[module.clone(), MANIFEST.into()],
            || {
                let count = fs::read_dir(&output).unwrap_or_else(|e| panic!("{e}")).count();
                assert_eq!(count, 2, "module and its destination-local staging directory");
                if calls.replace(1) == 0 {
                    return Ok(());
                }
                assert_eq!(py::read_bytes(&repo.path().join(&module))?, b"new");
                error::value("drift before manifest".to_owned())
            },
        );
        assert_eq!(fs::read_dir(&output).unwrap_or_else(|e| panic!("{e}")).count(), 1);
        assert!(matches!(result, Err(Error::Value(ref message)) if message.contains("drift before manifest")));
        assert_eq!(py::read_bytes(&repo.path().join(module))?, b"old");
        Ok(())
    }

    #[test]
    fn failed_restore_keeps_the_only_backup_and_reports_its_location() -> Result<()> {
        let repo = TempDir::new(TEMP_PREFIX)?;
        let candidate = TempDir::new(TEMP_PREFIX)?;
        let module = Path::new(OUTPUT).join("fixture.luau");
        let target = repo.path().join(&module);
        stage(repo.path(), &module, b"old")?;
        stage(candidate.path(), &module, b"new")?;
        stage(candidate.path(), Path::new(MANIFEST), b"new manifest")?;
        let result = replace(repo.path(), candidate.path(), &[module, MANIFEST.into()], || {
            if py::read_bytes(&target)? == b"new" {
                fs::remove_file(&target).map_err(|e| error::os(&e, Some(&target)))?;
                fs::create_dir(&target).map_err(|e| error::os(&e, Some(&target)))?;
                return error::value("manifest failure");
            }
            Ok(())
        });
        let Err(Error::Value(message)) = result else {
            panic!("unexpected result {result:?}")
        };
        let (_, backup) = message
            .split_once("backup retained at ")
            .unwrap_or_else(|| panic!("{message}"));
        assert!(Path::new(backup).starts_with(repo.path()));
        assert_eq!(py::read_bytes(Path::new(backup))?, b"old");
        Ok(())
    }
}
