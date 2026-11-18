//! render_plan.py's lower floor walls and rooms (lines 125 to 207): the perimeter wall, the private rooms, the bars,
//! the booths, the club's tables and the DJ's speakers.

use super::lazy;
use super::settled::{BAR_GLASS, DJ_CLUB, DJ_PLATFORM, GLASS_IN, INT_X, PARTITION_Y, VESTIBULE, VIP_RAIL_Y};
use crate::num::{Float, Int, Num, ints};

/// render_plan.py:126 `LOWER_WALL`: the solid perimeter wall inside the facade (inset range).
pub const LOWER_WALL: [Num; 2] = ints([3, 5]);
/// render_plan.py:127 `INT_WALL`: the bar-lounge wall on the interior line.
pub const INT_WALL: Num = Int(2);
/// render_plan.py:128 `PARTITION_T`: the ECLIPSE / UMBRA partition.
pub const PARTITION_T: Num = Int(2);
/// render_plan.py:129 `VESTIBULE_WALL`: the vestibule's walls.
pub const VESTIBULE_WALL: Num = Int(2);
/// render_plan.py:130 `ROOM_WALL`: private-room walls and the kitchen wall.
pub const ROOM_WALL: Num = Float(0.8);
/// render_plan.py:131 `ROOM_OPEN_INSET`: a sliding-screen opening's inset from each end of a room front.
pub const ROOM_OPEN_INSET: Num = Int(4);
/// render_plan.py:132 `NORTH_ROOM_Y`: the north private rooms' front.
pub const NORTH_ROOM_Y: Num = Int(204);
/// render_plan.py:134 `WEST_ROOM_X`: the west private rooms' front.
pub const WEST_ROOM_X: Num = Int(36);
/// render_plan.py:135 `WEST_ROOMS`: the west private rooms (y0, y1).
pub const WEST_ROOMS: [[Num; 2]; 4] = [ints([40, 72]), ints([72, 104]), ints([136, 166]), ints([166, 196])];
/// render_plan.py:136 `BAR_GLASS_T`: the glass-bar enclosure strip.
pub const BAR_GLASS_T: Num = Float(0.8);
/// render_plan.py:137 `BAR_MULLION`: the glass-bar mullion pitch.
pub const BAR_MULLION: Num = Int(6);
/// render_plan.py:138 `PIT_RAIL_GAP`: step openings in the dance-pit rim rail.
pub const PIT_RAIL_GAP: Num = Int(12);
/// render_plan.py:140 `VIP_GAP`: the one opening in the VIP rail.
pub const VIP_GAP: [Num; 2] = ints([186, 192]);
/// render_plan.py:141 `VIP_RAIL_T`: the VIP rail strip.
pub const VIP_RAIL_T: Num = Float(1.2);
/// render_plan.py:142 `LOWER_TILE`: the lower floor's slate tiles.
pub const LOWER_TILE: Num = Int(16);
/// render_plan.py:143 `BENCH_X`: the garden-lounge benches (x range).
pub const BENCH_X: [Num; 2] = ints([156, 184]);
/// render_plan.py:144 `BENCH_ROWS`: the garden-lounge benches (y ranges), south and north.
pub const BENCH_ROWS: [[Num; 2]; 2] = [ints([26, 30]), ints([210, 214])];
/// render_plan.py:145 `LOUNGE_GROUPS`: the bar-lounge horseshoe booths' centres.
pub const LOUNGE_GROUPS: [[Num; 2]; 7] = [
    [Int(102), Int(43)],
    [Float(122.5), Int(42)],
    [Int(102), Float(64.5)],
    [Float(122.5), Int(63)],
    [Int(102), Int(86)],
    [Float(122.5), Int(84)],
    [Int(118), Int(156)],
];
/// render_plan.py:155 `LOUNGE_BOOTH_OPEN`: each booth's opening direction (degrees from east), as LOUNGE_GROUPS.
pub const LOUNGE_BOOTH_OPEN: [Num; 7] = ints([270, 180, 0, 180, 0, 180, 90]);
/// render_plan.py:162 `STOOL_HALF`: a bar or counter stool's half-width.
pub const STOOL_HALF: Num = Float(1.1);
/// render_plan.py:163 `STOOL_PITCH`: stool spacing along a bar or counter.
pub const STOOL_PITCH: Num = Int(5);
/// render_plan.py:164 `COMMUNAL_STOOL_SET`: counter edge to stool centre.
pub const COMMUNAL_STOOL_SET: Num = Float(2.5);
/// render_plan.py:165 `TRENCH_W`: the communal counter's ember trench.
pub const TRENCH_W: Num = Int(2);
/// render_plan.py:166 `TRENCH_INSET`: counter end to trench end.
pub const TRENCH_INSET: Num = Int(2);
/// render_plan.py:167 `BAR_DEPTH`: the bar counters' depth.
pub const BAR_DEPTH: Num = Int(3);
/// render_plan.py:168 `BACK_BAR_D`: the back-bars' depth.
pub const BACK_BAR_D: Num = Int(3);
/// render_plan.py:169 `BAR_STOOL_SET`: bar front to stool centre.
pub const BAR_STOOL_SET: Num = Int(3);
/// render_plan.py:170 `BAR_FRONT`: the glass-bar counter's front.
pub const BAR_FRONT: Num = Int(23);
/// render_plan.py:171 `BAR_END`: the glass-bar counter's end to the side glass line.
pub const BAR_END: Num = Int(8);
/// render_plan.py:178 `SERVICE_STOOL_PITCH`: the ECLIPSE service bar's stool pitch.
pub const SERVICE_STOOL_PITCH: Num = Int(4);
/// render_plan.py:179 `UMBRA_FRONT`: the UMBRA bar's front.
pub const UMBRA_FRONT: Num = Int(64);
/// render_plan.py:182 `BOOTH`: a U booth's side.
pub const BOOTH: Num = Int(16);
/// render_plan.py:183 `BOOTH_ARM`: a booth's back and arms.
pub const BOOTH_ARM: Num = Int(3);
/// render_plan.py:184 `BOOTH_TABLE_HALF`: a booth table's half side.
pub const BOOTH_TABLE_HALF: Num = Int(3);
/// render_plan.py:185 `UMBRA_BOOTH_X`: UMBRA's booths along the south wall.
pub const UMBRA_BOOTH_X: [Num; 3] = ints([152, 168, 184]);
/// render_plan.py:186 `UMBRA_BOOTH_Y`: their backs, on UMBRA's south glass.
pub const UMBRA_BOOTH_Y: Num = GLASS_IN;
/// render_plan.py:187 `CLUB_TABLE_HALF`: UMBRA's small round club tables.
pub const CLUB_TABLE_HALF: Num = Float(1.8);
/// render_plan.py:188 `CLUB_CHAIR_HALF`: the big lounge armchairs' half side.
pub const CLUB_CHAIR_HALF: Num = Int(2);
/// render_plan.py:189 `CLUB_CHAIR_GAP`: club table edge to chair.
pub const CLUB_CHAIR_GAP: Num = Float(0.3);
/// render_plan.py:190 `UMBRA_AISLE`: UMBRA's aisles between seat groups.
pub const UMBRA_AISLE: Num = Int(3);
/// render_plan.py:192 `UMBRA_BANQUETTE_PITCH`: one small table per two banquette seats.
pub const UMBRA_BANQUETTE_PITCH: Num = Int(8);
/// render_plan.py:196 `DJ_CLUB_SPEAKER_D`: the club speakers' depth.
pub const DJ_CLUB_SPEAKER_D: Num = Int(6);
/// render_plan.py:197 `DJ_CLUB_SPEAKER_GAP`: console end to the north speaker.
pub const DJ_CLUB_SPEAKER_GAP: Num = Int(2);
/// render_plan.py:203 `SCREEN_DOOR`: the walk-in gap in each private room's screen.
pub const SCREEN_DOOR: Num = Int(8);
/// render_plan.py:204 `CLUB_RIG_GRID`: ECLIPSE's rigging grid over the pit.
pub const CLUB_RIG_GRID: Num = Int(4);
/// render_plan.py:206 `NORTH_ROOM_TABLE_Y`: the north private rooms' tables.
pub const NORTH_ROOM_TABLE_Y: Num = Int(220);
/// render_plan.py:207 `WEST_ROOM_TABLE_X`: the west private rooms' tables.
pub const WEST_ROOM_TABLE_X: Num = Int(20);

lazy! {
    /// render_plan.py:133 `NORTH_ROOMS`: the north private rooms (x0, x1, table x).
    NORTH_ROOMS: [[Num; 3]; 4] = [ints([5, 50, 39]), ints([50, 72, 61]), ints([72, 94, 83]), [Int(94), INT_X, Int(102)]];
    /// render_plan.py:139 `VIP_LEDGE`: the raised VIP ledge.
    VIP_LEDGE: [Num; 4] = [Int(166), PARTITION_Y + PARTITION_T, Int(206), VIP_RAIL_Y];
    /// render_plan.py:173 `BAR_COUNTER`: the glass-bar counter.
    BAR_COUNTER: [Num; 4] = [BAR_GLASS[0] + BAR_END, BAR_FRONT - BAR_DEPTH, BAR_GLASS[2] - BAR_END, BAR_FRONT];
    /// render_plan.py:174 `BACK_BAR`: the glass bar's back-bar.
    BACK_BAR: [Num; 4] = [BAR_GLASS[0] + 2, LOWER_WALL[1], BAR_GLASS[2] - 2, LOWER_WALL[1] + BACK_BAR_D];
    /// render_plan.py:175 `SERVICE_FRONT`: the ECLIPSE service bar's front.
    SERVICE_FRONT: Num = INT_X + 14;
    /// render_plan.py:176 `SERVICE_BAR`: the ECLIPSE service bar.
    SERVICE_BAR: [Num; 4] = [*SERVICE_FRONT - BAR_DEPTH, Int(194), *SERVICE_FRONT, Int(224)];
    /// render_plan.py:177 `SERVICE_BACK`: its back-bar, against the bar-lounge wall.
    SERVICE_BACK: [Num; 4] = [INT_X + INT_WALL, Int(192), INT_X + INT_WALL + BACK_BAR_D, Int(226)];
    /// render_plan.py:180 `UMBRA_BAR`: the UMBRA bar.
    UMBRA_BAR: [Num; 4] = [Int(170), UMBRA_FRONT, Int(206), UMBRA_FRONT + BAR_DEPTH];
    /// render_plan.py:181 `UMBRA_BACK`: its back-bar, against the partition.
    UMBRA_BACK: [Num; 4] = [Int(168), PARTITION_Y - BACK_BAR_D, Int(208), PARTITION_Y];
    /// render_plan.py:193 `VIP_BOOTH_X`: the VIP booths against the partition.
    VIP_BOOTH_X: [Num; 2] = [Int(174), 174 + BOOTH];
    /// render_plan.py:195 `VIP_BOOTH_Y`: their backs, on the partition.
    VIP_BOOTH_Y: Num = VIP_LEDGE[1];
    /// render_plan.py:198 `COAT_CHECK`: the vestibule's counters.
    COAT_CHECK: [Num; 4] = [VESTIBULE[0] + 2, VESTIBULE[3] - 6, VESTIBULE[2] - 4, VESTIBULE[3] - 3];
    /// render_plan.py:199 `SECURITY_PODIUM`: the vestibule's podium.
    SECURITY_PODIUM: [Num; 4] = [VESTIBULE[0] + 3, VESTIBULE[1] + 3, VESTIBULE[0] + 7, VESTIBULE[1] + 6];
    /// render_plan.py:200 `DJ_CLUB_SPEAKERS`: the club speakers closing the DJ platform's ends.
    DJ_CLUB_SPEAKERS: [[Num; 4]; 2] = [
        [DJ_CLUB[0], DJ_PLATFORM[1], DJ_PLATFORM[2], DJ_PLATFORM[1] + DJ_CLUB_SPEAKER_D],
        [
            DJ_CLUB[0],
            DJ_CLUB[3] + DJ_CLUB_SPEAKER_GAP,
            DJ_PLATFORM[2],
            DJ_CLUB[3] + DJ_CLUB_SPEAKER_GAP + DJ_CLUB_SPEAKER_D,
        ],
    ];
}
