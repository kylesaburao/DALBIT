# Seat groups and staff posts, from the Build code (6a)

An Explore subagent of b4 read this from the Build code on main at 316a8d4 (studio/build: Build.luau, Plan.luau,
Build/Furniture.luau, Build/Fitout.luau, Build/Core.luau). It is not checked against the live place yet: the runtime
finds seats at run time, and b4 confirms these rules read-only in Studio when b4 holds the place. 5c3 changes the
main floor.

Paths: `Workspace.Dalbit.Building.<System>.<Zone>` (Build.zone). Build.ZONES also has Main/Kitchen, Lower/HwaOpen and
Lower/HwaCoves; Kitchen and HwaCoves have no Seats. Three grill tables sit outside any zone: the slice tables
`Main.Furniture.GrillTable_118_44` and `_136_44`, and the first terrace grill `Portal.TerraceGrill_162_64`.

Every Seat is a `Kit.boxAt(..., {className="Seat"})`, mostly named "Seat" (`BenchSeat_N1..3` on the main banquette,
`BenchSeat` in UMBRA).

## Seats per zone
| Zone | Group models | Seats |
|---|---|---|
| Main.Dining | 20 `GrillTable_x_y` (`Chair_N1..3`, `Chair_S1..3`); 4 banquette tables (y 229) with `BenchSeat_N1..3` in the table model plus `Chair_S1..3` | 144 |
| Main.Hall | standing tables only | 0 |
| Main.Lounge | `LoungeGroup_52`, `_80`, each `Sofa_W` and `Sofa_E`, 4 Seats per sofa | 16 |
| EastWing.Dining | 8 `GrillTable_220_y` | 48 |
| Portal.Terrace | 5 `TerraceGrill_162_y` (`Chair_E1..3`, `Chair_W1..3`) | 30 (+6 slice) |
| Portal.Lawn | cabanas, no Seat | 0 |
| Portal.Garden | 10 `Lounger_x_y` (1 each); `Bench_26`, `Bench_210` (7 along x each) | 24 |
| Lower.Bar | `BarStools.Stool_1..7` | 7 |
| Lower.Communal | `Stools_S`, `Stools_N`, each `Stool_1..21` (same x across the counter) | 42 |
| Lower.BarLounge | 7 `LoungeGroup_x_y`, each `SeatBlock_N/S/E/W` | 28 |
| Lower.Rooms | 10 `GrillTable_x_y` (4 chairs); a `Soban` with 4 floor cushions and SeatResponse | 44 |
| Lower.HwaOpen | 2 `GrillTable_x_y` (4 seats) | 8 |
| Lower.Eclipse | high-top stools 2,2,2,4,2,2; `Banquette_1..4` 7,5,4,2 with 3,2,2,1 cocktail tables; `Sofa_1..6` 2,1,1,2,1,1; `VipRailTable_1/_2` 5 and 2; `VipBooth_174/_190` 9 each; `ServiceBarStools` 7 | 72 (the zone total read 56; the rows add to 72; recount in the place) |
| Lower.Umbra | `Cluster_1..9.ClubSeat_j` 4,3,2,2,3,4,4,4,3 (cluster 6 has a 2-seat sofa); `Banquette_1/_2` 6 `BenchSeat` plus `ClubSeat_1..3` each; `Booth_152/_168/_184` 9 each; `UmbraBarStools` 7 | 81 (README says about 72; the rows add to 81; recount in the place) |

## Grouping rules
1. A model holding a `SeatResponse` script is one table; its descendant Seats are the group (every GrillTable and
   TerraceGrill, 6 or 4 seats; the Soban, 4).
2. Self-contained: a lower `LoungeGroup_*` (4); each `HighTop_*` and `VipRailTable_*`; the `ClubSeat_*` models under
   one UMBRA `Cluster_k`; `VipBooth_*` and UMBRA `Booth_*` are 9 seats, more than a party of 6: a party takes a
   subset.
3. Main `LoungeGroup_*`: 8 Seats on two facing sofas, one group or split by sofa.
4. UMBRA `Banquette_i`: table j's group is `ClubSeat_j` plus the two `BenchSeat`s nearest it along the run (run 1
   along y, tables at y 41.5, 49.5, 57.5; run 2 along x, tables at x 216, 224, 232).
5. ECLIPSE `Banquette_i`: each Seat goes to the nearest cocktail table (CLUB_BANQUETTE_TABLES).
6. ECLIPSE sunken lounge: sofas 1-3 with `CoffeeTable_1` (176.5, 228), 4-6 with `CoffeeTable_2` (197.5, 228).
7. No natural grouping: bar stools (contiguous `Stool_i` runs; glass and UMBRA bars along x, the service bar along
   y); the communal counter (two rows of 21 at a 4-stud pitch, `Stools_S.Stool_i` facing `Stools_N.Stool_i`, so a
   party takes contiguous i across both rows); garden benches (7 along x); loungers (one each).

No Seat is staff-only or decor. The DJ spots, host desk, podium and host stand have no Seats. ECLIPSE's seats are
shared with ClubLife's dancers through Claims.

## Facing
Plan yaw 0 faces north; a Seat's LookVector points at its table or counter in every constructor (cluster seats up to
10 degrees off). Size.Z is the seat depth, so NpcWalk.approaches holds. Caveat: UMBRA's ClubSeats are shallow with a
plain `Cushion` part in front, so a front approach point can land on the cushion or under the table: filter out
hits that are not floor.

## Staff posts and lifts (Plan constants)
- Host desk `Main.Hall.HostDesk.Desk`, HOST_DESK {76,113.5,82,116}, front south: the host stands south of it.
- Hall DJ `Main.Hall.DjBooth.Console`, DJ_CONSOLE {58,10,78,15} on DJ_BASE {58,6,78,15}: the DJ stands in y 6-10,
  facing north.
- Kitchen: pass `Main.Kitchen.Pass` KITCHEN_PASS {6,164,36,168}; cooking line `WestCounter` under `TroughHood`,
  KITCHEN_WEST {6,134,10,168}, cooks at x > 10; `Island` KITCHEN_ISLAND; kitchen door KITCHEN_DOOR {152,160}.
- Glass bar `Lower.Bar.BarCounter` BAR_COUNTER {50,20,86,23}, back bar BACK_BAR {44,5,92,8}: staff aisle y 8-20.
- UMBRA bar UMBRA_BAR {170,64,206,67}, UMBRA_BACK {168,77,208,80}: staff aisle y 67-77.
- ECLIPSE service bar SERVICE_BAR {155,194,158,224} (front east), SERVICE_BACK {146,192,149,226}: aisle x 149-155.
- ECLIPSE DJ `DjPlatform.Console` DJ_CLUB {223,158,227,182}; Hina at about (232, 170).
- Coat check `Lower.Eclipse.CoatCheck` COAT_CHECK {148,178,160,181}, front south; staff north of it.
- Security podium SECURITY_PODIUM {149,159,153,162}, host side west. VIP host stand VIP_HOST_STAND {192,123,196,126},
  host side south.
- Service lift SVC_LIFT {46,151,62,162}: main door `Core.CoreMain.Doors.ServiceLiftDoor` on the core's west face, y
  SVC_DOOR_MAIN {152,160}; lower `Core.CoreLower.Doors.ServiceLiftDoor` on the north face, x SVC_DOOR_LOWER {48,56};
  both closed and locked (structural).
- Lifts: `Core.CoreMain.LiftLobby` and `Core.CoreLower.LiftLobby`, six `LiftDoor` models each (closed), on the lobby
  walls x 58 and x 78 (LOBBY {58,118,78,150}), door y spans {120.5,125.5}, {131,136}, {141.5,146.5} per side
  (LIFTS_PER_BANK 3, LIFT_DOOR 5, LIFT_PITCH 10.5, LIFT_SIZE 10; Build/Core.luau 65-80).
