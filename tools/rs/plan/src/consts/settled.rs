//! render_plan.py's settled geometry (lines 35 to 88): the plate, the column ring, the core, the stair void, the water
//! channels, the portal and the lower floor's club and bar outlines.

use super::lazy;
use crate::num::{Float, Int, Num, ints};
use crate::py;

/// render_plan.py:36 `PLATE`: the plate's side.
pub const PLATE: Num = Int(240);
/// render_plan.py:37 `CLEAR_PRIMARY`: main circulation routes.
pub const CLEAR_PRIMARY: Num = Int(12);
/// render_plan.py:38 `CLEAR_AISLE`: aisles between furniture groups.
pub const CLEAR_AISLE: Num = Int(6);
/// render_plan.py:39 `CLEAR_COLUMN`: furniture and room walls to any column.
pub const CLEAR_COLUMN: Num = Int(6);
/// render_plan.py:40 `COL_INSET`: the column ring's inset from the plate edge.
pub const COL_INSET: Num = Int(20);
/// render_plan.py:41 `COL_R`: the mega-columns' radius.
pub const COL_R: Num = Int(8);
/// render_plan.py:44 `INT_X`: the interior / portal glass line.
pub const INT_X: Num = Int(144);
/// render_plan.py:45 `PORTAL_X1`: the portal / east wing glass line.
pub const PORTAL_X1: Num = Int(200);
/// render_plan.py:46 `GLASS_IN`: façade glass inset from the slab edge.
pub const GLASS_IN: Num = Int(3);
/// render_plan.py:49 `CROSS_SPAN`: the cruciform column's span.
pub const CROSS_SPAN: Num = Int(32);
/// render_plan.py:50 `CORE`: the core (x0, y0, x1, y1).
pub const CORE: [Num; 4] = ints([44, 116, 92, 164]);
/// render_plan.py:52 `VOID`: the stair void.
pub const VOID: [Num; 4] = ints([48, 52, 88, 92]);
/// render_plan.py:53 `SHAFT`: the light shaft.
pub const SHAFT: [Num; 4] = ints([62, 64, 74, 90]);
/// render_plan.py:55 `LANDING_Y`: the stair landing's north edge.
pub const LANDING_Y: Num = Int(62);
/// render_plan.py:57 `CHANNEL_CUBE_STEP`: black stone cubes in each water channel, this far apart.
pub const CHANNEL_CUBE_STEP: Num = Int(8);
/// render_plan.py:59 `CHANNEL_CUBE`: a cube's length along its channel.
pub const CHANNEL_CUBE: Num = Float(3.2);
/// render_plan.py:60 `CHANNEL_CUBE_INSET`: cube side to channel side.
pub const CHANNEL_CUBE_INSET: Num = Float(0.6);
/// render_plan.py:61 `CHANNEL_DROP`: the water surface below the main floor.
pub const CHANNEL_DROP: Num = Float(0.3);
/// render_plan.py:62 `PORTAL_DOOR`: the sliding opening, interior to portal glass (y range).
pub const PORTAL_DOOR: [Num; 2] = ints([90, 104]);
/// render_plan.py:63 `WING_DOOR`: the sliding opening, portal to east wing glass (y range).
pub const WING_DOOR: [Num; 2] = ints([104, 118]);
/// render_plan.py:64 `TERRACE_X`: the terrace grill row.
pub const TERRACE_X: Num = Int(162);
/// render_plan.py:65 `LAWN_RECT`: the lawn.
pub const LAWN_RECT: [Num; 4] = ints([174, 46, 188, 194]);
/// render_plan.py:67 `LANDING_SLAB`: the landing slab and flight waist below the treads.
pub const LANDING_SLAB: Num = Int(1);
/// render_plan.py:69 `CLUB`: the night club floor's colour.
pub const CLUB: &str = "#3b3633";
/// render_plan.py:70 `CLUB_INK`: the club's text colour.
pub const CLUB_INK: &str = "#e9dcc4";
/// render_plan.py:71 `SPEAKEASY`: the speakeasy floor's colour.
pub const SPEAKEASY: &str = "#463830";
/// render_plan.py:75 `PARTITION_Y`: the club | speakeasy wall.
pub const PARTITION_Y: Num = Int(80);
/// render_plan.py:76 `CLUB_AXIS_Y`: the club's entry axis.
pub const CLUB_AXIS_Y: Num = Int(170);
/// render_plan.py:79 `DANCE`: the sunken dance pit's rim.
pub const DANCE: [Num; 4] = ints([176, 134, 214, 206]);
/// render_plan.py:80 `DANCE_STEP`: the steps down to the dance floor.
pub const DANCE_STEP: Num = Int(3);
/// render_plan.py:81 `DJ_CLUB`: the club's DJ console.
pub const DJ_CLUB: [Num; 4] = ints([223, 158, 227, 182]);
/// render_plan.py:84 `PIT_DEPTH`: the dance floor below the club floor.
pub const PIT_DEPTH: Num = Int(2);
/// render_plan.py:85 `VIP_RISE`: the VIP ledge above the club floor.
pub const VIP_RISE: Num = Int(1);
/// render_plan.py:86 `VIP_RAIL_Y`: the raised VIP ledge's rail line.
pub const VIP_RAIL_Y: Num = Int(126);
/// render_plan.py:87 `SPEAK_DOOR`: the hidden door in the partition (x range).
pub const SPEAK_DOOR: [Num; 2] = ints([150, 156]);
/// render_plan.py:88 `UMBRA_DOOR`: the hidden door in the interior wall (y range).
pub const UMBRA_DOOR: [Num; 2] = ints([27, 33]);

lazy! {
    /// render_plan.py:42 `RING`: the column ring's lines.
    RING: [Num; 3] = [COL_INSET, PLATE.floordiv(2), PLATE - COL_INSET];
    /// render_plan.py:43 `COLS`: the ring columns' centres, all but the centre.
    COLS: Vec<[Num; 2]> = {
        let centre = [PLATE.floordiv(2), PLATE.floordiv(2)];
        RING.iter()
            .flat_map(|&y| RING.iter().map(move |&x| [x, y]))
            .filter(|p| *p != centre)
            .collect()
    };
    /// render_plan.py:47 `CROSS`: the cruciform centre column.
    CROSS: [Num; 2] = [PLATE.floordiv(2), PLATE.floordiv(2)];
    /// render_plan.py:48 `CROSS_ARM`: its arms' thickness.
    CROSS_ARM: Num = 2 * COL_R;
    /// render_plan.py:51 `AXIS_X`: the core's axis.
    AXIS_X: Num = (CORE[0] + CORE[2]) / 2;
    /// render_plan.py:54 `FLIGHT_W`: the two flights (x ranges).
    FLIGHT_W: [[Num; 2]; 2] = [[VOID[0], VOID[0] + 12], [VOID[2] - 12, VOID[2]]];
    /// render_plan.py:56 `CHANNELS`: the two water channels.
    CHANNELS: [[Num; 4]; 2] = [[Int(32), Int(6), Int(36), VOID[3]], [Int(100), Int(6), Int(104), VOID[3]]];
    /// render_plan.py:58 `CHANNEL_CUBE_Y`: the cubes' centre y.
    CHANNEL_CUBE_Y: Vec<Num> = py::range(Int(10), Int(90) + 1, CHANNEL_CUBE_STEP);
    /// render_plan.py:66 `CABANA_X`: the cabanas' centre x.
    CABANA_X: Num = (LAWN_RECT[0] + LAWN_RECT[2]) / 2;
    /// render_plan.py:72 `BAR_GLASS`: the glass enclosure round the lower bar.
    BAR_GLASS: [Num; 4] = [Int(42), Int(5), Int(94), VOID[1] - CLEAR_PRIMARY];
    /// render_plan.py:73 `BAR_DOOR`: the glass bar's double door (x range).
    BAR_DOOR: [Num; 2] = FLIGHT_W[0];
    /// render_plan.py:77 `CLUB_DOOR`: the club's flush door (y range).
    CLUB_DOOR: [Num; 2] = [CLUB_AXIS_Y - 4, CLUB_AXIS_Y + 4];
    /// render_plan.py:78 `VESTIBULE`: the club's vestibule.
    VESTIBULE: [Num; 4] = [INT_X + 2, CLUB_AXIS_Y - 14, Int(164), CLUB_AXIS_Y + 14];
    /// render_plan.py:82 `DJ_PLATFORM`: the DJ's platform.
    DJ_PLATFORM: [Num; 4] = [DJ_CLUB[0], DJ_CLUB[1] - 8, PLATE - GLASS_IN, DJ_CLUB[3] + 8];
}
