//! FAIL, LOW, VIOLATION, UNREACHABLE and raise parity on mutated plans: each mutation is applied to the frozen Python
//! (`tests/mutations/NAME.mut`, Python statements run after `build()` by the harness `tests/mutations/wrapper.txt`) and
//! mirrored here as the same edit to the Rust registry and report inputs, and every line of `plan render`'s checks and
//! `plan approaches` is compared with what the Python printed (`NAME.checks.out`, `NAME.approaches.out`).
//!
//! # The seam
//!
//! The plan's constants are compiled in, so a mutated `render_plan.py` can't be read. A mutation is an edit of what the
//! reports read:
//! - registry rows (`OBST`, `SECTORS`, `TARGETS`): the Python calls `reg`, `reg_sector` and `target` in `build()`'s
//!   wrapper, this file calls [`Registry::reg_kind`], [`Registry::reg_sector_kind`] and [`Registry::target`];
//! - the module globals the corona, overhead and door-plate reports read, and Kit's `CallDistance`: the Python rebinds
//!   them, this file edits [`Inputs`] (`checks::run_with`).
//!
//! A mutation's Python and Rust bodies are written as the same expressions (`PORTAL_X1 - 8` on both sides), so an int
//! or a float keeps its type into the printed text.
//!
//! # Recapturing the fixtures
//!
//! From the repository's top: `sh tools/rs/plan/tests/mutations/capture.sh` (its header says what it does and needs:
//! Python 3.15, about five minutes; names after the scratch folder recapture only those mutations). It first checks that the wrapper reproduces `fixtures/checks.out` and
//! `fixtures/approaches.out`. A mutation's `# render only` first line skips the survey. The survey's first line names
//! the plan file, which every fixture holds as `<plan file>`.
//!
//! Run: `cargo test -p plan --test mutations` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::panic::{AssertUnwindSafe, catch_unwind};

use plan::approaches::{DEFAULT_LABEL, plan_path, survey};
use plan::build::floors;
use plan::checks::Inputs;
use plan::checks::kit::Kit;
use plan::checks::run_with;
use plan::consts::{
    _OVERHEAD, ARRIVAL_LOWER, CART_RECT, CLEAR_AISLE, CLUB_CHAIR_GAP, CLUB_COL_RING_R, CLUB_COL_RINGS, COL_R, COLS,
    CORONA, FACE_N, GAME_REACH, GAME_TABLE, HWA_DOWN_WALK, INT_WALL, INT_X, LOWER_WALL, NORTH_DOOR_PLATES, PARTITION_Y,
    PLATE, PORTAL_X1, TELESCOPES, UMBRA_DOOR_LEAF, WINE_WALL,
};
use plan::draw::eclipse::halo_point;
use plan::num::{Float, Int, Num};
use plan::registry::{Group, Kind, Level, Registry};

/// What stands for the plan file's path on the survey's first line.
const PATH_HOLE: &str = "<plan file>";

/// The registry and the report inputs a mutation edits.
struct Plan {
    /// The registries `build()` filled.
    reg: Registry,
    /// The globals the reports read.
    inputs: Inputs,
}

/// A fresh, unmutated plan.
fn plan() -> Plan {
    Plan {
        reg: floors().registry,
        inputs: Inputs::of_consts(Kit::of_this_checkout()),
    }
}

/// `text` with the parenthesised path on its first line replaced by [`PATH_HOLE`].
fn path_held(text: &str) -> String {
    let (first, rest) = text.split_once('\n').unwrap();
    let open = first.rfind('(').unwrap();
    format!("{}({PATH_HOLE})\n{rest}", &first[..open])
}

/// The checks' text: what `render_plan.py OUT.svg` prints after its `WxH` line, up to a raise when a report panics.
/// The second item is the panic's message.
fn checks(p: &Plan) -> (String, Option<String>) {
    let mut out = Vec::new();
    let result = catch_unwind(AssertUnwindSafe(|| run_with(&p.reg, &p.inputs, &mut out)));
    let text = String::from_utf8(out).unwrap();
    match result {
        Ok(io) => {
            io.unwrap();
            (text, None)
        }
        Err(payload) => {
            let msg = payload
                .downcast_ref::<String>()
                .cloned()
                .or_else(|| payload.downcast_ref::<&str>().map(|s| (*s).to_owned()))
                .unwrap_or_default();
            (text, Some(msg))
        }
    }
}

/// The oracle's checks lines: its stdout without the sheet's `WxH` first line.
fn after_size_line(oracle: &str) -> &str {
    oracle.split_once('\n').unwrap().1
}

/// Asserts the Rust checks equal the Python's lines, and that the fixture shows what the mutation is meant to
/// produce (`marks`: each text must be in it), so a fixture captured from a clean run can't pass.
fn assert_checks(p: &Plan, oracle: &str, marks: &[&str]) {
    for mark in marks {
        assert!(oracle.contains(mark), "the fixture has no {mark:?} line");
    }
    let (got, raised) = checks(p);
    assert_eq!(raised, None, "a report panicked");
    assert_eq!(got, after_size_line(oracle));
}

/// Asserts the Rust survey equals the Python's text.
fn assert_survey(p: &Plan, oracle: &str, marks: &[&str]) {
    for mark in marks {
        assert!(oracle.contains(mark), "the fixture has no {mark:?} line");
    }
    let got = path_held(&survey(&p.reg, DEFAULT_LABEL, &plan_path()));
    let want = path_held(oracle);
    for (i, (a, b)) in got.lines().zip(want.lines()).enumerate() {
        assert_eq!(a, b, "survey line {} differs", i + 1);
    }
    assert_eq!(got.lines().count(), want.lines().count(), "survey line counts differ");
    assert_eq!(got, want);
}

/// Defines a test per mutation: its Rust mirror `apply`, its checks fixture and the marks it must show, and, unless the
/// mutation is render only, its survey fixture and the marks that must show in it. A mark is text that must be in the
/// fixture, so a fixture captured from a clean run can't pass.
macro_rules! mutation {
    (
        $test:ident, $apply:ident, $name:literal, marks = [$($mark:literal),* $(,)?]
        $(, survey_marks = [$($smark:literal),* $(,)?])?
    ) => {
        #[test]
        fn $test() {
            let mut p = plan();
            $apply(&mut p);
            let checks_oracle = include_str!(concat!("mutations/", $name, ".checks.out"));
            assert_checks(&p, checks_oracle, &[$($mark),*]);
            $(
                let survey_oracle = include_str!(concat!("mutations/", $name, ".approaches.out"));
                assert_survey(&p, survey_oracle, &[$($smark),*]);
            )?
        }
    };
}

// ---- the mirrors of the .mut files ----

/// `reg(level, name, x0, y0, x1, y1)`: an item.
fn item(p: &mut Plan, level: Level, name: &str, r: [Num; 4]) {
    p.reg.reg(level, name, r);
}

/// sealed_portal.mut
fn sealed_portal(p: &mut Plan) {
    p.reg.reg_kind(
        Level::Main,
        "sealed portal",
        [PORTAL_X1 - 8, Int(0), PORTAL_X1 - 6, PLATE],
        Kind::Solid,
    );
}

/// pinched_portal.mut
fn pinched_portal(p: &mut Plan) {
    p.reg.reg_kind(
        Level::Main,
        "pinched portal south",
        [PORTAL_X1 - 8, Int(0), PORTAL_X1 - 6, Int(108)],
        Kind::Solid,
    );
    p.reg.reg_kind(
        Level::Main,
        "pinched portal north",
        [PORTAL_X1 - 8, Int(115), PORTAL_X1 - 6, PLATE],
        Kind::Solid,
    );
}

/// bar_lounge_old_row.mut
fn bar_lounge_old_row(p: &mut Plan) {
    for (tx, ty) in [(108, 60), (130, 60), (108, 82), (130, 82), (118, 154)] {
        let (tx, ty) = (Int(tx), Int(ty));
        item(
            p,
            Level::Lower,
            "bar lounge group",
            [tx - 6.8, ty - 6.8, tx + 6.8, ty + 6.8],
        );
        let pts = [[tx, ty + 9.8], [tx, ty - 9.8], [tx + 9.8, ty], [tx - 9.8, ty]];
        let group = Group::of("mutate").with("tx", tx).with("ty", ty);
        p.reg.target(Level::Lower, "bar lounge group", &pts, group);
    }
}

/// bar_lounge_seat_row.mut
fn bar_lounge_seat_row(p: &mut Plan) {
    let (seat_half, low_half) = (Float(1.3), Int(3));
    let seat_off = low_half + CLUB_CHAIR_GAP + seat_half;
    for (tx, ty) in [(108, 60), (130, 60), (108, 82), (130, 82), (118, 156)] {
        let (tx, ty) = (Int(tx), Int(ty));
        let e = seat_off + seat_half;
        item(p, Level::Lower, "bar lounge group", [tx - e, ty - e, tx + e, ty + e]);
        let r = e + CLEAR_AISLE / 2;
        for pt in [[tx, ty + r], [tx, ty - r], [tx + r, ty], [tx - r, ty]] {
            let group = Group::of("mutate").with("tx", tx).with("ty", ty);
            p.reg.target(Level::Lower, "bar lounge seat", &[pt], group);
        }
    }
}

/// column_violation.mut
fn column_violation(p: &mut Plan) {
    let [ax, ay] = COLS[0];
    item(
        p,
        Level::Main,
        "mutant crate",
        [ax + COL_R + 1, ay - 2, ax + COL_R + 4, ay + 2],
    );
    let [bx, by] = COLS[4];
    p.reg.reg_kind(
        Level::Main,
        "mutant alcove",
        [bx - COL_R - 2, by - COL_R - 3, bx + COL_R + 5, by + COL_R + 2],
        Kind::Room,
    );
    let [cx, cy] = COLS[2];
    p.reg.reg_sector(
        Level::Lower,
        "mutant arc",
        [cx + COL_R + 2, cy, Int(0), Int(3), Int(0), Int(360)],
    );
    let [rx, ry] = CLUB_COL_RINGS[0];
    item(
        p,
        Level::Lower,
        "mutant stool",
        [rx + *CLUB_COL_RING_R + 1, ry - 1, rx + *CLUB_COL_RING_R + 3, ry + 1],
    );
    p.reg.reg_sector(
        Level::Lower,
        "mutant ring disc",
        [rx, ry - *CLUB_COL_RING_R - 2, Int(0), Float(1.5), Int(0), Int(360)],
    );
}

/// The first point of the first main-floor target of that name (`[t for t in TARGETS if ...][0][2][0]`).
fn main_target(p: &Plan, name: &str) -> [Num; 2] {
    p.reg
        .targets
        .iter()
        .find(|t| t.level == Level::Main && t.name == name)
        .unwrap()
        .points[0]
}

/// extras_low.mut
fn extras_low(p: &mut Plan) {
    let stair = main_target(p, "stair top");
    item(
        p,
        Level::Main,
        "waiting lounge",
        [stair[0] + 2, stair[1] + 1, stair[0] + 4, stair[1] + 3],
    );
    let host = main_target(p, "host desk");
    item(
        p,
        Level::Main,
        "meat display fridge",
        [host[0] - 1, host[1] + 3, host[0] + 1, host[1] + 5],
    );
    item(
        p,
        Level::Main,
        "mutant planter",
        [WINE_WALL[2] + 1, WINE_WALL[1] + 2, WINE_WALL[2] + 3, WINE_WALL[1] + 4],
    );
    let [gx, gy] = *GAME_TABLE;
    item(
        p,
        Level::Main,
        "cabana",
        [gx - *GAME_REACH - 1, gy - 2, gx - *GAME_REACH + 1, gy + 2],
    );
    item(
        p,
        Level::Main,
        "terrace grill",
        [gx - *GAME_REACH - 4, gy - 1, gx - *GAME_REACH - 2, gy + 1],
    );
    item(
        p,
        Level::Main,
        "loungers",
        [
            TELESCOPES[0][0] + 2,
            TELESCOPES[0][1],
            TELESCOPES[0][0] + 5,
            TELESCOPES[0][1] + 3,
        ],
    );
    item(
        p,
        Level::Main,
        "bench",
        [CART_RECT[0] - 3, CART_RECT[1], CART_RECT[0] - 1, CART_RECT[3]],
    );
}

/// umbra_spine.mut
fn umbra_spine(p: &mut Plan) {
    let w = INT_X + INT_WALL;
    item(
        p,
        Level::Lower,
        "mutant cabinet",
        [w + 5, UMBRA_DOOR_LEAF[3], w + 9, PARTITION_Y],
    );
}

/// corona_array.mut
fn corona_array(p: &mut Plan) {
    p.inputs.club_arrays.push(halo_point(&CORONA, Int(30)));
    p.inputs.club_arrays.push([CORONA[0] + CORONA[2] + 1, CORONA[1]]);
}

/// overhead_pieces.mut
fn overhead_pieces(p: &mut Plan) {
    let lists = &mut p.inputs.overhead;
    lists
        .exit_signs
        .push([HWA_DOWN_WALK[0][0] + 1, HWA_DOWN_WALK[0][1], FACE_N]);
    lists.ceiling_services.push([LOWER_WALL[1] + 0.5, Int(30)]);
    lists.ceiling_services.push([_OVERHEAD[0][0] + 1, _OVERHEAD[0][1]]);
    lists.room_downlights.push([_OVERHEAD[1][0], _OVERHEAD[1][1] + 0.5]);
}

/// wrap_gap.mut
fn wrap_gap(p: &mut Plan) {
    let rect = p
        .reg
        .obst
        .iter()
        .find(|o| o.level == Level::Lower && o.name.starts_with("column wrap"))
        .unwrap()
        .rect;
    item(
        p,
        Level::Lower,
        "mutant stool",
        [rect[2] + 1, rect[1], rect[2] + 3, rect[1] + 2],
    );
    let arc = p
        .reg
        .sectors
        .iter()
        .find(|s| s.level == Level::Lower && s.name.starts_with("column wrap"))
        .unwrap()
        .sector;
    p.reg.reg_sector(
        Level::Lower,
        "mutant disc",
        [arc[0] + arc[3] + 1, arc[1], Int(0), Float(1.5), Int(0), Int(360)],
    );
}

/// door_plate.mut
fn door_plate(p: &mut Plan) {
    let plate = NORTH_DOOR_PLATES[0][0];
    item(
        p,
        Level::Lower,
        "mutant trolley",
        [plate[0], plate[1] - 4, plate[2], plate[1] - 2],
    );
    p.inputs
        .coat_racks
        .push([plate[0] + 0.5, plate[3] + 1, plate[2] - 0.5, plate[3] + 2]);
}

/// kit_reach.mut
fn kit_reach(p: &mut Plan) {
    p.inputs.kit = Kit::from_text("Lifts = {\n\tCallDistance = 40,\n}\n");
}

/// stair_squeeze.mut
fn stair_squeeze(p: &mut Plan) {
    let stair = main_target(p, "stair top");
    item(
        p,
        Level::Main,
        "mutant stair guard",
        [stair[0] - 6, stair[1] - 1, stair[0] - 4, stair[1] + 1],
    );
    item(
        p,
        Level::Lower,
        "mutant pier",
        [
            ARRIVAL_LOWER[0] + 3.5,
            ARRIVAL_LOWER[1] - 1,
            ARRIVAL_LOWER[0] + 5,
            ARRIVAL_LOWER[1] + 1,
        ],
    );
}

/// missing_target.mut
fn missing_target(p: &mut Plan) {
    p.reg.targets.retain(|t| t.name != "stair top");
}

mutation!(
    the_sealed_portal,
    sealed_portal,
    "sealed_portal",
    marks = ["UNREACHABLE at width 6: east wing table"],
    survey_marks = ["main east wing table [east wing] @4: target (217.3, 39)"]
);
mutation!(
    the_pinched_portal,
    pinched_portal,
    "pinched_portal",
    marks = ["UNREACHABLE at width 12: east wing (through the sliding opening)"],
    survey_marks = ["main telescope [portal] @4"]
);
mutation!(
    the_old_bar_lounge_row,
    bar_lounge_old_row,
    "bar_lounge_old_row",
    marks = ["UNREACHABLE at width 6: bar lounge group"],
    survey_marks = ["lower bar lounge booth (in its opening) [HWA lower] @4: target (116.5, 63.0)"]
);
mutation!(
    the_bar_lounge_seat_row,
    bar_lounge_seat_row,
    "bar_lounge_seat_row",
    marks = ["UNREACHABLE at width 6: bar lounge seat"],
    survey_marks = ["lower bar lounge seat"]
);
mutation!(
    a_squeezed_stair,
    stair_squeeze,
    "stair_squeeze",
    marks = [],
    survey_marks = [
        "at width 10: NOT reached",
        "does NOT fit",
        "; its narrowest point (54, 100): mutant stair guard"
    ]
);
mutation!(
    a_footprint_against_a_column,
    column_violation,
    "column_violation",
    marks = [
        "VIOLATION   1.0  main   mutant crate ↔ column A1",
        "VIOLATION   2.0  main   mutant alcove ↔ column C2",
        "↔ ring C2"
    ],
    survey_marks = []
);
mutation!(
    the_extras_pairs_under_their_needs,
    extras_low,
    "extras_low",
    marks = ["LOW   0.0 (need  6)  game table ↔ cabanas"],
    survey_marks = []
);
mutation!(
    a_cabinet_in_umbra_s_spine,
    umbra_spine,
    "umbra_spine",
    marks = ["UMBRA spine (min 12): LOW"],
    survey_marks = []
);
mutation!(
    a_line_array_on_the_corona,
    corona_array,
    "corona_array",
    marks = ["VIOLATION  0.00  line array 5"],
    survey_marks = []
);
mutation!(
    overhead_pieces_too_close,
    overhead_pieces,
    "overhead_pieces",
    marks = ["VIOLATION  0.00  ceiling service", "VIOLATION  1.00  exit sign"],
    survey_marks = []
);
mutation!(
    furniture_against_a_column_wrap,
    wrap_gap,
    "wrap_gap",
    marks = ["VIOLATION  1.00  mutant disc ↔ column wrap ledge"],
    survey_marks = []
);
mutation!(
    a_blocked_door_plate,
    door_plate,
    "door_plate",
    marks = ["coat rack OVERLAPS, way in front 2.00"],
    survey_marks = []
);
mutation!(
    a_far_call_prompt,
    kit_reach,
    "kit_reach",
    marks = ["LOW main  20.35 (need 40)"],
    survey_marks = []
);

/// The stair-top target gone: the extras report raises `KeyError`, after the lines it had printed. The survey is not
/// run for it (a dropped `TARGETS` row misaligns the Python survey's per-target context).
#[test]
fn a_missing_target_is_a_raise() {
    let mut p = plan();
    missing_target(&mut p);
    let oracle = include_str!("mutations/missing_target.checks.out");
    let (got, raised) = checks(&p);
    let raised = raised.expect("the extras report should panic");
    assert!(raised.contains("KeyError"), "{raised}");
    assert_eq!(got, after_size_line(oracle));
}
