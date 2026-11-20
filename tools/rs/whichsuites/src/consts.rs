//! The tool's named constants (and those it shares with run_suites.py and kit_source.py, named for their files).
//! Kit's module list is the kit crate's ([`KIT_MODULES`], from studio/gates/kit_modules.txt), never copied here.

use std::sync::LazyLock;

pub use kit::{KIT_ENTRY, KIT_FORWARD_HELPER, KIT_FORWARDERS, KIT_MODULES, KIT_MODULES_FILE, PALETTE_MODULE};
/// The suite runner the bundled tests go through (`BUNDLE_RUNNER`, studio/gates/run_suites.py:98).
pub const BUNDLE_RUNNER: &str = "studio/gates/luau_bundle.py";

/// The plain run line (`RUN_LINE`): run_suites' wrapper, which builds the Rust runner from the checkout.
pub const RUN_LINE: &str = "tools/rs/bin/run_suites";
/// `FULL_REASON`.
pub const FULL_REASON: &str = "run the full suite: ";
/// `FULL_SHARED`.
pub const FULL_SHARED: &str = "shared test infrastructure changed: ";
/// `FULL_ONLY`.
pub const FULL_ONLY: &str = concat!(
    "run only the line above, once: the full run replaces any listed suites, so don't run a list of suites ",
    "before it or as well"
);
/// `ONLY`.
pub const ONLY: &str = "--only";
/// `UPSTREAM`.
pub const UPSTREAM: &str = "origin/main";
/// `BASE_PLACEHOLDER`.
pub const BASE_PLACEHOLDER: &str = "<base>";

/// `LUAU_EXT`.
pub const LUAU_EXT: &str = ".luau";
/// `PY_EXT`.
pub const PY_EXT: &str = ".py";
/// `SH_EXT`.
pub const SH_EXT: &str = ".sh";
/// `SCANNED_EXTS`.
pub const SCANNED_EXTS: [&str; 3] = [LUAU_EXT, PY_EXT, SH_EXT];
/// `READABLE_EXTS`.
pub const READABLE_EXTS: [&str; 7] = [LUAU_EXT, PY_EXT, SH_EXT, ".json", ".md", ".txt", ".csv"];
/// `DOCS_PREFIX`.
pub const DOCS_PREFIX: &str = "docs/";
/// The one place under docs/ that holds code: `docs_only` (the parity cases) counts a path with it as code (`DOCS_TOOLS`).
pub const DOCS_TOOLS: &str = "/tools/";
/// Larger files are generated data: they count as read but aren't walked for reads (`MAX_SCAN_BYTES`).
pub const MAX_SCAN_BYTES: u64 = 512 * 1024;
/// A stem this common across the repo says nothing (`STEM_MATCHES_MAX`).
pub const STEM_MATCHES_MAX: usize = 6;
/// A changed key shorter than this would match any Python file's word (`SHORTEST_KEY`).
pub const SHORTEST_KEY: usize = 3;

/// `KIT_TOKEN`.
pub const KIT_TOKEN: &str = "kit";
/// `LS_PREFIX`.
pub const LS_PREFIX: &str = "ls:";
/// `GIT_PREFIX`.
pub const GIT_PREFIX: &str = "git:";
/// `PLAN_FILE`.
pub const PLAN_FILE: &str = "studio/build/Plan.luau";
/// The stubs' host: its BEGIN STUBS block is the Roblox stand-ins every offline load of Kit runs under.
pub const KIT_STUBS_HOST: &str = "studio/npc/tests/kit.luau";
/// `KIT_SOURCE_FILE`.
pub const KIT_SOURCE_FILE: &str = "studio/gates/kit_source.py";
/// `KIT_FILES`: Kit's modules, their forwarders, the forwarders' helper and the module list itself, so a suite that
/// takes Kit is keyed on each.
pub static KIT_FILES: LazyLock<Vec<&'static str>> = LazyLock::new(|| {
    let mut files = KIT_MODULES.to_vec();
    files.extend_from_slice(KIT_FORWARDERS);
    files.push(KIT_FORWARD_HELPER);
    files.push(KIT_MODULES_FILE);
    files
});
/// `BUILD_MOCK_MODULE`.
pub const BUILD_MOCK_MODULE: &str = "build_mock_test";
/// The offline build mock's driver: a library that Python modules and `mockrun` import, frozen.
pub const BUILD_MOCK_SCRIPT: &str = "studio/gates/tests/build_mock_test.py";
/// Scripts that are never a suite, though a header names one as its command ([`crate::discover::discover`] leaves out
/// every command they run): libraries kept under a tests folder.
pub const NOT_SUITES: [&str; 1] = [BUILD_MOCK_SCRIPT];
/// `FULL_SUITE_FILES`: the shared runners no suite names as a read, which the bundled suites (`luau_bundle.py`) and the
/// Kit readers (`kit_source.py`, which builds the Kit chunk every `kit` source hands them) run through, so only a full
/// run can say which a change reaches. A shared module a suite requires or imports (the Kit stubs and shims,
/// build_mock_test) isn't here: the suites that read it are picked by their reads.
pub const FULL_SUITE_FILES: [&str; 2] = [BUNDLE_RUNNER, KIT_SOURCE_FILE];
/// The numerics' freshness check: besides the show data files it names, it compares the Kit values the show compiler
/// reads (the numerics manifest's NUMERICS_KIT_READS), so a Kit change lists it when a block it reads changed.
pub const SHOW_KIT_READER: &str = "club/tests/prepared_freshness.sh";
/// The Seoul suites' name prefix (studio/context/tests/seoul_*): docs/BUILDER.md "Heavy runs" item 3a runs them for a
/// Kit change only when a touched section is build-read.
pub const SEOUL_SUITES_PREFIX: &str = "context/tests/seoul_";

/// `NUMERICS_TOOLS`.
pub const NUMERICS_TOOLS: &str = "docs/detail-notes/45-precomputed-shows/tools";
/// `NUMERICS_MANIFEST`.
pub const NUMERICS_MANIFEST: &str = "docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json";
/// The manifest's Kit reads: each Kit path the show compiler reads (`Kit.ClubLife.Cues`), with its digest.
pub const NUMERICS_KIT_READS: &str = "kitReads";
/// `NUMERICS_DEPENDENCIES`.
pub const NUMERICS_DEPENDENCIES: &str = "dependencies";
/// The show data files whose change regenerates the numerics, one path per line, `#` lines comments (the list's one
/// home; the numerics reminder names them).
pub const NUMERICS_SHOW_INPUTS: &str = "docs/detail-notes/45-precomputed-shows/tools/show_inputs.txt";
/// The comment mark of a line in NUMERICS_SHOW_INPUTS.
pub const NUMERICS_LIST_COMMENT: &str = "#";
/// `NUMERICS_README`.
pub const NUMERICS_README: &str = "docs/detail-notes/45-precomputed-shows/README.md";
/// Each ECLIPSE proof with the dump that holds its entry points (`PROOFS`).
pub const PROOFS: [(&str, &str); 2] = [
    (
        "studio/club/tests/show/eclipse_proofs.sh",
        "studio/club/tests/show/eclipse_dump.luau",
    ),
    ("studio/club/tests/rave_golden.sh", "studio/club/tests/rave_golden.luau"),
];
/// The stadium's generated numerics (`STADIUM_DATA`).
pub const STADIUM_DATA: [&str; 2] = [
    "studio/club/client/PreparedNumerics/Hanmadang",
    "studio/club/client/PreparedNumerics/Index.luau",
];
/// `STADIUM_NOTE`.
pub const STADIUM_NOTE: &str = " (skip if stadium-only: see the numerics README)";
/// `RUST_TOOLS_PREFIX`.
pub const RUST_TOOLS_PREFIX: &str = "tools/rs/";
/// `RUST_CHECK`.
pub const RUST_CHECK: &str = "tools/rs/check.sh";

/// The dashboard's tools (brief 63's server): a suite root ([`crate::discover::SUITE_ROOTS`]), so their tests are
/// suites, named by their full paths.
pub const DASH_TOOLS: &str = "tools/dash";

/// The process scripts: the tools that land a branch, hold suites and run them, and the machine pool's Python side.
/// A change to one runs its own tests ([`crate::process`]) and the smoke run, never the full suite or every suite its
/// closure reaches: a suite reads them to run, not for what it checks. The Rust ones' crates are in [`PROCESS_CRATES`].
pub const PROCESS_SCRIPTS: [&str; 6] = [
    "tools/land.sh",
    "tools/director/places.sh",
    "studio/gates/machine_lock.py",
    "studio/gates/hold.py",
    "tools/rs/bin/run_suites",
    "tools/rs/bin/which_suites",
];
/// The process tools' crates, under RUST_TOOLS_PREFIX: run_suites' and which_suites'.
/// RUST_CHECK tests them; a change to one also gets the smoke run.
pub const PROCESS_CRATES: [&str; 2] = ["tools/rs/suites/", "tools/rs/whichsuites/"];

/// The assignment that marks an sh suite as reading the whole repo: `READS=repo` in its own code (a comment doesn't
/// count). Every changed file then selects it, which a suite that checks every tracked file needs (the paths a script
/// names reach only studio, docs, plans and tools).
pub const WHOLE_REPO_VAR: &str = "READS";
/// The value of [`WHOLE_REPO_VAR`] that marks it.
pub const WHOLE_REPO_VALUE: &str = "repo";
/// The folder a whole-repo read names: the repo's top, which every path is under.
pub const REPO_TOP: &str = "";

/// The show data's generator (`SHOW_GENERATOR`).
pub const SHOW_GENERATOR: &str = "docs/detail-notes/45-precomputed-shows/tools/generate.py";
/// A numerics input `<path>#<part>` hashes part of its path's text (`NUMERICS_INPUT_PART`).
pub const NUMERICS_INPUT_PART: char = '#';

/// `SCOPE_ROOT_ALL`.
pub const SCOPE_ROOT_ALL: &str = "studio";
/// `LUAU_MODULE_SUFFIXES`.
pub const LUAU_MODULE_SUFFIXES: [&str; 5] = [".luau", ".client.luau", ".server.luau", ".lua", "/init.luau"];
/// The suffixes a relative require tries (`_relative_require`).
pub const RELATIVE_REQUIRE_SUFFIXES: [&str; 3] = [LUAU_EXT, ".lua", "/init.luau"];
/// What marks a glob over a whole tree in a placeholder path (`_add_path`).
pub const DEEP_GLOB: &str = "**";
/// A glob's any-run placeholder: in a literal's last component, alone among the placeholders, it reads the matching
/// files of that folder rather than the folder.
pub const GLOB_ANY: &str = "*";
/// The shell's `ls-files` call that reads the whole tree (`_scan_py`).
pub const LS_FILES: &str = "ls-files";

/// Whether `path` ends with any of `exts` (`str.endswith(tuple)`).
pub fn ends_with_any(path: &str, exts: &[&str]) -> bool {
    exts.iter().any(|e| path.ends_with(e))
}

/// Whether a suite is a Seoul suite (SEOUL_SUITES_PREFIX).
pub fn is_seoul_suite(name: &str) -> bool {
    name.starts_with(SEOUL_SUITES_PREFIX)
}

/// Whether `path` is shared test infrastructure.
pub fn is_full_suite_file(path: &str) -> bool {
    FULL_SUITE_FILES.contains(&path)
}

/// Whether `path` is one of Kit's files.
pub fn is_kit_file(path: &str) -> bool {
    KIT_FILES.contains(&path)
}

/// Whether `path` isn't walked for reads (`NOT_WALKED`): the shared runners, Kit's files, the
/// plan, and the process scripts, whose reads are the tools they drive (land.sh names the gate, the show generator and
/// whole folders), not the inputs of a suite that names or loads them.
pub fn is_not_walked(path: &str) -> bool {
    is_full_suite_file(path) || is_kit_file(path) || path == PLAN_FILE || PROCESS_SCRIPTS.contains(&path)
}

/// True for a path under DASH_TOOLS, whose own suites check it.
pub fn is_dash_tool(path: &str) -> bool {
    path.strip_prefix(DASH_TOOLS).is_some_and(|rest| rest.starts_with('/'))
}

/// True for a process script or a path in a process tool's crate.
pub fn is_process_script(path: &str) -> bool {
    PROCESS_SCRIPTS.contains(&path) || PROCESS_CRATES.iter().any(|c| path.starts_with(c))
}

/// True for a path under RUST_TOOLS_PREFIX, which RUST_CHECK checks instead of any suite (`is_rust_tool`).
pub fn is_rust_tool(path: &str) -> bool {
    path.starts_with(RUST_TOOLS_PREFIX)
}
