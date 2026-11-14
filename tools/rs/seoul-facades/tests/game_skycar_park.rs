//! The park's guard under the sky car's gate (`game::skycar::park_gate`, `game::park::guards::gate_split`, brief 68;
//! skygate-sky's terms): the gate follows BAYS; the gated guard is the one toward GUST (the study's +z line), its glass,
//! rail and kerb; parted at the gate, each piece's row becomes two, in its finish and section, the glass ending at the
//! posts' centres, the rail a set short of them, the kerb at the gate's stone blocks, so none reaches into the opening;
//! the study's pieces are not cut, so the park's closers are as without the gate. Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar_park` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use seoul_core::finishes::FinishKey;
use seoul_facades::game::GameRow;
use seoul_facades::game::junction::Switch;
use seoul_facades::game::park::guards::{PIECES, gate_split, gated};
use seoul_facades::game::park::pieces::box_row;
use seoul_facades::game::park::{WALK_FLAGS, park_boxes};
use seoul_facades::game::skycar::{BAYS, park_gate};
use seoul_facades::study::Tower;
use seoul_facades::study::park::build_park;
use seoul_facades::study::rng::Lcg;
use support::{unturned, values};

/// Any seed: the park draws nothing at random that the guard reads.
const SEED: u32 = 1;
/// Lengths computed two ways agree this closely.
const CLOSE: f64 = 1e-6;

#[test]
fn the_gate_parts_the_guard_toward_gust() {
    assert_eq!(
        park_gate(BAYS).unwrap().is_some(),
        BAYS.is_on(),
        "the run's gate follows BAYS"
    );
    let gate = park_gate(Switch::On).unwrap().unwrap();
    let mut t = Tower::default();
    build_park(&mut t, &mut Lcg(SEED)).unwrap();
    let boxes = park_boxes(&t);
    let tags = gated(&boxes, &gate);
    assert_eq!(tags.len(), PIECES.len(), "the gated guard's glass, rail and kerb");
    let place = unturned();
    let set = values().lobby.set;
    let mut rows: Vec<GameRow> = boxes
        .iter()
        .filter(|b| tags.contains(&b.tag))
        .map(|b| GameRow {
            part: box_row(
                &place,
                b.lo,
                b.hi,
                FinishKey::parse(PIECES.iter().find(|(m, _)| *m == b.mat).unwrap().1).unwrap(),
                b.tag,
            ),
            flags: WALK_FLAGS,
            name: None,
        })
        .collect();
    gate_split(&mut rows, &tags, &place, &gate, set).unwrap();
    assert_eq!(rows.len(), 2 * PIECES.len(), "each piece in two");
    for (k, (_, key)) in PIECES.iter().enumerate() {
        let finish = FinishKey::parse(key).unwrap();
        let ends = match k {
            0 => gate.x,
            1 => [gate.x[0] - set, gate.x[1] + set],
            _ => gate.kerb,
        };
        let mine: Vec<&GameRow> = rows.iter().filter(|r| r.part.finish == finish).collect();
        assert_eq!(mine.len(), 2);
        // Unturned, plan x is the study's x.
        let span = |r: &GameRow| {
            [
                r.part.centre.x - r.part.size.x / 2.0,
                r.part.centre.x + r.part.size.x / 2.0,
            ]
        };
        assert!(
            (span(mine[0])[1] - ends[0]).abs() < CLOSE,
            "{key}: the west run ends at {}",
            ends[0]
        );
        assert!(
            (span(mine[1])[0] - ends[1]).abs() < CLOSE,
            "{key}: the east run starts at {}",
            ends[1]
        );
        assert!(
            mine.iter().all(|r| !gate.meets(span(r)[0] + CLOSE, span(r)[1] - CLOSE)),
            "{key} reaches into the gate"
        );
    }
}
