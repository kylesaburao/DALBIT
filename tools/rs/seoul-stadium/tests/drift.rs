//! Drift (brief 62 rule 2): the constants and rules ported from `seoul_stadium.py` against its text today, so a
//! Python change fails `cargo test` until the port follows. Dev-only: deleted with the Python at the switch.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

use std::path::Path;

use pysource::PySource;
use seoul_stadium::joints::{FULL_TURN, HALF_TURN};

#[test]
fn the_stadium_module_matches() {
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let src = PySource::load(&repo, "studio/context/seoul_stadium.py").unwrap();
    assert_eq!(src.number("FULL_TURN", &[]).unwrap(), FULL_TURN);
    assert_eq!(src.number("HALF_TURN", &[]).unwrap(), HALF_TURN);
    let t = src.text();
    assert!(t.contains("a = (deg + HALF_TURN) % FULL_TURN - HALF_TURN"));
    assert!(t.contains("return math.degrees(math.atan2(y, x)) % FULL_TURN"));
    assert!(t.contains("key, deg, _ = min(dims.GALLERIES, key=lambda g: abs(wrap(a - g[1])))"));
    assert!(t.contains("return [Joint(key, deg, at[key], records[at[key]]) for key, deg, _ in dims.GALLERIES]"));
}
