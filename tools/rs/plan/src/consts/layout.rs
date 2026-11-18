//! render_plan.py's furniture and detail dimensions, second part (lines 327 to 395): the slice spawn, the rafts, the
//! dining tables' lines, the host desk, the main floor's DJ booth, standing tables and lounge, the portal's planters,
//! loungers, terrace and cabanas.

use super::furniture::TABLE_DEPTH;
use super::lazy;
use super::settled::{AXIS_X, CORE, GLASS_IN, PLATE, PORTAL_DOOR, WING_DOOR};
use crate::num::{Float, Int, Num, floats, ints};
use crate::py;

/// render_plan.py:327 `SLICE_SPAWN`: the vertical slice's temporary spawn.
pub const SLICE_SPAWN: [Num; 2] = ints([124, 97]);
/// render_plan.py:328 `SLICE_SPAWN_YAW`: its plan yaw.
pub const SLICE_SPAWN_YAW: Num = Int(180);
/// render_plan.py:329 `SOUTH_RAFT`: the south dining raft.
pub const SOUTH_RAFT: [Num; 4] = ints([108, 34, 143, 94]);
/// render_plan.py:330 `CORE_RAFT`: the core-side dining raft.
pub const CORE_RAFT: [Num; 4] = ints([101, 142, 141, 168]);
/// render_plan.py:331 `NORTH_RAFTS`: the north dining rafts, west and east.
pub const NORTH_RAFTS: [[Num; 4]; 2] = [ints([4, 172, 84, 236]), ints([88, 172, 141, 236])];
/// render_plan.py:333 `WING_RAFT`: the east wing's raft.
pub const WING_RAFT: [Num; 4] = ints([204, 4, 236, 236]);
/// render_plan.py:334 `KITCHEN_RAFT`: the raft over the kitchen.
pub const KITCHEN_RAFT: [Num; 4] = ints([4, 136, 34, 166]);
/// render_plan.py:335 `RAFTS`: every raft.
pub const RAFTS: [[Num; 4]; 6] = [
    SOUTH_RAFT,
    CORE_RAFT,
    NORTH_RAFTS[0],
    NORTH_RAFTS[1],
    WING_RAFT,
    KITCHEN_RAFT,
];
/// render_plan.py:336 `SOUTH_TABLE_X`: south dining's table lines (x).
pub const SOUTH_TABLE_X: [Num; 2] = ints([118, 136]);
/// render_plan.py:337 `SOUTH_TABLE_Y`: south dining's tables (y).
pub const SOUTH_TABLE_Y: [Num; 3] = ints([44, 62, 80]);
/// render_plan.py:338 `CORE_SIDE_TABLE_X`: core-side dining's tables (x).
pub const CORE_SIDE_TABLE_X: [Num; 2] = ints([113, 131]);
/// render_plan.py:339 `CORE_SIDE_TABLE_Y`: core-side dining's table line (y).
pub const CORE_SIDE_TABLE_Y: Num = Int(155);
/// render_plan.py:340 `NORTH_TABLE_X`: north dining's tables (x).
pub const NORTH_TABLE_X: [Num; 7] = ints([16, 36, 56, 76, 96, 116, 136]);
/// render_plan.py:341 `NORTH_TABLE_Y`: north dining's table rows (y).
pub const NORTH_TABLE_Y: [Num; 2] = ints([182, 200]);
/// render_plan.py:342 `BANQUETTE_TABLE_X`: the north banquette's tables (x).
pub const BANQUETTE_TABLE_X: [Num; 4] = ints([40, 60, 80, 100]);
/// render_plan.py:343 `BANQUETTE_DEPTH`: a banquette's depth.
pub const BANQUETTE_DEPTH: Num = Int(4);
/// render_plan.py:345 `BANQUETTE_GAP`: banquette table top to the bench.
pub const BANQUETTE_GAP: Num = Int(1);
/// render_plan.py:347 `WING_TABLE_X`: the east wing's table line (x).
pub const WING_TABLE_X: Num = Int(220);
/// render_plan.py:348 `WING_TABLE_Y`: the east wing's tables (y).
pub const WING_TABLE_Y: [Num; 8] = ints([40, 58, 76, 94, 146, 164, 182, 200]);
/// render_plan.py:349 `HOST_DESK_W`: the host desk's width.
pub const HOST_DESK_W: Num = Int(6);
/// render_plan.py:350 `HOST_DESK_D`: the host desk's depth.
pub const HOST_DESK_D: Num = Float(2.5);
/// render_plan.py:361 `STAND_Y`: the hall standing tables' centre y.
pub const STAND_Y: [Num; 2] = ints([24, 36]);
/// render_plan.py:362 `STAND_TOP`: a standing table's dark-stone top.
pub const STAND_TOP: Num = Int(4);
/// render_plan.py:363 `STAND_REACH`: standing guests' reach beyond the top.
pub const STAND_REACH: Num = Int(2);
/// render_plan.py:364 `LOUNGE_Y`: the main-floor lounge groups' centre y as the module first sets them (both groups);
/// [`super::restrooms::LOUNGE_Y`] is the value after the restroom block takes the north group, which every function
/// and the export see.
pub const LOUNGE_Y_TWO_GROUPS: [Num; 2] = ints([52, 80]);
/// render_plan.py:365 `LOUNGE_SOFA_X`: a lounge group's two facing sofas (x ranges).
pub const LOUNGE_SOFA_X: [[Num; 2]; 2] = [ints([6, 9]), ints([17, 20])];
/// render_plan.py:366 `LOUNGE_SOFA_HALF`: a sofa's half length.
pub const LOUNGE_SOFA_HALF: Num = Int(8);
/// render_plan.py:367 `LOUNGE_TABLE_X`: the low table between the sofas (x range).
pub const LOUNGE_TABLE_X: [Num; 2] = floats([10.5, 15.5]);
/// render_plan.py:368 `LOUNGE_TABLE_HALF`: the low table's half length.
pub const LOUNGE_TABLE_HALF: Num = Int(5);
/// render_plan.py:369 `LOUNGE_SOFA_H`: a low sofa's back top.
pub const LOUNGE_SOFA_H: Num = Float(2.4);
/// render_plan.py:370 `LOUNGE_TABLE_H`: a low lounge table's top.
pub const LOUNGE_TABLE_H: Num = Float(1.4);
/// render_plan.py:371 `LOUNGE_PLINTH`: the raw-stone tree plinth's side.
pub const LOUNGE_PLINTH: Num = Int(6);
/// render_plan.py:373 `PLANTER_X`: the portal planters (x range).
pub const PLANTER_X: [Num; 2] = ints([191, 198]);
/// render_plan.py:375 `PLANTER_BAY`: a planter bay's target length.
pub const PLANTER_BAY: Num = Int(16);
/// render_plan.py:376 `PLANTER_GAP`: the gap between neighbouring bays of one run.
pub const PLANTER_GAP: Num = Int(2);
/// render_plan.py:377 `PLANTER_H`: a planter trough's height.
pub const PLANTER_H: Num = Int(3);
/// render_plan.py:383 `LOUNGER_X`: the garden-lounge loungers (centre x).
pub const LOUNGER_X: [Num; 5] = ints([150, 157, 164, 171, 178]);
/// render_plan.py:384 `LOUNGER_ROWS`: the north and south lounger rows (y ranges).
pub const LOUNGER_ROWS: [[Num; 2]; 2] = [ints([222, 230]), ints([10, 18])];
/// render_plan.py:385 `LOUNGER_HALF`: a lounger's half-width.
pub const LOUNGER_HALF: Num = Float(1.6);
/// render_plan.py:386 `LOUNGER_TABLE_HALF`: a lounger side table's half side.
pub const LOUNGER_TABLE_HALF: Num = Float(1.5);
/// render_plan.py:391 `TERRACE_Y`: the terrace grills (y).
pub const TERRACE_Y: [Num; 6] = ints([64, 84, 124, 144, 164, 184]);
/// render_plan.py:392 `CABANA_Y`: the cabanas (y).
pub const CABANA_Y: [Num; 3] = ints([66, 120, 174]);
/// render_plan.py:393 `CABANA`: a cabana's footprint side and height.
pub const CABANA: Num = Int(12);
/// render_plan.py:394 `CABANA_BAND`: a cabana's top band.
pub const CABANA_BAND: Num = Int(1);
/// render_plan.py:395 `LAWN_RISE`: the lawn's rise.
pub const LAWN_RISE: Num = Float(0.6);

lazy! {
    /// render_plan.py:344 `BANQUETTE`: the north banquette against the glass.
    BANQUETTE: [Num; 4] = [Int(34), PLATE - GLASS_IN - BANQUETTE_DEPTH, Int(106), PLATE - GLASS_IN];
    /// render_plan.py:346 `BANQUETTE_TABLE_Y`: the north banquette's tables (y).
    BANQUETTE_TABLE_Y: Num = BANQUETTE[1] - BANQUETTE_GAP - TABLE_DEPTH / 2;
    /// render_plan.py:351 `HOST_DESK`: the stone host desk against the core.
    HOST_DESK: [Num; 4] = [*AXIS_X + 8, CORE[1] - HOST_DESK_D, *AXIS_X + 8 + HOST_DESK_W, CORE[1]];
    /// render_plan.py:353 `DJ_CONSOLE`: the main floor's DJ console.
    DJ_CONSOLE: [Num; 4] = [*AXIS_X - 10, Int(10), *AXIS_X + 10, Int(15)];
    /// render_plan.py:354 `DJ_BRASS_Y`: the brass line along the console's front.
    DJ_BRASS_Y: Num = DJ_CONSOLE[3] + 0.5;
    /// render_plan.py:355 `DJ_SPEAKERS`: the main floor's DJ speakers.
    DJ_SPEAKERS: [[Num; 4]; 2] = [
        [*AXIS_X - 15, Int(6), *AXIS_X - 12, Int(12)],
        [*AXIS_X + 12, Int(6), *AXIS_X + 15, Int(12)],
    ];
    /// render_plan.py:356 `DJ_SPOT`: where the DJ stands.
    DJ_SPOT: [Num; 2] = [*AXIS_X, Int(7)];
    /// render_plan.py:357 `DJ_BASE`: the plinth under the console and the DJ's spot.
    DJ_BASE: [Num; 4] = [DJ_CONSOLE[0], DJ_SPEAKERS[0][1], DJ_CONSOLE[2], DJ_CONSOLE[3]];
    /// render_plan.py:359 `DJ_FRONT`: the hall in front of the booth.
    DJ_FRONT: [Num; 2] = [*AXIS_X, Int(22)];
    /// render_plan.py:360 `STAND_X`: the hall standing tables' centre x.
    STAND_X: [Num; 2] = [*AXIS_X - 16, *AXIS_X + 16];
    /// render_plan.py:372 `LOUNGE_TREE`: the tree plinth's centre.
    LOUNGE_TREE: [Num; 2] = [
        (LOUNGE_SOFA_X[0][0] + LOUNGE_SOFA_X[1][1]) / 2,
        (LOUNGE_Y_TWO_GROUPS[0] + LOUNGE_Y_TWO_GROUPS[1]) / 2,
    ];
    /// render_plan.py:374 `PLANTER_Y`: the portal planter runs (y ranges).
    PLANTER_Y: [[Num; 2]; 5] = [
        ints([14, 40]),
        [Int(46), PORTAL_DOOR[0] - 6],
        [WING_DOOR[1] + 2, Int(136)],
        ints([142, 194]),
        ints([200, 226]),
    ];
    /// render_plan.py:378 `PLANTER_BAYS`: each run split into near-equal bays on whole studs, PLANTER_GAP apart.
    PLANTER_BAYS: Vec<[Num; 4]> = PLANTER_Y
        .iter()
        .flat_map(|&[a, b]| {
            let n = py::ceil((b - a + PLANTER_GAP) / (PLANTER_BAY + PLANTER_GAP));
            let e: Vec<Num> = py::upto(n + 1)
                .into_iter()
                .map(|k| a + py::round(k * (b - a + PLANTER_GAP) / n))
                .collect();
            e.windows(2)
                .map(|w| [PLANTER_X[0], w[0], PLANTER_X[1], w[1] - PLANTER_GAP])
                .collect::<Vec<_>>()
        })
        .collect();
    /// render_plan.py:388 `LOUNGER_TABLE_X`: the lounger side tables' centre x, one in each gap.
    LOUNGER_TABLE_X: Vec<Num> = LOUNGER_X.windows(2).map(|w| (w[0] + w[1]) / 2).collect();
}
