//! The data map, the one home of the test programs a data-only change runs: from each non-code file in a crate's
//! [`DATA_DIRS`] (and each page source outside the workspace a data file is made from) to the crate's test programs
//! that read it, or [`Readers::Crate`] when too many do to name.
//!
//! - A data file's programs are those that reach the module that embeds or reads it (`include_str!` or a file read in
//!   `src`, or a read in `tests/`), directly or through `run`, `page` or `game::elements`.
//! - An oracle script is read by no test: it writes a committed fixture under the crate's `tests/`, a change to which
//!   is code and tests the crate. Its programs are those that check that output against the crate, which its header
//!   names.
//! - A page source outside the workspace (a path from the workspace root, starting `..`) is read by no test either: its
//!   programs are those that check the data made from it names the accepted page.
//! - [`Entry::towers`] marks the data the towers bake embeds (`seoul-facades`' `build.rs` hashes every `data/` file
//!   into its code fingerprint, so a change to one reruns the whole bake): such a change also runs [`TOWERS_RUN`] once,
//!   the check `studio/context/tests/seoul_towers_check.sh` runs. That check is the honest reader for what reaches the
//!   data only through the full run's pages; the full-run programs that assert on the run's output are mapped too.

/// The folders in a crate whose non-code files the map holds.
pub const DATA_DIRS: [&str; 2] = ["data", "oracle"];
/// Ends a Rust source's name: never data.
pub const CODE_EXT: &str = ".rs";
/// Starts a map path that lies outside the workspace (relative to its root).
pub const OUTSIDE: &str = "../";
/// `cargo run`'s arguments for the towers check: seoul-facades' `towers` binary's `--check`, built in release as the
/// suite builds it.
pub const TOWERS_RUN: [&str; 8] = ["--release", "-q", "-p", FACADES, "--bin", "towers", "--", "--check"];

/// The crate whose data the towers bake embeds.
const FACADES: &str = "seoul-facades";
const CORE: &str = "seoul-core";
const PRODUCTION: &str = "seoul-production";
const ROOF: &str = "seoul-roof";
const ROOFSHELL: &str = "seoul-roofshell";
const TOWERKIT: &str = "seoul-towerkit";
const TOWERS: &str = "seoul-towers";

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
    /// Whether a change to it also runs [`TOWERS_RUN`].
    pub towers: bool,
}

const fn programs(path: &'static str, krate: &'static str, names: &'static [&'static str]) -> Entry {
    Entry {
        path,
        krate,
        readers: Readers::Programs(names),
        towers: false,
    }
}

const fn whole(path: &'static str, krate: &'static str, towers: bool) -> Entry {
    Entry {
        path,
        krate,
        readers: Readers::Crate,
        towers,
    }
}

/// Every mapped file (the module doc says how each list is found).
pub const MAP: &[Entry] = &[
    // seoul-facades' data, embedded by its modules and hashed into its code fingerprint.
    Entry {
        towers: true,
        ..programs("seoul-facades/data/skycar_pieces.json", FACADES, SKYCAR_READERS)
    },
    // The study's data (`study::park`, `study::site`, `study::ceiling`) and the spec's sha256 are read by most of the
    // crate's programs, through `tests/support` as well as `src`.
    whole("seoul-facades/data/park.json", FACADES, true),
    whole("seoul-facades/data/site.json", FACADES, true),
    whole("seoul-facades/data/ceil.rle", FACADES, true),
    whole("seoul-facades/data/spec.sha256", FACADES, true),
    // The tables `game::junction`, `game::hall`, `game::ground::places` and `ground::interface` embed, each reached by
    // the junction, hall, ground and interface programs and the full run: not yet narrowed.
    whole("seoul-facades/data/junction_pieces.json", FACADES, true),
    whole("seoul-facades/data/hall_pieces.json", FACADES, true),
    whole("seoul-facades/data/heads.json", FACADES, true),
    whole("seoul-facades/data/interface_rows.json", FACADES, true),
    // seoul-facades' oracle: the node harness and its parts write the tower fixtures most programs read.
    whole("seoul-facades/oracle/harness.js", FACADES, false),
    whole("seoul-facades/oracle/recorder.js", FACADES, false),
    whole("seoul-facades/oracle/tris.js", FACADES, false),
    whole("seoul-facades/oracle/rooms.js", FACADES, false),
    whole("seoul-facades/oracle/export.js", FACADES, false),
    whole("seoul-facades/oracle/geom.js", FACADES, false),
    whole("seoul-facades/oracle/README.md", FACADES, false),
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
    // The accepted bays page, which `oracle/skycar_bays.js` makes `data/skycar_pieces.json` from.
    programs("../../docs/detail-notes/68/bays/bays.js", FACADES, SKYCAR_PAGE),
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

/// The entry for `path` (from the workspace root), if mapped.
pub fn entry(path: &str) -> Option<&'static Entry> {
    MAP.iter().find(|entry| entry.path == path)
}

/// The mapped paths outside the workspace, from its root.
pub fn outside_sources() -> impl Iterator<Item = &'static str> {
    MAP.iter()
        .map(|entry| entry.path)
        .filter(|path| path.starts_with(OUTSIDE))
}
