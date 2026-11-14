//! The paths and names the check reads, each under its Python name (generate_numerics.py, generate.py), repo-relative.

/// The tools' folder (generate_numerics.py `TOOLS`).
pub const TOOLS: &str = "docs/detail-notes/45-precomputed-shows/tools";
/// The compiler the check runs (generate_numerics.py `RUNNER`).
pub const RUNNER: &str = "docs/detail-notes/45-precomputed-shows/tools/extract_numerics.luau";
/// The generated package (generate_numerics.py `OUTPUT`).
pub const OUTPUT: &str = "studio/club/client/PreparedNumerics";
/// The package's manifest (generate_numerics.py `MANIFEST`).
pub const MANIFEST: &str = "docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json";
/// The generated registry module, and the text before the source digest's literal in it (generate_numerics.py's
/// `Index.SourceDigest = ` line).
pub const INDEX_MODULE: &str = "Index.luau";
pub const INDEX_DIGEST_PREFIX: &str = "Index.SourceDigest = ";
/// The Kit read tracer the compiler loads (generate_numerics.py `KIT_READS_TRACER`).
pub const KIT_READS_TRACER: &str = "studio/club/tests/KitReads.luau";
/// The Python files the numerics state also hashes (generate_numerics.py's own file and `kit_reads.py`).
pub const NUMERICS_TOOL: &str = "docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py";
pub const KIT_READS_TOOL: &str = "docs/detail-notes/45-precomputed-shows/tools/kit_reads.py";
/// The suffix of Kit's entry module that keys the digest of Kit's read values (generate_numerics.py `KIT_READS_KEY`).
pub const READS_SUFFIX: &str = "#reads";
/// The manifest's format (generate_numerics.py `FORMAT_VERSION`).
pub const FORMAT_VERSION: i64 = 1;

/// Where the compiler runs in the private tree (generate.py `VIRTUAL_RUNNER`).
pub const VIRTUAL_RUNNER: &str = "studio/club/tests/PreparedExport.luau";
/// The prefix of a record line on the compiler's stdout (generate.py `RECORD_PREFIX`).
pub const RECORD_PREFIX: &str = "PREPARED ";
/// The one track of a first-song scope (generate.py `FIRST`).
pub const FIRST: (&str, &str) = ("hanmadang", "StadiumBigRoomHouseD");
/// The stubs' host the compiler loads Kit behind (generate.py `run_compiler`'s second source).
pub const STUBS_HOST: &str = "studio/npc/tests/kit.luau";
/// The private tree's folder prefix and the compiler's stderr file in it (generate.py `run_compiler`).
pub const TEMP_PREFIX: &str = "prepared-shows-";
pub const STDERR_NAME: &str = "compiler.stderr";
/// The compiler's mode for a check (generate_numerics.py `check_package`).
pub const MODE_COVERAGE: &str = "coverage";
/// The separator of the read paths the compiler takes as one argument (generate_numerics.py `compile_tracks`).
pub const READ_PATH_SEPARATOR: &str = "\n";

/// The manifest's keys.
pub mod keys {
    /// generate_numerics.py `LUAU_MODE_KEY`: the mode the numbers were computed on, outside every digest.
    pub const LUAU_MODE: &str = "luauMode";
    pub const KIT_READS: &str = "kitReads";
    pub const FORMAT_VERSION: &str = "formatVersion";
    pub const SOURCE_DIGEST: &str = "sourceDigest";
    pub const DEPENDENCIES: &str = "dependencies";
    pub const COVERAGE: &str = "coverage";
    pub const TRACKS: &str = "tracks";
    pub const SCOPE: &str = "scope";
    pub const MODULES: &str = "modules";
    pub const MODULE_BYTES: &str = "moduleBytes";
    /// A module's row.
    pub const BYTES: &str = "bytes";
    pub const SHA256: &str = "sha256";
    /// A compiler record's keys.
    pub const DATA: &str = "data";
    pub const TRANSPORT_BYTES: &str = "transportBytes";
    /// A Kit read row's keys.
    pub const PATH: &str = "path";
    pub const VALUE: &str = "value";
    pub const FUNCTIONS: &str = "functions";
    /// A coverage venue's and a track's keys.
    pub const VENUE_ID: &str = "venueId";
    pub const KEYS: &str = "keys";
    pub const TRACK_KEY: &str = "trackKey";
    pub const SCENES: &str = "scenes";
    /// The fields a track must match its coverage entry in, then its venue in.
    pub const TRACK_FIELDS: [&str; 2] = ["duration", "analysisRevision"];
    pub const VERSION_FIELDS: [&str; 3] = ["kind", "schemaVersion", "inputVersion"];
}

/// The manifest's scope names.
pub const SCOPE_FIRST: &str = "first";
pub const SCOPE_ALL: &str = "all";

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::{Path, PathBuf};

    pub(crate) fn repo() -> PathBuf {
        Path::new(env!("CARGO_MANIFEST_DIR"))
            .ancestors()
            .nth(3)
            .unwrap_or(Path::new("."))
            .to_path_buf()
    }

    /// The names against generate.py's and generate_numerics.py's text (a drift test).
    #[test]
    fn the_names_match_the_python() {
        let load = |file: &str| pysource::PySource::load(&repo(), file).unwrap_or_else(|e| panic!("{e}"));
        let export = load(&format!("{TOOLS}/generate.py"));
        let string = |source: &pysource::PySource, name: &str| source.string(name).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(string(&export, "VIRTUAL_RUNNER"), VIRTUAL_RUNNER);
        assert_eq!(string(&export, "RECORD_PREFIX"), RECORD_PREFIX);
        let ok = |r: pysource::Result<()>| r.unwrap_or_else(|e| panic!("{e}"));
        ok(export.expect("FIRST", &format!("(\"{}\", \"{}\")", FIRST.0, FIRST.1)));
        let numerics = load(NUMERICS_TOOL);
        assert_eq!(string(&numerics, "LUAU_MODE_KEY"), keys::LUAU_MODE);
        ok(numerics.expect("FORMAT_VERSION", &FORMAT_VERSION.to_string()));
        ok(numerics.expect("RUNNER", "TOOLS / \"extract_numerics.luau\""));
        ok(numerics.expect("OUTPUT", &format!("REPO / \"{OUTPUT}\"")));
        ok(numerics.expect("MANIFEST", "TOOLS / \"numerics_manifest.json\""));
        ok(numerics.expect("KIT_READS_TRACER", &format!("REPO / \"{KIT_READS_TRACER}\"")));
        ok(numerics.expect("KIT_READS_KEY", &format!("KIT_FILE + \"{READS_SUFFIX}\"")));
        assert!(RUNNER.starts_with(TOOLS) && MANIFEST.starts_with(TOOLS) && KIT_READS_TOOL.starts_with(TOOLS));
    }
}
