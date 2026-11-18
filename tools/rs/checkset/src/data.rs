//! The data map, the one home of the test programs a data-only change runs: from each non-code file in a crate's
//! [`DATA_DIRS`] (and each page source outside the workspace a data file is made from, [`OUTSIDE_FILE`]) to the crate's
//! test programs that read it, or [`Readers::Crate`] when too many do to name.
//!
//! - A data file's programs are those that reach the module that embeds or reads it (`include_str!` or a file read in
//!   `src`, or a read in `tests/`), directly or through `run`, `page` or `game::elements`.
//! - An oracle script is read by no test: it writes a committed fixture under the crate's `tests/`, a change to which
//!   is code and tests the crate. Its programs are those that check that output against the crate, which its header
//!   names.
//! - A page source outside the workspace is one line of [`OUTSIDE_FILE`] (`outside.txt` beside the manifest, a path from
//!   the repository's top per line), the one home of those paths: `tools/land.sh` reads it too, to know a range has
//!   something for `check.sh`. Its entry ([`entry`] of [`TOP`] and the path, git's pathspec from the top) takes its
//!   readers from [`OUTSIDE_READERS`], in the file's order: the programs that check the data made from it against the
//!   page. A stamp of the tools/rs tree proves none of these sources, so `tools/land.sh` never skips check.sh for a
//!   range that changes one.
//! - The pages a data file reaches only through the full run are checked by the `context/tests/seoul_towers_check.sh`
//!   suite (`towers --check`), which `which_suites` selects for any change to `seoul-facades` (its `build.rs` hashes
//!   every `data/` file into the crate's code fingerprint) and `tools/land.sh` runs once per landing, so the map leaves
//!   that check out; the full-run programs that assert on the run's output are mapped.

/// The folders in a crate whose non-code files the map holds.
pub const DATA_DIRS: [&str; 2] = ["data", "oracle"];
/// Ends a Rust source's name: never data.
pub const CODE_EXT: &str = ".rs";
/// The page sources outside the workspace, one path from the repository's top per line.
pub const OUTSIDE_FILE: &str = include_str!("../outside.txt");
/// Starts a changed path that is an [`OUTSIDE_FILE`] line: git's pathspec magic for a path from the repository's top.
pub const TOP: &str = ":/";
/// The crates whose files the map holds.
const FACADES: &str = "seoul-facades";
const CORE: &str = "seoul-core";
const PRODUCTION: &str = "seoul-production";
const ROOF: &str = "seoul-roof";
const ROOFSHELL: &str = "seoul-roofshell";
const TOWERKIT: &str = "seoul-towerkit";
const TOWERS: &str = "seoul-towers";
const PLAN: &str = "plan";
/// The program that holds the constants the Python readers take from the frozen `render_plan.py` equal to the plan
/// crate's.
const PLAN_FROZEN_READERS: &[&str] = &["frozen_readers"];
/// The program that compares `plan export` with the committed `Plan.luau` and the sheet.
const PLAN_PARITY: &[&str] = &["parity"];

/// The programs that read `data/skycar_pieces.json` (`game::skycar::table`, through `park_gate`, `build::bays`,
/// `build::seats` and the table itself): the skycar tests that call them, `game_garden_fit` (`park_gate`), and the
/// full run's `game_trim` and `run_pages` (`run` builds every bay). `game_skycar_hall` reads only `hall_cut`, which
/// doesn't read the table.
const SKYCAR_READERS: &[&str] = &[
    "game_garden_fit",
    "game_skycar",
    "game_skycar_clearance",
    "game_skycar_park",
    "game_skycar_park_walk",
    "game_skycar_table",
    "game_trim",
    "run_pages",
];
/// The program that checks the sky car table names the accepted page and its totals (`oracle/skycar_bays.js` makes the
/// table from the page and prints them).
const SKYCAR_PAGE: &[&str] = &["game_skycar_table"];

/// Who reads a mapped file.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Readers {
    /// These test programs of the entry's crate (`tests/<name>.rs`).
    Programs(&'static [&'static str]),
    /// Too many of the crate's programs to name (shared study data, the harness fixtures most tests read): a change
    /// tests the crate.
    Crate,
}

/// One mapped file.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Entry {
    /// Its path from the workspace root.
    pub path: &'static str,
    /// The crate whose programs read it.
    pub krate: &'static str,
    /// Who reads it.
    pub readers: Readers,
}

/// An entry whose programs are `names`.
const fn programs(path: &'static str, krate: &'static str, names: &'static [&'static str]) -> Entry {
    Entry {
        path,
        krate,
        readers: Readers::Programs(names),
    }
}

/// An entry that tests its crate.
const fn whole(path: &'static str, krate: &'static str) -> Entry {
    Entry {
        path,
        krate,
        readers: Readers::Crate,
    }
}

/// Every mapped file (the module doc says how each list is found).
pub const MAP: &[Entry] = &[
    // seoul-facades' data, embedded by its modules and hashed into its code fingerprint.
    programs("seoul-facades/data/skycar_pieces.json", FACADES, SKYCAR_READERS),
    // The study's data (`study::park`, `study::site`, `study::ceiling`) and the spec's sha256 are read by most of the
    // crate's programs, through `tests/support` as well as `src`.
    whole("seoul-facades/data/park.json", FACADES),
    whole("seoul-facades/data/site.json", FACADES),
    whole("seoul-facades/data/ceil.rle", FACADES),
    whole("seoul-facades/data/spec.sha256", FACADES),
    // The tables `game::junction`, `game::hall`, `game::ground::places` and `ground::interface` embed, each reached by
    // the junction, hall, ground and interface programs and the full run: tested whole.
    whole("seoul-facades/data/junction_pieces.json", FACADES),
    whole("seoul-facades/data/hall_pieces.json", FACADES),
    whole("seoul-facades/data/heads.json", FACADES),
    whole("seoul-facades/data/interface_rows.json", FACADES),
    // seoul-facades' oracle: the node harness and its parts write the tower fixtures most programs read.
    whole("seoul-facades/oracle/harness.js", FACADES),
    whole("seoul-facades/oracle/recorder.js", FACADES),
    whole("seoul-facades/oracle/tris.js", FACADES),
    whole("seoul-facades/oracle/rooms.js", FACADES),
    whole("seoul-facades/oracle/export.js", FACADES),
    whole("seoul-facades/oracle/geom.js", FACADES),
    whole("seoul-facades/oracle/README.md", FACADES),
    programs(
        "seoul-facades/oracle/kernel_ref.js",
        FACADES,
        &["kernel_poly", "kernel_ref"],
    ),
    programs(
        "seoul-facades/oracle/prims_ref.js",
        FACADES,
        &["prims_ref", "prims_site"],
    ),
    programs("seoul-facades/oracle/rooms_ref.js", FACADES, &["rooms_faces"]),
    programs("seoul-facades/oracle/skycar_bays.js", FACADES, SKYCAR_PAGE),
    // The Python oracles: each dump's own crate's oracle program. Other crates' tests that read a committed dump read
    // its fixture under `tests/`, never the script.
    programs("seoul-core/oracle/dump_finishes.py", CORE, &["finishes_oracle"]),
    programs("seoul-core/oracle/dump_seat_datum.py", CORE, &["datum"]),
    programs("seoul-production/oracle/dump_rig_envelopes.py", PRODUCTION, &["oracle"]),
    programs("seoul-roof/oracle/dump_edges.py", ROOF, &["edges_oracle"]),
    programs("seoul-roof/oracle/dump_joint.py", ROOF, &["joint_oracle"]),
    programs("seoul-roof/oracle/sample_joint.py", ROOF, &["joint_oracle"]),
    programs("seoul-roof/oracle/dump_lattice.py", ROOF, &["lattice_oracle"]),
    programs("seoul-roof/oracle/dump_p11.py", ROOF, &["p11_oracle"]),
    programs("seoul-roof/oracle/dump_primaries.py", ROOF, &["primaries_oracle"]),
    programs("seoul-roof/oracle/dump_ribframes.py", ROOF, &["ribframes_oracle"]),
    programs("seoul-roof/oracle/sample_ribframes.py", ROOF, &["ribframes_oracle"]),
    programs("seoul-roof/oracle/dump_ribparts.py", ROOF, &["ribparts_oracle"]),
    programs("seoul-roof/oracle/sample_ribparts.py", ROOF, &["ribparts_oracle"]),
    programs("seoul-roof/oracle/dump_spines.py", ROOF, &["spines_oracle"]),
    programs("seoul-roofshell/oracle/dump_shell.py", ROOFSHELL, &["oracle"]),
    programs("seoul-roofshell/oracle/sample_shell.py", ROOFSHELL, &["oracle"]),
    programs("seoul-towerkit/oracle/dump_face_query.py", TOWERKIT, &["oracle"]),
    programs("seoul-towerkit/oracle/sample_face_query.py", TOWERKIT, &["oracle"]),
    programs("seoul-towers/oracle/dump_form_joints.py", TOWERS, &["oracle"]),
];

/// Each [`OUTSIDE_FILE`] line's crate and programs, in the file's order.
pub const OUTSIDE_READERS: &[(&str, &[&str])] = &[
    // The accepted bays page, which `oracle/skycar_bays.js` makes `data/skycar_pieces.json` from.
    (FACADES, SKYCAR_PAGE),
    // The plan's frozen Python source, whose constants `plan/tests/frozen_readers.rs` holds equal to the crate's.
    (PLAN, PLAN_FROZEN_READERS),
    // The committed Plan.luau and the sheet, which `plan/tests/parity.rs` compares `plan export` against.
    (PLAN, PLAN_PARITY),
    (PLAN, PLAN_PARITY),
];
const _: () = assert!(
    lines(OUTSIDE_FILE) == OUTSIDE_READERS.len(),
    "outside.txt and OUTSIDE_READERS differ in length"
);

/// The number of lines in `text`, each ended by a newline.
const fn lines(text: &str) -> usize {
    let bytes = text.as_bytes();
    let (mut at, mut count) = (0, 0);
    while at < bytes.len() {
        if bytes[at] == b'\n' {
            count += 1;
        }
        at += 1;
    }
    count
}

/// The entry for `path` (from the workspace root, or [`TOP`] and an [`OUTSIDE_FILE`] line), if mapped.
pub fn entry(path: &str) -> Option<Entry> {
    if let Some(top) = path.strip_prefix(TOP) {
        return outside_sources()
            .zip(OUTSIDE_READERS)
            .find(|(source, _)| *source == top)
            .map(|(source, (krate, names))| Entry {
                path: source,
                krate,
                readers: Readers::Programs(names),
            });
    }
    MAP.iter().find(|entry| entry.path == path).copied()
}

/// The [`OUTSIDE_FILE`] lines, each a path from the repository's top.
pub fn outside_sources() -> impl Iterator<Item = &'static str> {
    OUTSIDE_FILE.lines()
}
