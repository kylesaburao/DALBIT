//! The paths and names the check reads, each under its Python name (generate_numerics.py, generate.py, now this crate's), repo-relative.

/// The tools' folder (generate_numerics.py `TOOLS`).
pub const TOOLS: &str = "docs/detail-notes/45-precomputed-shows/tools";
/// The compiler the check runs (generate_numerics.py `RUNNER`).
pub const RUNNER: &str = "docs/detail-notes/45-precomputed-shows/tools/extract_numerics.luau";
/// The generated package (generate_numerics.py `OUTPUT`).
pub const OUTPUT: &str = "studio/club/client/PreparedNumerics";
/// The package's manifest (generate_numerics.py `MANIFEST`).
pub const MANIFEST: &str = "docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json";
/// The show data files the check compares, one path per line (the list's one home).
pub const SHOW_INPUTS: &str = "docs/detail-notes/45-precomputed-shows/tools/show_inputs.txt";
/// The files besides the closure's that the manifest's `dependencies` records for the numerics tools: the compiler's
/// runner, the Kit read tracer, and the Python generator's own files.
pub const NUMERICS_FILES: [&str; 4] = [
    "docs/detail-notes/45-precomputed-shows/tools/extract_numerics.luau",
    "docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py",
    "docs/detail-notes/45-precomputed-shows/tools/kit_reads.py",
    "studio/club/tests/KitReads.luau",
];
/// The key of the Kit reads' digest in `dependencies`: Kit's entry file and this suffix.
pub const KIT_READS_SUFFIX: &str = "#reads";
/// The compiler's tagged sentinel for an infinity, and the tag's value for a positive one.
pub const NUMBER_TAG: &str = "__preparedNumber";
pub const NUMBER_TAG_INFINITY: &str = "positiveInfinity";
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
/// The compiler's modes for a generation: every track, or the first song's.
pub const MODE_ALL: &str = "all";
pub const MODE_FIRST: &str = "first";
/// The separator of the read paths the compiler takes as one argument (generate_numerics.py `compile_tracks`).
pub const READ_PATH_SEPARATOR: &str = "\n";

/// The manifest's keys.
pub mod keys {
    /// generate_numerics.py `LUAU_MODE_KEY`: the mode the numbers were computed on, outside every digest.
    pub const LUAU_MODE: &str = "luauMode";
    pub const KIT_READS: &str = "kitReads";
    pub const FORMAT_VERSION: &str = "formatVersion";
    pub const DEPENDENCIES: &str = "dependencies";
    pub const COVERAGE: &str = "coverage";
    pub const TRACKS: &str = "tracks";
    pub const SCOPE: &str = "scope";
    pub const MODULES: &str = "modules";
    pub const MODULE_BYTES: &str = "moduleBytes";
    pub const SOURCE_DIGEST: &str = "sourceDigest";
    pub const SHARED_MODULE_COUNT: &str = "sharedModuleCount";
    pub const SHARED_BYTES: &str = "sharedBytes";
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
    pub const KIND: &str = "kind";
    pub const SCENES: &str = "scenes";
    /// The fields a track must match its coverage entry in, then its venue in.
    pub const TRACK_FIELDS: [&str; 2] = ["duration", "analysisRevision"];
    pub const VERSION_FIELDS: [&str; 3] = ["kind", "schemaVersion", "inputVersion"];
}

/// The manifest's scope names.
pub const SCOPE_FIRST: &str = "first";
pub const SCOPE_ALL: &str = "all";
