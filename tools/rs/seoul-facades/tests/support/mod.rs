//! Shared by the integration tests: the fixture and data paths, their formats' names, JSON reading, the ceiling's
//! run-length decoder, the spec's sha256, and the bound and helper the ports' parity tests compare a built piece to a
//! fixture's sample with ([`TOL`], [`assert_sample`]); [`parity`] holds a built tower to its fixture.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::path::{Path, PathBuf};

use serde_json::Value;
use sha2::{Digest, Sha256};

/// The committed fixtures: `<tower>.json` and `rooms.json`.
pub const FIXTURES: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures");
/// The data files cut from the spec.
pub const DATA: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/data");
/// The park's data (the spec's `var PARK = ...;`).
pub const PARK_FILE: &str = "park.json";
/// The ceiling's run-length data (the spec's `var CEIL = '...';`).
pub const CEIL_FILE: &str = "ceil.rle";
/// The site data: `{"sites": <the spec's var SITES>, "stadium": <its var STADIUM>}` (the towers' sites, the stadium's
/// envelope and landing pieces), each block as the harness's `spec-data.json` holds it.
pub const SITE_FILE: &str = "site.json";
/// The site data's blocks.
pub const SITE_SITES: &str = "sites";
/// The site data's stadium block.
pub const SITE_STADIUM: &str = "stadium";
/// The sha256 of the spec the data files were cut from, as `extract_spec_data` records it.
pub const SPEC_FILE: &str = "spec.sha256";
/// The lit-room grids' fixture (the harness's `rooms.json`).
pub const ROOMS_FILE: &str = "rooms.json";
/// A fixture's or an export's file extension.
pub const JSON_EXT: &str = "json";

pub mod parity;

/// A sampled record's fields in a tower fixture.
pub mod field {
    /// The fixture's spec sha256.
    pub const SPEC_SHA256: &str = "specSha256";
    /// The sampling step.
    pub const EVERY: &str = "every";
    /// The export's meta.
    pub const META: &str = "meta";
    /// The box records by material.
    pub const BOXES: &str = "boxes";
    /// The triangle records by material (`tris` in the export).
    pub const TRIS: &str = "tris";
    /// The blob records by material.
    pub const BLOBS: &str = "blobs";
    /// The ceiling painting (SKY GATE only).
    pub const CEILING: &str = "ceiling";
    /// A key's record count.
    pub const COUNT: &str = "count";
    /// A key's sampled records.
    pub const SAMPLES: &str = "samples";
    /// A record's index under its key.
    pub const INDEX: &str = "i";
    /// A box's matrix.
    pub const MATRIX: &str = "m";
    /// A blob's six values.
    pub const VALUES: &str = "v";
    /// A triangle's corners, normals and texture coordinates (the export's names).
    pub const POS: &str = "pos";
    /// A triangle's normals.
    pub const NOR: &str = "nor";
    /// A triangle's texture coordinates.
    pub const UV: &str = "uv";
    /// A record's source (boxes, triangles and blobs).
    pub const TAG: &str = "tag";
    /// A tag's builder.
    pub const BUILDER: &str = "builder";
    /// A tag's call site (html line).
    pub const SITE: &str = "site";
    /// A tag's helper.
    pub const HELPER: &str = "helper";
    /// The ceiling's tile rows.
    pub const ROWS: &str = "rows";
}

/// Half a step of the export's 4 decimals: a fixture's sampled float is within this of the exact value it rounds.
pub const EXPORT_HALF: f64 = 0.5e-4;
/// Floating-point slack on a rounding bound.
pub const SLACK: f64 = 1e-9;
/// The plan's tolerance on a record (its section 1: the export rounds to 4 decimals), which every parity test holds a
/// built piece's float to against a fixture's sampled record (boxes, triangles and blobs alike); it covers the
/// export's rounding, [`EXPORT_HALF`].
pub const TOL: f64 = 1e-4;

/// The largest difference between a fixture's sampled floats (a JSON array: a box's `m`, a triangle's `pos`, `nor` or
/// `uv`, a blob's `v`) and a built piece's; panics when their lengths differ.
pub fn sample_diff(sample: &Value, built: &[f64]) -> f64 {
    let want: Vec<f64> = sample
        .as_array()
        .unwrap_or_else(|| panic!("a sampled record is an array: {sample}"))
        .iter()
        .map(|v| v.as_f64().unwrap())
        .collect();
    assert_eq!(want.len(), built.len(), "the sample's and the piece's float counts");
    want.iter().zip(built).map(|(a, b)| (a - b).abs()).fold(0.0, f64::max)
}

/// Panics, naming `what`, when a built piece's floats are farther than [`TOL`] from a fixture's sample.
pub fn assert_sample(sample: &Value, built: &[f64], what: &str) {
    let d = sample_diff(sample, built);
    assert!(d <= TOL, "{what}: off by {d} (bound {TOL})");
}

/// The export's meta fields the fixture keeps.
pub mod meta {
    /// The tower's study key.
    pub const TOWER: &str = "tower";
    /// The tower's display name.
    pub const NAME: &str = "name";
    /// The tower's index in the build order.
    pub const ORDER_INDEX: &str = "orderIndex";
    /// The build order.
    pub const BUILD_ORDER: &str = "buildOrder";
    /// The seed the tower's build starts from.
    pub const SEED_START: &str = "seedStart";
    /// The seed it leaves.
    pub const SEED_END: &str = "seedEnd";
    /// Per-key record counts.
    pub const COUNTS: &str = "counts";
    /// The materials' looks.
    pub const MATERIALS: &str = "materials";
    /// The counts' triangle group (the records sit under `tris`).
    pub const TRIANGLES: &str = "triangles";
    /// The tower's site: its plan centre and turn.
    pub const SITE: &str = "site";
    /// A site's plan centre (`SITES`' `c`).
    pub const CENTRE: &str = "centre";
    /// A site's turn about +y in degrees (`SITES`' `yaw`).
    pub const YAW_DEGREES: &str = "yawDegrees";
    /// Where the collar meets the stadium (`stadiumBay`'s result).
    pub const COLLAR_BAY: &str = "collarBay";
    /// The junction seat, passage and doors (`collarSeat`'s record).
    pub const COLLAR_SEAT: &str = "collarSeat";
    /// NEEDLE's drum-side fin's foot (`null` on the other towers).
    pub const FIN_FOOT: &str = "finFoot";
    /// Every field kept.
    pub const KEPT: [&str; 12] = [
        TOWER,
        NAME,
        ORDER_INDEX,
        BUILD_ORDER,
        SEED_START,
        SEED_END,
        SITE,
        COLLAR_BAY,
        COLLAR_SEAT,
        FIN_FOOT,
        COUNTS,
        MATERIALS,
    ];
}

/// The spec's `SITES` fields (`data/site.json`'s `sites`, keyed by study tower).
pub mod sites {
    /// The plan centre.
    pub const CENTRE: &str = "c";
    /// The turn about +y, in degrees.
    pub const YAW: &str = "yaw";
}

/// The spec's `STADIUM` fields the tests read (`data/site.json`'s `stadium`).
pub mod stadium {
    /// The roof's deck heights, a square grid about the root.
    pub const GRID: &str = "grid";
    /// The grid's half width in steps: it has `2 * half + 1` samples a side.
    pub const HALF: &str = "half";
    /// The keyed per-tower tables: today's joint blocks, the rig's portal columns and the roof's spines.
    pub const PER_TOWER: [&str; 3] = ["joints", "columns", "spines"];
}

/// `rooms.json`'s fields.
pub mod rooms {
    /// Cells per side.
    pub const N: &str = "n";
    /// The seed the textures start from.
    pub const SEED_START: &str = "seedStart";
    /// The seed they leave.
    pub const SEED_AFTER: &str = "seedAfter";
    /// The three grids.
    pub const GRIDS: &str = "grids";
    /// A grid's tones.
    pub const TONES: &str = "tones";
    /// A grid's lit cells.
    pub const LIT: &str = "lit";
    /// A grid's cells with a blind.
    pub const BLINDED: &str = "blinded";
    /// A grid's random draws.
    pub const DRAWS: &str = "draws";
    /// A grid's rows.
    pub const ROWS: &str = "rows";
    /// An unlit cell.
    pub const UNLIT: char = '.';
    /// The first lit cell's letter.
    pub const FIRST: char = 'a';
    /// Letters per tone: no blind, then blinds of 2, 3 and 4 pixels.
    pub const SLOTS: u32 = 4;
    /// litTexture's draws per lit cell besides the cell's own: its tone and its blind test (a blind draws once more).
    pub const DRAWS_PER_LIT: u64 = 2;
}

/// The sha256 of `bytes` as lower-case hex.
pub fn sha256_hex(bytes: &[u8]) -> String {
    Sha256::digest(bytes).iter().map(|b| format!("{b:02x}")).collect()
}

/// `path` read as JSON.
pub fn read_json(path: &Path) -> Value {
    let text = std::fs::read_to_string(path).unwrap_or_else(|e| panic!("{}: {e}", path.display()));
    serde_json::from_str(&text).unwrap_or_else(|e| panic!("{}: {e}", path.display()))
}

/// The committed fixture of `tower` (a study key).
pub fn tower_fixture(tower: &str) -> PathBuf {
    Path::new(FIXTURES).join(tower).with_extension(JSON_EXT)
}

/// The ceiling's characters: a count then a palette letter (`a` to `m`) or `.` for the paper (`ceilingArt`'s pattern
/// `(\d+)([a-m.])`); the export's rows write the letter as given.
pub fn decode_ceiling(rle: &str, width: usize) -> Vec<String> {
    let mut tiles = String::new();
    let mut count = String::new();
    for ch in rle.chars() {
        if ch.is_ascii_digit() {
            count.push(ch);
        } else {
            let n: usize = count
                .parse()
                .unwrap_or_else(|_| panic!("a run without a count before {ch:?}"));
            tiles.extend(std::iter::repeat_n(ch, n));
            count.clear();
        }
    }
    assert!(count.is_empty(), "a count with no letter at the end");
    assert_eq!(tiles.len() % width, 0, "the tiles fill whole rows");
    tiles
        .as_bytes()
        .chunks(width)
        .map(|row| String::from_utf8(row.to_vec()).unwrap())
        .collect()
}
