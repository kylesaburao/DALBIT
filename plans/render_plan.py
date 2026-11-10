#!/usr/bin/env python3
"""Render the Dalbit sky-junction plan sheet (C3) as an SVG.

Usage: render_plan.py OUT.svg
All geometry is in studs: x runs west->east, y runs south->north, z is height
above the lower floor's finished floor level.
"""
import math
import sys
from html import escape
from pathlib import Path

# ---------------------------------------------------------------- palette
PAPER = "#f3efe7"
INK = "#25221f"
POCHE = "#2d2926"
FAINT = "#9a9389"
STONE = "#ebe5da"
STONE_LO = "#d6cdbf"
DARK_STONE = "#4a4541"
GLASS = "#5f97ab"
WATER = "#a3bfcc"
WATER_EDGE = "#55798b"
LAWN = "#aec18a"
PLANT = "#6f8f55"
OAK = "#c39a62"
OAK_LT = "#e4cda8"
WALNUT = "#6b4a33"
BRASS = "#b08b3a"
LIGHT = "#ffcf7a"
EMBER = "#d9733a"
BLACK = "#161514"
FONT = "'Avenir Next','Helvetica Neue',Helvetica,Arial,sans-serif"

# ---------------------------------------------------------------- settled geometry
PLATE = 240
CLEAR_PRIMARY = 12                          # main circulation routes
CLEAR_AISLE = 6                             # aisles between furniture groups
CLEAR_COLUMN = 6                            # furniture / room walls to any column
COL_INSET = 20
COL_R = 8                                   # 16-stud diameter mega-columns
RING = (COL_INSET, PLATE // 2, PLATE - COL_INSET)
COLS = [(x, y) for y in RING for x in RING if (x, y) != (PLATE // 2, PLATE // 2)]
INT_X = 144                                 # interior / portal glass line
PORTAL_X1 = 200                             # portal / east wing glass line (portal 56 wide)
GLASS_IN = 3                                # façade glass inset from slab edge
CROSS = (PLATE // 2, PLATE // 2)            # cruciform centre column at grid B2
CROSS_ARM = 2 * COL_R                       # arms as thick as the ring columns' diameter
CROSS_SPAN = 32
CORE = (44, 116, 92, 164)                   # 48 x 48
AXIS_X = (CORE[0] + CORE[2]) / 2
VOID = (48, 52, 88, 92)
SHAFT = (62, 64, 74, 90)
FLIGHT_W = (VOID[0], VOID[0] + 12), (VOID[2] - 12, VOID[2])
LANDING_Y = 62
CHANNELS = [(32, 6, 36, VOID[3]), (100, 6, 104, VOID[3])]
CHANNEL_CUBE_STEP = 8                       # black stone cubes in each water channel, every 8
CHANNEL_CUBE_Y = tuple(range(10, 90 + 1, CHANNEL_CUBE_STEP))   # cube centre y, 10 to 90
CHANNEL_CUBE = 3.2                          # cube length along the channel
CHANNEL_CUBE_INSET = 0.6                    # cube side to channel side
CHANNEL_DROP = 0.3                          # water surface below the main floor
PORTAL_DOOR = (90, 104)                     # sliding opening, interior -> portal glass (y range, 14 wide)
WING_DOOR = (104, 118)                      # sliding opening, portal -> east wing glass (y range, 14 wide)
TERRACE_X = 162                             # terrace grill row, 12 clear of the portal glass
LAWN_RECT = (174, 46, 188, 194)
CABANA_X = (LAWN_RECT[0] + LAWN_RECT[2]) / 2
LANDING_SLAB = 1                            # landing slab and flight waist (vertical) below the treads:
                                            # headroom under the landing is Z_LANDING minus this
CLUB = "#3b3633"                            # night club floor under portal + east wing
CLUB_INK = "#e9dcc4"
SPEAKEASY = "#463830"                       # speakeasy floor, bottom third of the club zone
BAR_GLASS = (42, 5, 94, VOID[1] - CLEAR_PRIMARY)                # glass enclosure around the lower bar (x0, y0, x1, y1)
BAR_DOOR = FLIGHT_W[0]                      # glass double door under the west flight, in line with the
                                            # walk-under lane from the stair foot (x range)
PARTITION_Y = 80                            # club (top 2/3) | speakeasy (bottom 1/3) wall, 2 thick
CLUB_AXIS_Y = 170                           # entry axis: flush door -> vestibule -> inner door -> dance pit -> DJ
CLUB_DOOR = (CLUB_AXIS_Y - 4, CLUB_AXIS_Y + 4)
VESTIBULE = (INT_X + 2, CLUB_AXIS_Y - 14, 164, CLUB_AXIS_Y + 14)
DANCE = (176, 134, 214, 206)                # sunken dance pit rim: the full clear depth between C2 and C3
DANCE_STEP = 3                              # two steps down to the dance floor
DJ_CLUB = (223, 158, 227, 182)              # DJ console; the DJ stands behind it against the façade wall
DJ_PLATFORM = (DJ_CLUB[0], DJ_CLUB[1] - 8, PLATE - GLASS_IN, DJ_CLUB[3] + 8)   # console + DJ + speakers, closed to
                                            # guests, up to the club's tinted facade glass
PIT_DEPTH = 2                               # dance floor below club floor, two 1-stud risers
VIP_RISE = 1                                # VIP ledge above club floor, one 1-stud riser
VIP_RAIL_Y = 126                            # raised VIP ledge overlooking the pit
SPEAK_DOOR = (150, 156)                     # hidden door in the partition, ECLIPSE -> UMBRA (x range)
UMBRA_DOOR = (27, 33)                       # hidden door in the interior wall, HWA bar lounge -> UMBRA (y range)

# core (both floors): outer walls, lift lobby, lift banks, service lift, fire stair and their doors
CORE_WALL = 2                               # core outer wall thickness
LOBBY_WALL = 1                              # lift lobby side and back walls (lift and fire-stair doors in them)
LOBBY = (AXIS_X - 10, CORE[1] + CORE_WALL, AXIS_X + 10, 150)   # lift lobby, on both floors
CORE_DOOR = (AXIS_X - 6, AXIS_X + 6)        # 12-wide double door, core south face, both floors (x range)
WORDMARK = (AXIS_X - 18, CORE[1] - 0.8, AXIS_X - 8, CORE[1] - 0.8)   # brass wordmark on the core's south face,
                                            # west of the door (x0, y, x1, y): drawn 0.8 in front of the face
LIFT_SIZE = 10                              # lift shaft extent along the lobby
LIFT_PITCH = 10.5                           # lift shaft spacing along the lobby
LIFTS_PER_BANK = 3
LIFT_DOOR = 5                               # lift door width, centred on its shaft
SVC_LIFT = (CORE[0] + CORE_WALL, LOBBY[3] + LOBBY_WALL, AXIS_X - 6, CORE[3] - CORE_WALL)
FIRE_STAIR = (AXIS_X - 4, LOBBY[3] + LOBBY_WALL, CORE[2] - CORE_WALL, CORE[3] - CORE_WALL)
SVC_DOOR_MAIN = (152, 160)                  # service lift door, core west face, main floor (y range): kitchen side
SVC_DOOR_LOWER = (SVC_LIFT[0] + 2, SVC_LIFT[0] + 10)   # service lift door, core north face, lower floor (x range)
FIRE_DOOR_MAIN = (67, 75)                   # fire stair door in the lobby back wall, main floor (x range)
FIRE_DOOR_LOWER = (78, 86)                  # fire stair door, core north face, lower floor (x range)
LOBBY_H = 14                                # lift lobby ceiling above its floor: a door plus 4, low against the
                                            # 48-tall hall (compression before release)
LOBBY_SPAWN = (AXIS_X, 138)                 # player spawn in the main-floor lift lobby, between the lift banks
LOBBY_SPAWN_YAW = 180                       # plan yaw of the spawn: facing south, toward the core door

# kitchen (main floor): open on three sides; an east wall with the door to the service lift
KITCHEN = (6, 134, 36, 168)
KITCHEN_DOOR = (152, 160)                   # in the kitchen's east wall, facing the service lift door (y range)
KITCHEN_COUNTER = 4                         # depth of the west counter, the pass and the butcher display
KITCHEN_WEST = (KITCHEN[0], KITCHEN[1], KITCHEN[0] + KITCHEN_COUNTER, KITCHEN[3])       # west counter
KITCHEN_ISLAND = (16, 145, 28, 157)
KITCHEN_PASS = (KITCHEN[0], KITCHEN[3] - KITCHEN_COUNTER, KITCHEN[2], KITCHEN[3])       # pass / north counter
BUTCHER = (KITCHEN[0] + 6, KITCHEN[1], KITCHEN[2] - 2, KITCHEN[1] + KITCHEN_COUNTER)   # butcher display, south front
KITCHEN_SOUTH = ((KITCHEN[0], KITCHEN[1], BUTCHER[0], BUTCHER[3]),     # south counter wall either side of
                 (BUTCHER[2], KITCHEN[1], KITCHEN[2], BUTCHER[3]))     # the butcher display
KITCHEN_BACK = (GLASS_IN, KITCHEN[1], KITCHEN[0], KITCHEN[3])  # stainless upstand between the west glass and the
                                            # kitchen, KITCHEN_COUNTER_H high: closes the strip behind the counters

# lower floor walls and rooms
LOWER_WALL = (3, 5)                         # solid perimeter wall inside the facade (inset from the plate edge)
INT_WALL = 2                                # bar-lounge wall on the interior line x = INT_X (east of it)
PARTITION_T = 2                             # ECLIPSE / UMBRA partition (north of PARTITION_Y)
VESTIBULE_WALL = 2
ROOM_WALL = 0.8                             # private-room walls and the kitchen wall
ROOM_OPEN_INSET = 4                         # sliding-screen opening inset from each end of a room front
NORTH_ROOM_Y = 204                          # front of the north private rooms
NORTH_ROOMS = ((5, 50, 39), (50, 72, 61), (72, 94, 83), (94, INT_X, 102))   # (x0, x1, table x)
WEST_ROOM_X = 36                            # front of the west private rooms
WEST_ROOMS = ((40, 72), (72, 104), (136, 166), (166, 196))                  # (y0, y1)
BAR_GLASS_T = 0.8                           # glass-bar enclosure strip (glass and its frame)
BAR_MULLION = 6                             # glass-bar mullion pitch
PIT_RAIL_GAP = 12                           # step openings in the dance-pit rim rail
VIP_LEDGE = (166, PARTITION_Y + PARTITION_T, 206, VIP_RAIL_Y)
VIP_GAP = (186, 192)                        # the one opening in the VIP rail: the ledge's riser
VIP_RAIL_T = 1.2                            # VIP rail strip; the rail runs outside the ledge on N, W and E
LOWER_TILE = 16                             # lower-floor HWA slate tiles (dim: the joints barely read)
BENCH_X = (156, 184)                        # garden-lounge benches at both portal ends (x range)
BENCH_ROWS = ((26, 30), (210, 214))         # garden-lounge benches (y ranges), south and north
LOUNGE_GROUPS = ((102, 43), (122.5, 42), (102, 64.5), (122.5, 63), (102, 86), (122.5, 84), (118, 156))   # lower
                                            # bar-lounge horseshoe booths (centres): a 2 x 3 field east of the stair,
                                            # row by row west then east, and one north of the centre column. The two
                                            # columns open onto the aisle between them, backs on the east flight and
                                            # the bar-lounge wall; the field keeps an aisle to the flight and to the
                                            # glass-bar table, column B1's CLEAR_COLUMN, and the CLEAR_PRIMARY way from
                                            # the stair foot under the centre column and down the bar-lounge wall
                                            # past the nook bench to the UMBRA door (the west rows sit higher than the
                                            # east: the glass-bar table holds the west column up, the way under the
                                            # centre column holds the east column down)
LOUNGE_BOOTH_OPEN = (270, 180, 0, 180, 0, 180, 90)   # each booth's opening, parallel to LOUNGE_GROUPS: the plan
                                            # direction of the middle of its gap, degrees counter-clockwise from east
                                            # (+x; 90 is north). A booth opens onto the walking route nearest its
                                            # centre that has no column across it: the field's middle aisle, but the
                                            # south-west booth onto the aisle past the glass-bar table (nearer) and
                                            # the south-east one not onto the way past column B1; the north booth
                                            # onto the communal counter's south lane, its back on the centre column
STOOL_HALF = 1.1                            # bar and counter stool half-width
STOOL_PITCH = 5                             # stool spacing along a bar or counter, centred on its length
COMMUNAL_STOOL_SET = 2.5                    # counter edge to stool centre, both sides
TRENCH_W = 2                                # the communal counter's ember trench, on its centreline
TRENCH_INSET = 2                            # counter end to trench end
BAR_DEPTH = 3                               # bar counters (glass bar, UMBRA, ECLIPSE service bar)
BACK_BAR_D = 3                              # back-bars, against a wall
BAR_STOOL_SET = 3                           # bar front to stool centre
BAR_FRONT = 23                              # glass-bar counter front; its ends keep an aisle to the side glass
BAR_END = 8                                 # glass-bar counter end to the side glass line: the glass strip plus an
                                            # aisle, on the 4-stud grid
BAR_COUNTER = (BAR_GLASS[0] + BAR_END, BAR_FRONT - BAR_DEPTH, BAR_GLASS[2] - BAR_END, BAR_FRONT)
BACK_BAR = (BAR_GLASS[0] + 2, LOWER_WALL[1], BAR_GLASS[2] - 2, LOWER_WALL[1] + BACK_BAR_D)
SERVICE_FRONT = INT_X + 14                  # ECLIPSE service bar front, stools on its east side
SERVICE_BAR = (SERVICE_FRONT - BAR_DEPTH, 194, SERVICE_FRONT, 224)
SERVICE_BACK = (INT_X + INT_WALL, 192, INT_X + INT_WALL + BACK_BAR_D, 226)   # against the bar-lounge wall
SERVICE_STOOL_PITCH = 4
UMBRA_FRONT = 64                            # UMBRA bar front, stools on its south side
UMBRA_BAR = (170, UMBRA_FRONT, 206, UMBRA_FRONT + BAR_DEPTH)
UMBRA_BACK = (168, PARTITION_Y - BACK_BAR_D, 208, PARTITION_Y)   # against the partition
BOOTH = 16                                  # U booth, square
BOOTH_ARM = 3                               # booth back and arms (seat plus back)
BOOTH_TABLE_HALF = 3
UMBRA_BOOTH_X = (152, 168, 184)             # UMBRA booths side by side along the south wall, open north
UMBRA_BOOTH_Y = GLASS_IN                    # backs on UMBRA's tinted south glass
CLUB_TABLE_HALF = 1.8                       # UMBRA's small round club tables
CLUB_CHAIR_HALF = 2                         # big, deep lounge armchairs (4 x 4), up to four round each table
CLUB_CHAIR_GAP = 0.3                        # club table edge to chair
UMBRA_AISLE = 3                             # UMBRA's aisles between seat groups: the user's exception to the 6
                                            # (section 4), for a dense speakeasy; avatars squeeze through
UMBRA_BANQUETTE_PITCH = 8                   # banquettes: one small table per two seats
VIP_BOOTH_X = (174, 174 + BOOTH)            # VIP booths side by side against the partition, open north; the
                                            # east one ends on the ledge's east edge
VIP_BOOTH_Y = VIP_LEDGE[1]                  # backs on the partition
DJ_CLUB_SPEAKER_D = 6                       # club speakers, closing the DJ platform's north and south ends
DJ_CLUB_SPEAKER_GAP = 2                     # console end to the north speaker
COAT_CHECK = (VESTIBULE[0] + 2, VESTIBULE[3] - 6, VESTIBULE[2] - 4, VESTIBULE[3] - 3)   # vestibule counters
SECURITY_PODIUM = (VESTIBULE[0] + 3, VESTIBULE[1] + 3, VESTIBULE[0] + 7, VESTIBULE[1] + 6)
DJ_CLUB_SPEAKERS = ((DJ_CLUB[0], DJ_PLATFORM[1], DJ_PLATFORM[2], DJ_PLATFORM[1] + DJ_CLUB_SPEAKER_D),
                    (DJ_CLUB[0], DJ_CLUB[3] + DJ_CLUB_SPEAKER_GAP, DJ_PLATFORM[2],
                     DJ_CLUB[3] + DJ_CLUB_SPEAKER_GAP + DJ_CLUB_SPEAKER_D))
SCREEN_DOOR = 8                             # walk-in gap in each private room's screen, centred on its table
CLUB_RIG_GRID = 4                           # ECLIPSE's rigging grid over the pit: ceiling rigging points (the line
                                            # arrays, the VIP speakers) on north-south lines this far apart
NORTH_ROOM_TABLE_Y = 220                    # north private-room tables (long axis x)
WEST_ROOM_TABLE_X = 20                      # west private-room tables (long axis y)

Z_DECK_BOT = -12
Z_LOWER = 0
Z_LOWER_CEIL = 16
Z_MAIN = 20
Z_RAFT = Z_MAIN + 24
Z_SOFFIT = Z_MAIN + 48
Z_DECK_TOP = Z_SOFFIT + 12
AVATAR_H = 5.5
PLAYER_W = 1                                # the narrowest a player collides: Roblox's HumanoidRootPart is 2 x 2 x 1
DOOR_H = 10                                 # every door and sliding opening but the lifts'
LIFT_DOOR_H = 8.5                           # the lift doors' openings and leaves, landing and car: lower than
                                            # the house's doors, a lift's proportion
KITCHEN_WALL_H = DOOR_H + 2                  # kitchen east wall: a door plus a 2-stud head
Z_LANDING = (Z_MAIN + Z_LOWER) // 2         # stair landing, halfway between the floors
STAIR_RISER = 1
STAIR_TREAD = (VOID[3] - LANDING_Y) // ((Z_MAIN - Z_LANDING) // STAIR_RISER)   # 10 risers per flight; the
                                            # lowest tread is flush with the landing
ARRIVAL_MAIN = LOBBY_SPAWN                  # walkability start, main floor
LANDING_N = SHAFT[1]                        # the landing runs north to the light shaft between the flights
# --- 5j: stair guards ---
GUARD_JOINT_W = LANDING_Y                   # the west flight's guards meet the landing's where its nosing line
                                            # reaches the landing (the lowest tread is flush with it): their tops
                                            # level there, the joint plumb
GUARD_JOINT_E = LANDING_Y + STAIR_TREAD     # the east flight's (its lowest tread, flush with the landing, ends here)
ARRIVAL_LOWER = ((FLIGHT_W[1][0] + FLIGHT_W[1][1]) / 2, VOID[3] + CLEAR_PRIMARY / 2 + 2)   # stair foot

# ---------------------------------------------------------------- furniture and detail dimensions
SEAT_PITCH = 4                              # chair spacing along a grill table's long side
TABLE_DEPTH = 6                             # 6-seat table (12 x 6 top)
TABLE_DEPTH_SMALL = 5                       # 4-seat table (8 x 5 top)
COMMUNAL = (44, 181, 128, 181 + TABLE_DEPTH)   # communal grill counter north of the core, as deep as
                                            # a grill table; both stool lanes 13.4; its east end keeps a 12 route
                                            # to the parked flush-door leaf (CLUB_DOOR_LEAF)
COMMUNAL_STOOL_PITCH = SEAT_PITCH           # communal stools a grill-table seat apart: the counter seats as densely
                                            # as the grill tables
WALK_UNDER_LANE = ((sum(BAR_DOOR) / 2, BAR_GLASS[3] + CLEAR_PRIMARY / 2), (sum(BAR_DOOR) / 2, ARRIVAL_LOWER[1]),
                   ARRIVAL_LOWER)           # lower floor, a primary route (CLEAR_PRIMARY): from the glass bar's door
                                            # north under the west flight, then east to the stair foot; its middle
                                            # vertex is a walkability target
STAFF_LANE_X = (WEST_ROOM_X + CORE[0]) / 2  # the staff route's lane between the west room fronts and the core
STAFF_LANE_Y = (CORE[3] + COMMUNAL[1] - COMMUNAL_STOOL_SET - STOOL_HALF) / 2   # its leg along the communal
                                            # counter's south lane, midway between the core and the stools
STAFF_ROUTE = ((sum(SVC_DOOR_LOWER) / 2, CORE[3] + CLEAR_AISLE / 2), (sum(SVC_DOOR_LOWER) / 2, STAFF_LANE_Y),
               (STAFF_LANE_X, STAFF_LANE_Y), (STAFF_LANE_X, BAR_GLASS[3] + CLEAR_AISLE),
               (sum(BAR_DOOR) / 2, BAR_GLASS[3] + CLEAR_AISLE))   # lower floor, an aisle (CLEAR_AISLE): service lift
                                            # (north door) -> west lane -> under the stair -> bar door; drawn on the
                                            # sheet, its middle vertex a walkability target
CHAIR_W = 2.4                               # chair width along the table
CHAIR_GAP = 0.8                             # table edge to chair
CHAIR_DEPTH = 2.0                           # chair depth away from the table
HWA_OPEN_TABLES = ((102, 26), (137, 150))   # 4-seat grill tables (long axis x) on HWA's open floor, each with a
                                            # hood on a ceiling rod: one west of column B1 by the glass bar, one in
                                            # the pocket east of the north lounge group by the communal counter
NOOK_DISPLAY_D = 2                          # the UMBRA-door display pieces' depth off the bar-lounge wall
NOOK_DISPLAY_L = 6                          # their length along the wall
NOOK_DISPLAY_SET = 2                        # door jamb to a display piece: the least whole stud that keeps the
                                            # door's width-12 outside target clear of it (1.5 at NOOK_DISPLAY_D)
NOOK_DISPLAYS = ((INT_X - NOOK_DISPLAY_D, UMBRA_DOOR[1] + NOOK_DISPLAY_SET,
                  INT_X, UMBRA_DOOR[1] + NOOK_DISPLAY_SET + NOOK_DISPLAY_L),
                 (INT_X - NOOK_DISPLAY_D, UMBRA_DOOR[0] - NOOK_DISPLAY_SET - NOOK_DISPLAY_L,
                  INT_X, UMBRA_DOOR[0] - NOOK_DISPLAY_SET))   # framing the UMBRA bookcase door on the HWA side:
                                            # the glass case north of it, the tall plant group south
NOOK_RUG = (INT_X - CLEAR_PRIMARY, NOOK_DISPLAYS[1][1], INT_X, NOOK_DISPLAYS[0][3])   # the rug before the bookcase,
                                            # under the door's approach (walkable, not registered)
NOOK_BENCH = (INT_X - CHAIR_DEPTH, NOOK_DISPLAYS[0][3] + CLEAR_AISLE,
              INT_X, NOOK_DISPLAYS[0][3] + CLEAR_AISLE + 3 * SEAT_PITCH)   # the waiting bench along the bar-lounge
                                            # wall north of the glass case: three seats, as deep as a chair
HWA_CASE_D = NOOK_DISPLAY_D                 # HWA lower's lit glass cases off their wall (the soju and kimchi
                                            # fridges): as deep as the nook's glass case
AGING_CABINET_D = BACK_BAR_D                # the dry-aging cabinet off its wall: as deep as a back-bar, room for
                                            # hanging cuts in front of its salt-brick back
AGING_CABINET_L = 2 * SEAT_PITCH            # its length along the wall: two grill-table seats
SOJU_FRIDGE_L = NOOK_DISPLAY_L              # the soju and makgeolli fridge's length: as the nook's glass case
KIMCHI_FRIDGE_L = SEAT_PITCH                # the kimchi fridge's length: one grill-table seat, a single upright door
HWA_SHELF_D = 1.5                           # HWA's wall shelving off its wall: an onggi jar's depth
HWA_SCREEN_T = ROOM_WALL                    # slatted walnut screens: as thick as the private rooms' screens
HWA_PLANTER = NOOK_DISPLAY_D                # HWA planter box side, square: as deep as the nook's plant group
HWA_PIECE_GAP = 1                           # gap between neighbouring pieces on one wall (a room's sideboard and
                                            # the folding screens either side of it)
ROOM_SIDEBOARD_D = 2                        # private-room sideboards off the back wall: 4.7 left to the seat targets
BYEONGPUNG_D = 1                            # a six-panel folding screen standing in a zigzag off a back wall
HWA_INLAY_S = LOWER_TILE / 2                # the stair-foot floor inlay's side: half a slate tile
HOOD_R = 2.4                               # 6-seat hood radius
HOOD_R_SMALL = 2.0                          # 4-seat hood radius
GRILL_R = 0.58                              # grill radius as a fraction of the hood radius
TABLE_TOP_Z = 2.1                           # underside of the table top above its floor: clears a
                                            # seated R15's knees (seat +0.75) by 0.15
TABLE_TOP_T = 0.5
SEAT_Z = 1.2                                # chair seat top above its floor: a seated R15's feet
                                            # reach the floor
PEDESTAL_W = 1.6
HOOD_Z = (8.2, 12.2)                        # hood body above its floor; brass ring at the bottom edge
HOOD_RING_T = 0.4
COUNTER_Z = 3.6                             # host desk height; standing-table tops, kitchen work tops and the pass
BAR_SEAT_Z = COUNTER_Z - (TABLE_TOP_Z + TABLE_TOP_T - SEAT_Z)   # bar stool seat: a counter-height top sits as
                                            # far above it as a table top above a chair seat
FOOTREST_Z = COUNTER_Z - (TABLE_TOP_Z + TABLE_TOP_T)   # bar foot rail, BAR_SEAT_Z - SEAT_Z: the feet rest
                                            # where they would on a chair
KITCHEN_COUNTER_H = 4                       # kitchen counter wall and butcher-case top height
DJ_PLINTH = 1                               # DJ booth plinth height
SPEAKER_H = 12                              # tall speaker slab height
RAFT_T = 1
RAFT_REVEAL = 2                             # raft cut-out edge to the face of a column it wraps
VENT_W = 0.9                                # terrace vent, along the table axis
VENT_INSET = 0.6                            # vent end to table end
VENT_Z = 3.0                                # vent underside above the floor
VENT_T = 0.5
FIN_STEP = 6                                # facade fin pitch on the main-floor plan
FIN_DEPTH = 3.2
FIN_ANGLE = -25                             # plan yaw of every fin off its facade's outward normal
                                            # (degrees, counter-clockwise positive): the south fins
                                            # lean west, toward the dusk sun
PAVING = 8                                  # portal paving grid
SLAT_PITCH = 2                              # portal soffit oak slats
SLAT_DEPTH = 1.6
BALUSTRADE_INSET = 0.8                      # portal-end glass balustrade from the plate edge
BALUSTRADE_H = 3.5                          # glass balustrades (stair void, portal ends)
PANEL_OFFSET = 1.2                          # parked sliding panels sit this far inside the glass line
SLICE_SPAWN = (124, 97)                     # vertical slice's temporary spawn, main floor
SLICE_SPAWN_YAW = 180                       # plan yaw of the spawn: facing south
SOUTH_RAFT = (108, 34, 143, 94)
CORE_RAFT = (101, 142, 141, 168)            # core-side dining, between the core and the portal
NORTH_RAFTS = ((4, 172, 84, 236), (88, 172, 141, 236))   # north dining, west and east, joined between
                                            # the table columns at x 76 and 96; cut out around A3 and B3
WING_RAFT = (204, 4, 236, 236)              # one raft the length of the east wing, cut out around C1-C3
KITCHEN_RAFT = (4, 136, 34, 166)            # over the kitchen; its west edge clears the trough hood over the west counter
RAFTS = (SOUTH_RAFT, CORE_RAFT, *NORTH_RAFTS, WING_RAFT, KITCHEN_RAFT)
SOUTH_TABLE_X = (118, 136)
SOUTH_TABLE_Y = (44, 62, 80)
CORE_SIDE_TABLE_X = (113, 131)
CORE_SIDE_TABLE_Y = 155
NORTH_TABLE_X = (16, 36, 56, 76, 96, 116, 136)
NORTH_TABLE_Y = (182, 200)
BANQUETTE_TABLE_X = (40, 60, 80, 100)
BANQUETTE_DEPTH = 4
BANQUETTE = (34, PLATE - GLASS_IN - BANQUETTE_DEPTH, 106, PLATE - GLASS_IN)   # north banquette, against the glass
BANQUETTE_GAP = 1                           # banquette table top to the bench
BANQUETTE_TABLE_Y = BANQUETTE[1] - BANQUETTE_GAP - TABLE_DEPTH / 2
WING_TABLE_X = 220
WING_TABLE_Y = (40, 58, 76, 94, 146, 164, 182, 200)
HOST_DESK_W = 6
HOST_DESK_D = 2.5
HOST_DESK = (AXIS_X + 8, CORE[1] - HOST_DESK_D, AXIS_X + 8 + HOST_DESK_W, CORE[1])   # stone, against the core,
                                                                                       # east of the core door
DJ_CONSOLE = (AXIS_X - 10, 10, AXIS_X + 10, 15)                   # main floor, on the axis, back to the façade
DJ_BRASS_Y = DJ_CONSOLE[3] + 0.5            # brass line along the console front
DJ_SPEAKERS = ((AXIS_X - 15, 6, AXIS_X - 12, 12), (AXIS_X + 12, 6, AXIS_X + 15, 12))
DJ_SPOT = (AXIS_X, 7)                       # where the DJ stands, behind the console
DJ_BASE = (DJ_CONSOLE[0], DJ_SPEAKERS[0][1], DJ_CONSOLE[2], DJ_CONSOLE[3])   # DJ_PLINTH-high plinth under the
                                            # console and the DJ's spot, between the speakers (not drawn)
DJ_FRONT = (AXIS_X, 22)                     # the hall in front of the booth (primary-route target)
STAND_X = (AXIS_X - 16, AXIS_X + 16)        # hall standing tables, 2 x 2 about the axis (centre x)
STAND_Y = (24, 36)                          # (centre y): 12 clear of the stair void, footprints on the 4-grid
STAND_TOP = 4                               # dark-stone top, square
STAND_REACH = 2                             # standing guests' reach beyond the top, each side
LOUNGE_Y = (52, 80)                         # main-floor lounge groups south-west of the hall (centre y)
LOUNGE_SOFA_X = ((6, 9), (17, 20))          # the two facing sofas of a group (x ranges)
LOUNGE_SOFA_HALF = 8                        # sofa half-length (north-south)
LOUNGE_TABLE_X = (10.5, 15.5)               # low table between the sofas (x range)
LOUNGE_TABLE_HALF = 5
LOUNGE_SOFA_H = 2.4                         # low sofa: back top above the floor
LOUNGE_TABLE_H = 1.4                        # low lounge table: top above the floor
LOUNGE_PLINTH = 6                           # raw-stone tree plinth between the two lounge groups (side)
LOUNGE_TREE = ((LOUNGE_SOFA_X[0][0] + LOUNGE_SOFA_X[1][1]) / 2, (LOUNGE_Y[0] + LOUNGE_Y[1]) / 2)   # plinth centre
PLANTER_X = (191, 198)                      # portal planters on the lawn's east side (x range)
PLANTER_Y = ((14, 40), (46, PORTAL_DOOR[0] - 6), (WING_DOOR[1] + 2, 136), (142, 194), (200, 226))
PLANTER_BAY = 16                            # target length of one planter bay (along y)
PLANTER_GAP = 2                             # gap between neighbouring bays of one run
PLANTER_H = 3                               # planter trough height (rim above the floor)
PLANTER_BAYS = [(PLANTER_X[0], e[k], PLANTER_X[1], e[k + 1] - PLANTER_GAP)
                for (a, b) in PLANTER_Y
                for n in [math.ceil((b - a + PLANTER_GAP) / (PLANTER_BAY + PLANTER_GAP))]
                for e in [[a + round(k * (b - a + PLANTER_GAP) / n) for k in range(n + 1)]]
                for k in range(n)]          # each run split into n near-equal bays on whole studs, PLANTER_GAP apart
LOUNGER_X = (150, 157, 164, 171, 178)       # garden-lounge loungers at both portal ends (centre x)
LOUNGER_ROWS = ((222, 230), (10, 18))       # north and south lounger rows (y ranges)
LOUNGER_HALF = 1.6                          # lounger half-width
LOUNGER_TABLE_HALF = 1.5                    # a lounger side table's half side (square, top at LOUNGE_TABLE_H): wide enough
                                            # that its legs stand clear of an umbrella's stone base (Kit asserts it)
LOUNGER_TABLE_X = tuple((LOUNGER_X[g] + LOUNGER_X[g + 1]) / 2 for g in range(len(LOUNGER_X) - 1))
                                            # side tables' centre x: one in each gap between loungers, in each row at
                                            # the row's middle y, so an umbrella gap's pole stands through its centre
TERRACE_Y = (64, 84, 124, 144, 164, 184)
CABANA_Y = (66, 120, 174)
CABANA = 12                                 # cabana footprint side and height
CABANA_BAND = 1                             # depth of the cabana's top band
LAWN_RISE = 0.6

# --- 5c3: extras ---
# Main-floor and portal extras (phase 5c3, brief 08 §2 items 8 and 10): positions and walk targets only; the
# pieces' own dimensions belong in Kit.Detail. Drawn, registered and reported by extras_main / extras_report.
MEAT_FRIDGE = (HOST_DESK[2] + HWA_PIECE_GAP, HOST_DESK[1], HOST_DESK[2] + HWA_PIECE_GAP + AGING_CABINET_L, CORE[1])
                                            # G3: the lit meat display fridge beside the host desk, as deep as the
                                            # desk (so the desk's width-12 target keeps its 6), as long as HWA's
                                            # dry-aging cabinet, a piece gap east of the desk
WAIT_SOFA_D = LOUNGE_SOFA_X[0][1] - LOUNGE_SOFA_X[0][0]   # the waiting lounge's sofa and armchairs: as deep as
                                            # the hall lounge's sofas
WAIT_TABLE_D = LOUNGE_TABLE_X[1] - LOUNGE_TABLE_X[0]     # its coffee table, the hall lounge's low table turned
                                            # east-west (2 x LOUNGE_TABLE_HALF long, this deep)
WAIT_GAP = LOUNGE_TABLE_X[0] - LOUNGE_SOFA_X[0][1]       # seat front to table: as in the hall lounge
WAIT_LOUNGE = (WORDMARK[2] - 2 * LOUNGE_TABLE_HALF - 2 * (WAIT_GAP + WAIT_SOFA_D),
               CORE[1] - WAIT_SOFA_D - WAIT_GAP - WAIT_TABLE_D, WORDMARK[2], CORE[1])
                                            # item 8: the waiting lounge in front of the wordmark, west of the core
                                            # door: a sofa against the core face, the coffee table before it and an
                                            # armchair at each end facing across it; it ends under the wordmark's east
                                            # end (the door's jamb 2 beyond) and stays 6 off the stair-top target
COFFEE_BAR = (CORE[0] - HOST_DESK_D, CORE[1] + HWA_PIECE_GAP, CORE[0], CORE[1] + HWA_PIECE_GAP + 3 * SEAT_PITCH)
                                            # C9 (with the C2-C5 drinks kit if chosen): the coffee and tea bar on the
                                            # core's west face beside the waiting lounge, as deep as the host desk,
                                            # three grill-table seats long; its back panel takes the mirror
WINE_WALL = (CORE[2], CROSS[1] + CROSS_SPAN / 2, CORE[2] + NOOK_DISPLAY_D, CORE[3] - CORE_WALL)
                                            # G7: the lit wine wall on the core's east face, facing core-side dining:
                                            # as deep as HWA's glass case, from the centre column's north end (the
                                            # 12-wide route beside the cross untouched) to the core's wall line
HALL_PLANTERS = tuple((c[0] + CHANNEL_CUBE_INSET, VOID[3], c[2] - CHANNEL_CUBE_INSET, VOID[3] + HWA_PLANTER)
                      for c in CHANNELS)
                                            # stone planters (a small tree and ferns) at the head of each water
                                            # channel, north of the void's edge: the cube row's width, so the void
                                            # lanes keep their 12.00 built (cubes to the balustrade shoe), and HWA's
                                            # planter side deep; the east one, any wider or deeper, pinches the hall's
                                            # 12-wide way to the portal lane against the centre column's south arm
VASE_PLINTHS = tuple((x - HWA_PLANTER / 2, VOID[3] + HWA_PLANTER, x + HWA_PLANTER / 2, VOID[3] + 2 * HWA_PLANTER)
                     for x in [FLIGHT_W[1][0] + (k + 0.5) * (FLIGHT_W[1][1] - FLIGHT_W[1][0]) / 3 for k in range(3)])
                                            # three celadon vases on plinths along the void's north rail over the east
                                            # flight, facing the core door: HWA's planter side, a plinth's side off the void's
                                            # edge, clear of the balustrade's shoe (Kit.Detail.SHOE_D)
CHANNEL_LANTERN_Y = (CHANNEL_CUBE_Y[0] + CHANNEL_CUBE_STEP / 2, CHANNEL_CUBE_Y[-1] - CHANNEL_CUBE_STEP / 2)
                                            # G5: a stone lantern (seokdeung) standing in each channel between the two
                                            # end pairs of cubes, inside the cube rows' line so no lane changes
CHANNEL_LANTERNS = tuple(((c[0] + c[2]) / 2 - PEDESTAL_W / 2, y - PEDESTAL_W / 2,
                          (c[0] + c[2]) / 2 + PEDESTAL_W / 2, y + PEDESTAL_W / 2)
                         for c in CHANNELS for y in CHANNEL_LANTERN_Y)
TERRACE_PITCH = TERRACE_Y[1] - TERRACE_Y[0]
HEATERS = tuple((TERRACE_X, y) for y in (TERRACE_Y[0] - TERRACE_PITCH / 2,
                                          *[(a + b) / 2 for a, b in zip(TERRACE_Y, TERRACE_Y[1:]) if b - a == TERRACE_PITCH],
                                          TERRACE_Y[-1] + TERRACE_PITCH / 2))
                                            # terrace patio heaters (centres), one per grill, on the row's axis at
                                            # the tables' unseated ends, a pedestal square each
GAME_TABLE = (CABANA_X, (CABANA_Y[1] + CABANA_Y[2]) / 2)   # the low game table on the lawn (centre), midway between
                                            # the two northern cabanas, clear of the door-to-door crossing
GAME_TABLE_S = SEAT_PITCH                   # its top's side: one floor cushion on each side
GAME_CUSHION = CHAIR_W                      # its floor cushions' side: as HWA's (FLOOR_CUSHION, a chair's width)
GAME_REACH = round(GAME_TABLE_S / 2 + CHAIR_GAP + GAME_CUSHION, 2)   # table centre to the cushions' outer edge
LEAN_D = ROOM_WALL                          # the lean rail on the portal-end balustrades: a ledge as deep as a
                                            # room screen, at BALUSTRADE_H
LEAN_RAILS = ((INT_X, BALUSTRADE_INSET, PORTAL_X1, BALUSTRADE_INSET + LEAN_D),
              (INT_X, round(PLATE - BALUSTRADE_INSET - LEAN_D, 2), PORTAL_X1, PLATE - BALUSTRADE_INSET))
TELESCOPE_X = tuple(LOUNGER_X[-1] + k * (LOUNGER_X[1] - LOUNGER_X[0]) for k in (1, 2))
                                            # viewing telescopes at both open ends east of the loungers, on the
                                            # loungers' pitch, against the lean rail
TELESCOPES = tuple((x, round(y, 2)) for x in TELESCOPE_X
                   for y in (BALUSTRADE_INSET + LEAN_D + PEDESTAL_W / 2, PLATE - BALUSTRADE_INSET - LEAN_D - PEDESTAL_W / 2))
CART_Y = (BENCH_ROWS[0][1] + CLEAR_AISLE, PLANTER_Y[1][0])   # the terrace drinks cart's y range: an aisle off the south
                                            # bench to the planter break
CART_STRIP = (PLANTER_X[0] - 4.5, CART_Y[0], PLANTER_X[0], CART_Y[1])   # bartender work strip against the planters,
                                            # 4.5 wide: room for the path agent (2 x Kit.Npc.AgentRadius) between the
                                            # counter and the canopy frame's shoes at its ends (Service.cart asserts
                                            # it; a literal here as this script has no Kit)
CART_COUNTER = (CART_STRIP[0] - 4, CART_Y[0], CART_STRIP[0], CART_Y[1])   # counter, 4 deep, its long axis north-south
CART_STOOL_X = CART_COUNTER[0] - BAR_STOOL_SET   # stool centres (x), standing off the counter's west face
CART_RECT = (CART_STOOL_X - STOOL_HALF, CART_Y[0], PLANTER_X[0], CART_Y[1])   # whole footprint: stools, counter, strip
PINE_BAYS = tuple(i for i, b in enumerate(PLANTER_BAYS) if b[3] == PLANTER_Y[1][1] or b[1] == PLANTER_Y[2][0])
                                            # J4: the two trough bays flanking the openings' break take pines
                                            # (0-based indices into PLANTER_BAYS; Luau bay i + 1)
HERB_BAY = PINE_BAYS[0] - 1                 # J4: the bay south of them becomes the kitchen's herb garden


def extras_main(v):
    """The 5c3 extras on the main floor and the portal: drawn, registered and given walk targets."""
    out = []
    L = lambda *a, **k: out.append(v.text(*a, **k))
    r = MEAT_FRIDGE
    out.append(v.rect(*r, fill="#f2d9c4", stroke=EMBER, stroke_width=1))
    reg("main", "meat display fridge", *r)
    L((r[0] + r[2]) / 2, r[1] - 2.2, "MEAT", size=7, weight=700, fill="#9a4f25", spacing=1)
    x0, y0, x1, y1 = WAIT_LOUNGE
    west = x1 == CORE[0]                    # option C stands against the core's west face, facing west
    if west:
        out.append(v.rect(x1 - WAIT_SOFA_D, y0 + WAIT_SOFA_D + WAIT_GAP, x1, y1 - WAIT_SOFA_D - WAIT_GAP,
                          fill="#efe7d8", stroke=INK, stroke_width=1))
        out.append(v.rect(x0, y0 + WAIT_SOFA_D + WAIT_GAP, x0 + WAIT_TABLE_D, y1 - WAIT_SOFA_D - WAIT_GAP,
                          fill=OAK, stroke=INK, stroke_width=1))
        for (a, b) in ((y0, y0 + WAIT_SOFA_D), (y1 - WAIT_SOFA_D, y1)):
            out.append(v.rect(x0, a, x0 + WAIT_SOFA_D, b, fill="#efe7d8", stroke=INK, stroke_width=1))
        pt = (x0 - CLEAR_AISLE / 2, (y0 + y1) / 2)
    else:
        out.append(v.rect(x0 + WAIT_SOFA_D + WAIT_GAP, y1 - WAIT_SOFA_D, x1 - WAIT_SOFA_D - WAIT_GAP, y1,
                          fill="#efe7d8", stroke=INK, stroke_width=1))
        out.append(v.rect(x0 + WAIT_SOFA_D + WAIT_GAP, y0, x1 - WAIT_SOFA_D - WAIT_GAP, y0 + WAIT_TABLE_D,
                          fill=OAK, stroke=INK, stroke_width=1))
        for (a, b) in ((x0, x0 + WAIT_SOFA_D), (x1 - WAIT_SOFA_D, x1)):
            out.append(v.rect(a, y0, b, y0 + WAIT_SOFA_D, fill="#efe7d8", stroke=INK, stroke_width=1))
        pt = ((x0 + x1) / 2, y0 - CLEAR_AISLE / 2)
    reg("main", "waiting lounge", x0, y0, x1, y1)
    target("main", "waiting lounge", [pt])
    r = COFFEE_BAR
    out.append(v.rect(*r, fill=OAK, stroke=INK, stroke_width=1))
    out.append(v.line(r[0], r[1], r[0], r[3], stroke=BRASS, stroke_width=1.4) if r[2] == CORE[0]
               else v.line(r[0], r[1], r[2], r[1], stroke=BRASS, stroke_width=1.4))
    reg("main", "coffee bar", *r)
    face = "W" if r[2] == CORE[0] else "S"
    target("main", "coffee bar", [front_point(r, face)])
    L(r[0] - 3.2 if face == "W" else (r[0] + r[2]) / 2, (r[1] + r[3]) / 2 if face == "W" else r[1] - 2.2,
      "COFFEE", size=7, weight=700, spacing=1, rotate=-90 if face == "W" else 0)
    r = WINE_WALL
    out.append(v.rect(*r, fill="#c9d9de", stroke=WALNUT, stroke_width=1.2))
    for yy in range(int(r[1]) + 2, int(r[3]), 2):
        out.append(v.line(r[0], yy, r[2], yy, stroke=WALNUT, stroke_width=0.6))
    reg("main", "wine wall", *r)
    target("main", "wine wall", [front_point(r, "E")])
    L(r[2] + 2.4, (r[1] + r[3]) / 2, "WINE WALL", size=7, weight=700, fill=WALNUT, spacing=1, rotate=-90)
    for r in HALL_PLANTERS:
        out.append(v.rect(*r, fill="url(#conc_lt)", stroke=INK, stroke_width=1))
        out.append(v.circle((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, 0.9, fill="#86a465", stroke="#4f6b3b",
                            stroke_width=0.8))
        reg("main", "hall planter", *r)
    for r in VASE_PLINTHS:
        out.append(v.rect(*r, fill=STONE_LO, stroke=INK, stroke_width=0.8))
        out.append(v.circle((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, 0.6, fill="#9fb8a0"))
        reg("main", "vase plinth", *r)
    for r in CHANNEL_LANTERNS:
        out.append(v.rect(*r, fill=STONE_LO, stroke=BLACK, stroke_width=0.8))
        reg("main", "channel lantern", *r, kind="solid")
    h = PEDESTAL_W / 2
    for (x, y) in HEATERS:
        out.append(v.rect(x - h, y - h, x + h, y + h, fill=BLACK))
        out.append(v.circle(x, y, h * 1.6, fill="none", stroke=EMBER, stroke_width=0.8))
        reg("main", "patio heater", x - h, y - h, x + h, y + h)
    gx, gy = GAME_TABLE
    g, t = GAME_REACH, GAME_TABLE_S / 2
    for (dx, dy) in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        cx_, cy_ = gx + dx * (g - GAME_CUSHION / 2), gy + dy * (g - GAME_CUSHION / 2)
        out.append(v.rect(cx_ - GAME_CUSHION / 2, cy_ - GAME_CUSHION / 2, cx_ + GAME_CUSHION / 2,
                          cy_ + GAME_CUSHION / 2, fill="#efe7d8", stroke=INK, stroke_width=0.8))
    out.append(v.rect(gx - t, gy - t, gx + t, gy + t, fill=OAK, stroke=INK, stroke_width=1))
    reg("main", "lawn game table", gx - g, gy - g, gx + g, gy + g)
    for pt in ((gx, gy + g + CLEAR_AISLE / 2), (gx, gy - g - CLEAR_AISLE / 2), (gx - g - CLEAR_AISLE / 2, gy)):
        target("main", "lawn game table", [pt])
    for r in LEAN_RAILS:
        out.append(v.rect(*r, fill=OAK, stroke=INK, stroke_width=0.6))
        reg("main", "lean rail", *r)
    for (x, y) in TELESCOPES:
        out.append(v.rect(x - h, y - h, x + h, y + h, fill=BRASS, stroke=INK, stroke_width=0.8))
        reg("main", "telescope", x - h, y - h, x + h, y + h)
        target("main", "telescope", [(x, y + (h + CLEAR_AISLE / 2) * (1 if y < PLATE / 2 else -1))])
    cs, cc = CART_STRIP, CART_COUNTER
    out.append(v.rect(*cs, fill=LIGHT, opacity="0.45", stroke=INK, stroke_width=0.6))
    out.append(v.rect(*cc, fill=WALNUT, stroke=INK, stroke_width=1))
    out.append(v.line(cc[0] + 0.4, cc[1], cc[0] + 0.4, cc[3], stroke="#f4f6f8", stroke_width=1.2))
    for y in pitch_row(CART_Y[0], CART_Y[1], STOOL_PITCH):
        out.append(v.rect(CART_STOOL_X - STOOL_HALF, y - STOOL_HALF, CART_STOOL_X + STOOL_HALF, y + STOOL_HALF,
                          fill="#8a7560", stroke=INK, stroke_width=0.6))
    reg("main", "drinks cart", *CART_RECT)
    target("main", "drinks cart", [front_point(CART_RECT, "W")])
    L((cc[0] + cc[2]) / 2, (CART_Y[0] + CART_Y[1]) / 2, "drinks cart", size=7, weight=700, fill=PAPER, spacing=0.5,
      rotate=-90, halo=False)
    for i in PINE_BAYS:
        b = PLANTER_BAYS[i]
        out.append(v.circle((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, 1.2, fill="#3f5a33"))
    b = PLANTER_BAYS[HERB_BAY]
    out.append(v.rect(b[0] + 1, b[1] + 1, b[2] - 1, b[3] - 1, fill="none", stroke=OAK, stroke_width=1.2,
                      stroke_dasharray="2 1.5"))
    return out


def extras_report():
    """The 5c3 extras' measured clearances: each piece's nearest registered neighbour on its floor (the script has
    no furniture-to-furniture check), and the named pairs that bind them."""
    mine = ("meat display fridge", "waiting lounge", "coffee bar", "wine wall", "hall planter", "vase plinth",
            "channel lantern", "kitchen pantry rack", "patio heater", "lawn game table", "lean rail", "telescope", "drinks cart")
    items = [o for o in OBST if o[0] == "main"]
    print("extras: nearest free-standing neighbour (walls, glass, water and the core with its contents left out)")
    seen = set()
    for o in items:
        if o[1] not in mine or o[1] in seen:
            continue
        same = [p for p in items if p[1] == o[1]]
        best = min(((rect_gap(p[3:], q[3:]), q[1]) for p in same for q in items
                    if q[1] != o[1] and q[2] != "solid" and q[1] != "core"
                    and not (CORE[0] <= q[3] and q[5] <= CORE[2] and CORE[1] <= q[4] and q[6] <= CORE[3])),
                   default=(0, "-"))
        seen.add(o[1])
        print(f"  {o[1]:22} {best[0]:5.1f}  to {best[1]}")
    def pt_gap(pt, names):
        return min(math.hypot(max(0, q[3] - pt[0], pt[0] - q[5]), max(0, q[4] - pt[1], pt[1] - q[6]))
                   for q in items if q[1] in names)
    tgt = {t[1]: t[2][0] for t in TARGETS if t[0] == "main"}
    pairs = []
    if "WAIT_LOUNGE" in globals():
        pairs.append(("waiting lounge ↔ stair-top target", pt_gap(tgt["stair top"], ("waiting lounge",)),
                      CLEAR_PRIMARY / 2))
        pairs.append(("waiting lounge ↔ kitchen (passage mouth)", KITCHEN[1] - WAIT_LOUNGE[3], CLEAR_AISLE)
                     if WAIT_LOUNGE[2] == CORE[0] else
                     ("waiting lounge ↔ core door jamb", CORE_DOOR[0] - WAIT_LOUNGE[2], 0))
    pairs.append(("meat fridge ↔ host-desk target", pt_gap(tgt["host desk"], ("meat display fridge",)),
                  CLEAR_PRIMARY / 2))
    if "COFFEE_BAR" in globals():
        pairs.append(("coffee bar ↔ stair-top target", pt_gap(tgt["stair top"], ("coffee bar",)), CLEAR_PRIMARY / 2))
    if "WINE_WALL" in globals():
        east = [q[3:] for q in OBST if q[0] == "main" and q[2] != "solid" and q[3] >= WINE_WALL[2]
                and q[4] < WINE_WALL[3] and q[6] > WINE_WALL[1]]   # every piece east of it in its band, raised
                                            # floors included: whatever the core-side layout is
        if east:
            pairs.append(("wine wall ↔ nearest piece east (route north)", min(rect_gap(WINE_WALL, t) for t in east),
                          CLEAR_PRIMARY))
    if "HALL_PLANTERS" in globals():
        pairs.append(("hall planters ↔ stair-top target", pt_gap(tgt["stair top"], ("hall planter",)),
                      CLEAR_PRIMARY / 2))
        cubes = (VOID[0] - (CHANNELS[0][2] - CHANNEL_CUBE_INSET), CHANNELS[1][0] + CHANNEL_CUBE_INSET - VOID[2])
        pairs.append(("west head planter ↔ stair void (as the cube rows)", VOID[0] - HALL_PLANTERS[0][2], round(cubes[0], 2)))
        pairs.append(("stair void ↔ east head planter (as the cube rows)", HALL_PLANTERS[1][0] - VOID[2], round(cubes[1], 2)))
        pairs.append(("vase plinths ↔ host-desk target", pt_gap(tgt["host desk"], ("vase plinth",)),
                      CLEAR_PRIMARY / 2))
        arm = (CROSS[0] - CROSS_ARM / 2, CROSS[1] - CROSS_SPAN / 2, CROSS[0] + CROSS_ARM / 2, CROSS[1] + CROSS_SPAN / 2)
        pairs.append(("east head planter ↔ centre column's south arm (way to the portal)",
                      rect_gap(HALL_PLANTERS[1], arm), CLEAR_PRIMARY))
    if "PANTRY_RACK" in globals():
        pairs.append(("kitchen east aisle at the pantry rack", PANTRY_RACK[0] - KITCHEN_ISLAND[2], CLEAR_AISLE))
    if "GAME_TABLE" in globals():
        cab = [q[3:] for q in items if q[1] == "cabana"]
        gx, gy = GAME_TABLE
        gr = (gx - GAME_REACH, gy - GAME_REACH, gx + GAME_REACH, gy + GAME_REACH)
        west = [q[5] for q in items if q[1] == "terrace grill" and q[5] <= gr[0]]
        lng = [q[3:] for q in items if q[1] == "loungers"]
        tel = [(x - PEDESTAL_W / 2, y - PEDESTAL_W / 2, x + PEDESTAL_W / 2, y + PEDESTAL_W / 2) for (x, y) in TELESCOPES]
        if cab:
            pairs.append(("game table ↔ cabanas", min(rect_gap(gr, c) for c in cab), CLEAR_AISLE))
        if west:
            pairs.append(("game table ↔ terrace chairs (lawn lane)", gr[0] - max(west), CLEAR_AISLE))
        if lng:
            pairs.append(("telescopes ↔ loungers", min(rect_gap(t, q) for t in tel for q in lng), CLEAR_AISLE))
            pairs.append(("loungers ↔ lean rail", min(rect_gap(r, q) for r in LEAN_RAILS for q in lng), CLEAR_AISLE))
    if "CART_RECT" in globals():
        def cart_gap(names):
            return min(rect_gap(CART_RECT, q[3:]) for q in items if q[1] in names)
        pairs.append(("drinks cart ↔ bench", cart_gap(("bench",)), CLEAR_AISLE))
        pairs.append(("drinks cart ↔ planters", cart_gap(("planter",)), 0))
        pairs.append(("drinks cart ↔ cabana", cart_gap(("cabana",)), CLEAR_AISLE))
        pairs.append(("drinks cart ↔ loungers", cart_gap(("loungers",)), CLEAR_AISLE))
    for label, g, need in pairs:
        print(f"  {'ok ' if g >= need - 1e-6 else 'LOW'} {g:5.1f} (need {need:2})  {label}")
# --- end 5c3 ---


def attrs(a):
    out = []
    for k, v in a.items():
        out.append(f'{k.rstrip("_").replace("_", "-")}="{v}"')
    return " ".join(out)


class View:
    """Maps stud coordinates (x, y-up) onto sheet pixels."""

    def __init__(self, ox, oy, sc, top=PLATE):
        self.ox, self.oy, self.sc, self.top = ox, oy, sc, top

    def X(self, x):
        return self.ox + x * self.sc

    def Y(self, y):
        return self.oy + (self.top - y) * self.sc

    def rect(self, x0, y0, x1, y1, **a):
        return (f'<rect x="{self.X(min(x0, x1)):.2f}" y="{self.Y(max(y0, y1)):.2f}" '
                f'width="{abs(x1 - x0) * self.sc:.2f}" height="{abs(y1 - y0) * self.sc:.2f}" {attrs(a)}/>')

    def circle(self, x, y, r, **a):
        return f'<circle cx="{self.X(x):.2f}" cy="{self.Y(y):.2f}" r="{r * self.sc:.2f}" {attrs(a)}/>'

    def line(self, x0, y0, x1, y1, **a):
        return (f'<line x1="{self.X(x0):.2f}" y1="{self.Y(y0):.2f}" '
                f'x2="{self.X(x1):.2f}" y2="{self.Y(y1):.2f}" {attrs(a)}/>')

    def poly(self, pts, **a):
        p = " ".join(f"{self.X(x):.2f},{self.Y(y):.2f}" for x, y in pts)
        return f'<polygon points="{p}" {attrs(a)}/>'

    def text(self, x, y, t, size=12, anchor="middle", weight=500, fill=INK, spacing=1.2,
             rotate=0, halo=True):
        X, Y = self.X(x), self.Y(y)
        tr = f' transform="rotate({rotate} {X:.2f} {Y:.2f})"' if rotate else ""
        h = f' stroke="{PAPER}" stroke-width="3.5" paint-order="stroke" stroke-linejoin="round"' if halo else ""
        return (f'<text x="{X:.2f}" y="{Y:.2f}" font-family="{FONT}" font-size="{size}" '
                f'font-weight="{weight}" fill="{fill}" text-anchor="{anchor}" '
                f'dominant-baseline="middle" letter-spacing="{spacing}"{h}{tr}>{escape(t)}</text>')


def stext(x, y, t, size=12, anchor="start", weight=500, fill=INK, spacing=1.0):
    return (f'<text x="{x}" y="{y}" font-family="{FONT}" font-size="{size}" font-weight="{weight}" '
            f'fill="{fill}" text-anchor="{anchor}" letter-spacing="{spacing}">{escape(t)}</text>')


DEFS = f"""
<defs>
  <pattern id="conc" patternUnits="userSpaceOnUse" width="7" height="7" patternTransform="rotate(45)">
    <rect width="7" height="7" fill="#bdb5a8"/>
    <line x1="0" y1="0" x2="0" y2="7" stroke="#8f877b" stroke-width="1.1"/>
  </pattern>
  <pattern id="conc_lt" patternUnits="userSpaceOnUse" width="7" height="7" patternTransform="rotate(45)">
    <rect width="7" height="7" fill="#dcd5ca"/>
    <line x1="0" y1="0" x2="0" y2="7" stroke="#b3ab9f" stroke-width="0.9"/>
  </pattern>
  <pattern id="mech" patternUnits="userSpaceOnUse" width="10" height="10">
    <rect width="10" height="10" fill="#e3ddd3"/>
    <path d="M0,10 L10,0 M0,0 L10,10" stroke="#c4bcaf" stroke-width="0.8"/>
  </pattern>
  <pattern id="lawn" patternUnits="userSpaceOnUse" width="6" height="6">
    <rect width="6" height="6" fill="{LAWN}"/>
    <circle cx="1.5" cy="1.5" r="0.7" fill="#93ab6c"/><circle cx="4.5" cy="4.5" r="0.7" fill="#93ab6c"/>
  </pattern>
  <pattern id="deck" patternUnits="userSpaceOnUse" width="9" height="9" patternTransform="rotate(45)">
    <rect width="9" height="9" fill="#9d958a"/>
    <line x1="0" y1="0" x2="0" y2="9" stroke="#6f685f" stroke-width="1.3"/>
  </pattern>
  <linearGradient id="shaft_v" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{LIGHT}" stop-opacity="0.55"/>
    <stop offset="1" stop-color="{LIGHT}" stop-opacity="1"/>
  </linearGradient>
  <filter id="glow" x="-80%" y="-80%" width="260%" height="260%">
    <feGaussianBlur stdDeviation="7"/>
  </filter>
  <marker id="arr" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
    <path d="M0,0 L10,5 L0,10 z" fill="{INK}"/>
  </marker>
  <marker id="arr_faint" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="8" markerHeight="8" orient="auto">
    <path d="M0,0 L10,5 L0,10 z" fill="{GLASS}"/>
  </marker>
</defs>
"""


# ---------------------------------------------------------------- clearance registry
OBST = []                                   # (level, name, kind, x0, y0, x1, y1) footprints


def reg(level, name, x0, y0, x1, y1, kind="item"):
    OBST.append((level, name, kind, min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)))


SECTORS = []                                # (level, name, kind, (cx, cy, r0, r1, a0, a1)) round footprints: annular
                                            # sectors, r0 to r1 from (cx, cy), a0 to a1 degrees counter-clockwise from
                                            # east (a1 - a0 >= 360 is a whole ring; r0 0 a disc)


def reg_sector(level, name, sector, kind="item"):
    SECTORS.append((level, name, kind, sector))


def sector_dist(px, py, sec):
    """Exact plan distance from (px, py) to an annular sector (0 on or inside it). Within its angles the nearest
    point is on the arc at the point's own angle; outside them (in the gap) it is on one of the two end edges."""
    cx, cy, r0, r1, a0, a1 = sec
    dx, dy = px - cx, py - cy
    d = math.hypot(dx, dy)
    if a1 - a0 >= 360 or (math.degrees(math.atan2(dy, dx)) - a0) % 360 <= a1 - a0:
        return max(0.0, r0 - d, d - r1)
    best = math.inf
    for a in (a0, a1):
        ux, uy = math.cos(math.radians(a)), math.sin(math.radians(a))
        t = min(max(dx * ux + dy * uy, r0), r1)          # along the end edge, clamped to its radii
        best = min(best, math.hypot(dx - t * ux, dy - t * uy))
    return best


def sector_outline(sec, step=2):
    """Points round an annular sector's outline (a disc or a whole ring: its outer circle), step degrees apart."""
    cx, cy, r0, r1, a0, a1 = sec
    whole = a1 - a0 >= 360
    n = max(2, math.ceil((a1 - a0) / step))
    arc = [a0 + (a1 - a0) * k / n for k in range(n + 1)]
    out = [(cx + r1 * math.cos(math.radians(a)), cy + r1 * math.sin(math.radians(a))) for a in arc]
    if not whole:
        out += [(cx + r0 * math.cos(math.radians(a)), cy + r0 * math.sin(math.radians(a))) for a in reversed(arc)]
    return out


def sector_rect_gap(sec, r):
    """Plan distance between an annular sector and a rect (x0, y0, x1, y1): its outline sampled every quarter
    degree against the rect, and the rect's corners against it (exact to a few thousandths at booth radii)."""
    x0, y0, x1, y1 = r
    pts = sector_outline(sec, 0.25)
    g = min(math.hypot(max(0, x0 - x, x - x1), max(0, y0 - y, y - y1)) for (x, y) in pts)
    return min([g] + [sector_dist(x, y, sec) for x in (x0, x1) for y in (y0, y1)])


def lounge_booth(cx, cy, open_deg):
    """A bar-lounge booth's footprint: its banquette (seat front to the back's outer face, LOUNGE_BOOTH_WRAP round
    from the far edge of its gap, the gap centred on open_deg) and its round table."""
    a0 = open_deg + (360 - LOUNGE_BOOTH_WRAP) / 2
    return ((cx, cy, LOUNGE_BOOTH_FRONT_R, LOUNGE_BOOTH_R, a0, a0 + LOUNGE_BOOTH_WRAP),
            (cx, cy, 0, LOUNGE_BOOTH_TABLE_R, 0, 360))


def channel_cubes(ch):
    """The stone cube rects (x0, y0, x1, y1) of one water channel."""
    a, _, c, _ = ch
    return [(a + CHANNEL_CUBE_INSET, yy - CHANNEL_CUBE / 2, c - CHANNEL_CUBE_INSET, yy + CHANNEL_CUBE / 2)
            for yy in CHANNEL_CUBE_Y]


CHANNEL_CUBES = [cube for ch in CHANNELS for cube in channel_cubes(ch)]   # both channels' cubes, exported for the build


def table_bbox(cx, cy, rot=False, sides=(True, True), seats=6):
    per = seats // 2
    length, depth = SEAT_PITCH * per, (TABLE_DEPTH if per == 3 else TABLE_DEPTH_SMALL)
    w, h = (depth, length) if rot else (length, depth)
    reach = CHAIR_GAP + CHAIR_DEPTH
    if rot:
        return (cx - w / 2 - (reach if sides[1] else 0), cy - h / 2,
                cx + w / 2 + (reach if sides[0] else 0), cy + h / 2)
    return (cx - w / 2, cy - h / 2 - (reach if sides[1] else 0),
            cx + w / 2, cy + h / 2 + (reach if sides[0] else 0))


TARGETS = []                                # (level, name, [(x, y) alternatives], width needed)


def target(level, name, pts, width=CLEAR_AISLE):
    TARGETS.append((level, name, pts, width))


def front_point(r, face, width=CLEAR_AISLE):
    """A wall piece's approach target: the point half the width off the middle of its open face (r is x0, y0, x1,
    y1; face is the way the open face looks: N, E, S or W)."""
    x0, y0, x1, y1 = r
    g = width / 2
    return {"N": ((x0 + x1) / 2, y1 + g), "S": ((x0 + x1) / 2, y0 - g),
            "E": (x1 + g, (y0 + y1) / 2), "W": (x0 - g, (y0 + y1) / 2)}[face]


def table(v, level, name, cx, cy, **k):
    rot, sides = k.get("rot", False), k.get("sides", (True, True))
    x0, y0, x1, y1 = table_bbox(cx, cy, rot, sides, k.get("seats", 6))
    reg(level, name, x0, y0, x1, y1)
    gap = CLEAR_AISLE / 2
    if rot:
        pts = [(x1 + gap, cy)] if sides[0] else []
        pts += [(x0 - gap, cy)] if sides[1] else []
    else:
        pts = [(cx, y1 + gap)] if sides[0] else []
        pts += [(cx, y0 - gap)] if sides[1] else []
    for pt in pts:                          # every seated side must be reachable, not just one
        target(level, name, [pt])
    return grill_table(v, cx, cy, **k)


def wall_with_openings(level, x0, y0, x1, y1, openings, horizontal):
    """Register a straight wall/glass strip as solid, leaving the given (a, b) openings."""
    a0, a1 = (x0, x1) if horizontal else (y0, y1)
    cuts = sorted(openings)
    pos = a0
    for (o0, o1) in cuts + [(a1, a1)]:
        if o0 > pos:
            if horizontal:
                reg(level, "wall", pos, y0, o0, y1, kind="solid")
            else:
                reg(level, "wall", x0, pos, x1, o0, kind="solid")
        pos = max(pos, o1)


# ---------------------------------------------------------------- shared furniture
def grill_table(v, cx, cy, rot=False, sides=(True, True), hood="ring", seats=6):
    """Stone-top grill table, seats/2 chairs per long side. rot=True turns the long axis north-south."""
    per = seats // 2
    length, depth = SEAT_PITCH * per, (TABLE_DEPTH if per == 3 else TABLE_DEPTH_SMALL)
    w, h = (depth, length) if rot else (length, depth)
    offs = [(i - (per - 1) / 2) * SEAT_PITCH for i in range(per)]
    out = []
    lw = max(0.5, v.sc * 0.13)
    g0, g1, hw = CHAIR_GAP, CHAIR_GAP + CHAIR_DEPTH, CHAIR_W / 2
    for d in offs:
        if rot:
            if sides[0]:
                out.append(v.rect(cx + w / 2 + g0, cy + d - hw, cx + w / 2 + g1, cy + d + hw,
                                  fill=OAK_LT, stroke=INK, stroke_width=lw))
            if sides[1]:
                out.append(v.rect(cx - w / 2 - g1, cy + d - hw, cx - w / 2 - g0, cy + d + hw,
                                  fill=OAK_LT, stroke=INK, stroke_width=lw))
        else:
            if sides[0]:
                out.append(v.rect(cx + d - hw, cy + h / 2 + g0, cx + d + hw, cy + h / 2 + g1,
                                  fill=OAK_LT, stroke=INK, stroke_width=lw))
            if sides[1]:
                out.append(v.rect(cx + d - hw, cy - h / 2 - g1, cx + d + hw, cy - h / 2 - g0,
                                  fill=OAK_LT, stroke=INK, stroke_width=lw))
    out.append(v.rect(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2, fill="#3d3a37", stroke=INK,
                      stroke_width=lw * 1.4))
    hood_r = HOOD_R if per == 3 else HOOD_R_SMALL
    out.append(v.circle(cx, cy, hood_r * GRILL_R, fill=EMBER))
    if hood == "ring":
        out.append(v.circle(cx, cy, hood_r, fill="none", stroke=BLACK, stroke_width=lw * 2.2))
        out.append(v.circle(cx, cy, hood_r, fill="none", stroke=BRASS, stroke_width=lw * 0.8))
    elif hood == "vent":
        half = length / 2 - VENT_INSET
        if rot:
            out.append(v.rect(cx - VENT_W / 2, cy - half, cx + VENT_W / 2, cy + half, fill=BLACK))
        else:
            out.append(v.rect(cx - half, cy - VENT_W / 2, cx + half, cy + VENT_W / 2, fill=BLACK))
    return out


def raft_cutouts(x0, y0, x1, y1):
    """Square cut-outs (x0, y0, x1, y1) in a raft around every ring column whose circle lies inside it,
    RAFT_REVEAL clear of the column face."""
    h = COL_R + RAFT_REVEAL
    return tuple((px - h, py - h, px + h, py + h) for (px, py) in COLS
                 if x0 <= px - COL_R and px + COL_R <= x1 and y0 <= py - COL_R and py + COL_R <= y1)


RAFT_CUTOUTS = tuple(c for r in RAFTS for c in raft_cutouts(*r))   # exported for the build


def raft(v, x0, y0, x1, y1, label=True):
    lw = max(0.8, v.sc * 0.3)
    out = [v.rect(x0, y0, x1, y1, fill=OAK, fill_opacity="0.07", stroke=OAK, stroke_width=lw,
                  stroke_dasharray=f"{v.sc * 2.2:.1f} {v.sc * 1.2:.1f}")]
    for c in raft_cutouts(x0, y0, x1, y1):
        out.append(v.rect(*c, fill=STONE, stroke=BRASS, stroke_width=lw))
    if label:
        out.append(v.text(x0 + 1.5, y1 - 2.2, f"OAK RAFT +{Z_RAFT}", size=max(7, v.sc * 1.8),
                          anchor="start", fill=WALNUT, weight=600, spacing=0.8))
    return out


def cross_pts(cx, cy, a, b):
    return [(cx - a, cy + b), (cx + a, cy + b), (cx + a, cy + a), (cx + b, cy + a), (cx + b, cy - a),
            (cx + a, cy - a), (cx + a, cy - b), (cx - a, cy - b), (cx - a, cy - a), (cx - b, cy - a),
            (cx - b, cy + a), (cx - a, cy + a)]


def columns(v, which=COLS, fill="url(#conc)"):
    out = []
    a, b = CROSS_ARM / 2, CROSS_SPAN / 2
    out.append(v.poly(cross_pts(*CROSS, a, b), fill=fill, stroke=POCHE, stroke_width=max(1.2, v.sc * 0.45)))
    out.append(v.poly(cross_pts(*CROSS, a + 0.9, b + 0.9), fill="none", stroke=BRASS,
                      stroke_width=max(0.6, v.sc * 0.14), stroke_dasharray=f"{v.sc * 1.5:.1f} {v.sc * 1.0:.1f}"))
    for x, y in which:
        out.append(v.circle(x, y, COL_R, fill=fill, stroke=POCHE, stroke_width=max(1.2, v.sc * 0.45)))
        out.append(v.circle(x, y, COL_R + 0.9, fill="none", stroke=BRASS, stroke_width=max(0.6, v.sc * 0.14),
                            stroke_dasharray=f"{v.sc * 1.5:.1f} {v.sc * 1.0:.1f}"))
    return out


def reg_core(level):
    """The core as solid walls and shafts around its walkable lift lobby, entered through the core door."""
    x0, y0, x1, y1 = CORE
    lx0, ly0, lx1, ly1 = LOBBY
    for r in ((x0, y0, lx0, y1), (lx1, y0, x1, y1), (lx0, ly1, lx1, y1),
              (lx0, y0, CORE_DOOR[0], ly0), (CORE_DOOR[1], y0, lx1, ly0)):
        reg(level, "core", *r, kind="solid")


def lift_shafts():
    """The two banks of three lift shafts beside the lobby: (west bank, east bank) of (x0, y0, x1, y1)."""
    rows = [LOBBY[1] + i * LIFT_PITCH for i in range(LIFTS_PER_BANK)]
    return ([(CORE[0] + CORE_WALL, y, LOBBY[0] - LOBBY_WALL, y + LIFT_SIZE) for y in rows],
            [(LOBBY[2] + LOBBY_WALL, y, CORE[2] - CORE_WALL, y + LIFT_SIZE) for y in rows])


def vip_rails():
    """VIP rail strips outside the ledge on its north, west and east edges, open only at VIP_GAP."""
    x0, y0, x1, y1 = VIP_LEDGE
    t = VIP_RAIL_T
    return ((x0 - t, y0, x0, y1 + t), (x1, y0, x1 + t, y1 + t),
            (x0, y1, VIP_GAP[0], y1 + t), (VIP_GAP[1], y1, x1, y1 + t))


def pit_rail_segments():
    """Dance-pit rim rail as (x0, y0, x1, y1) lines: the rim less the step openings on the club axis (west
    side) and at the middle of the north and south sides; the east side, facing the DJ, has no rail."""
    px0, py0, px1, py1 = DANCE
    cx_mid, h = (px0 + px1) / 2, PIT_RAIL_GAP / 2
    return ((px0, py0, px0, CLUB_AXIS_Y - h), (px0, CLUB_AXIS_Y + h, px0, py1),
            (px0, py1, cx_mid - h, py1), (cx_mid + h, py1, px1, py1),
            (px0, py0, cx_mid - h, py0), (cx_mid + h, py0, px1, py0))


PIT_RAILS = pit_rail_segments()             # exported for the build


def pitch_row(a0, a1, pitch):
    """Centres of as many seats as fit along a0..a1 at the pitch, centred on the run."""
    n = int((a1 - a0) // pitch)
    first = (a0 + a1) / 2 - (n - 1) * pitch / 2
    return [first + i * pitch for i in range(n)]


def screen_door(a0, a1, centre):
    """The SCREEN_DOOR-wide walk-in gap of a room's screen opening a0..a1, centred on the table, kept inside."""
    lo = min(max(centre - SCREEN_DOOR / 2, a0), a1 - SCREEN_DOOR)
    return (lo, lo + SCREEN_DOOR)


BAR_STOOLS = tuple(pitch_row(BAR_COUNTER[0], BAR_COUNTER[2], STOOL_PITCH))          # stool centres (x)
COMMUNAL_STOOLS = tuple(pitch_row(COMMUNAL[0], COMMUNAL[2], COMMUNAL_STOOL_PITCH))   # (x), both sides
UMBRA_STOOLS = tuple(pitch_row(UMBRA_BAR[0], UMBRA_BAR[2], STOOL_PITCH))             # (x)
SERVICE_STOOLS = tuple(pitch_row(SERVICE_BAR[1], SERVICE_BAR[3], SERVICE_STOOL_PITCH))   # (y)
NORTH_SCREEN_DOORS = tuple(screen_door(a + ROOM_OPEN_INSET, b - ROOM_OPEN_INSET, tx) for (a, b, tx) in NORTH_ROOMS)
WEST_SCREEN_DOORS = tuple(screen_door(b + ROOM_OPEN_INSET, d - ROOM_OPEN_INSET, (b + d) / 2) for (b, d) in WEST_ROOMS)
NORTH_ROOM_EXTRA_TABLES = tuple((i, RING[1] + COL_R + CLEAR_COLUMN + SEAT_PITCH) for i, (a, b, _) in
                                enumerate(NORTH_ROOMS) if a < RING[1] < b)   # (room index, table x): a second
                                            # 4-seat table in the north room holding column B3, east of it, its
                                            # west end CLEAR_COLUMN from the column (a 4-seat top is 2 SEAT_PITCH long)
NORTH_EXTRA_SCREEN_DOORS = tuple(screen_door(NORTH_ROOMS[i][0] + ROOM_OPEN_INSET, NORTH_ROOMS[i][1] - ROOM_OPEN_INSET, x)
                                 for (i, x) in NORTH_ROOM_EXTRA_TABLES)   # a second walk-in gap, on that table
WEST_ROOM_TABLE_GAP = math.ceil(CLEAR_AISLE / SEAT_PITCH) * SEAT_PITCH   # between the unseated ends of a west
                                            # room's two tables: an aisle, rounded up to the 4-stud grid
_west_slots = tuple(tuple((b + d) / 2 + s * (2 * SEAT_PITCH + WEST_ROOM_TABLE_GAP) / 2 for s in (-1, 1))
                    for (b, d) in WEST_ROOMS)   # (y, y) per west room: its two table places, long axis y, at
                                            # WEST_ROOM_TABLE_X either side of the room's centred screen door
WEST_PLATFORM_ROOM = 1                      # the west room (0-based index into WEST_ROOMS; Luau room i + 1) whose
                                            # second table place is the floor-seating platform (A16): the second
                                            # room, the deepest pair's, its platform half backing onto the A2 pocket
WEST_RESTROOM_ROOM = 0   # the west room (0-based index into WEST_ROOMS) that becomes the lower
                                            # restroom pair (5c3; brief 08 item 23.1a): left unfurnished in 5c2
WEST_ROOM_TABLES = tuple(() if k == WEST_RESTROOM_ROOM else ys[:1] if k == WEST_PLATFORM_ROOM else ys
                         for k, ys in enumerate(_west_slots))   # (y, …) per west room: its 4-seat grill tables,
                                            # long axis y, at WEST_ROOM_TABLE_X; two per room, one in the platform
                                            # room (its first), none in the restroom room
WEST_PLATFORM_RISE = STAIR_RISER            # the platform's top above the room floor: one 1-stud riser (README
                                            # section 4), as the VIP ledge's VIP_RISE; players step up onto it
WEST_PLATFORM = tuple(round(c, 2) for c in (LOWER_WALL[1], _west_slots[WEST_PLATFORM_ROOM][1] - SEAT_PITCH,
                      WEST_ROOM_X - ROOM_WALL - CLEAR_AISLE, WEST_ROOMS[WEST_PLATFORM_ROOM][1] - ROOM_WALL))   # (x0,
                                            # y0, x1, y1; rounded: no float noise in the export) the raised floor
                                            # (bangseok, ondol style) in place of the second table: from the back
                                            # wall, and from where that table ended (so the aisle to the first table
                                            # stays WEST_ROOM_TABLE_GAP, on the screen door) to the room's far wall;
                                            # an aisle of floor is left inside the screen, where shoes come off
                                            # before the step up
FLOOR_CUSHION = CHAIR_W                     # a floor cushion's side (square): as wide as a chair
FLOOR_CUSHION_H = 0.5                       # its height on the platform: a thick quilted pad (a literal: the one
                                            # free height of the floor seat; the soban's height follows from it)
SOBAN_Z = round(FLOOR_CUSHION_H + TABLE_TOP_Z - SEAT_Z, 2)   # the soban top's underside above the platform:
                                            # as far above the cushion as a grill table's top above a chair seat
                                            # (rounded: no float noise in the export)
WEST_SOBAN = (WEST_ROOM_TABLE_X - TABLE_DEPTH_SMALL / 2, (WEST_PLATFORM[1] + WEST_PLATFORM[3]) / 2 - SEAT_PITCH,
              WEST_ROOM_TABLE_X + TABLE_DEPTH_SMALL / 2, (WEST_PLATFORM[1] + WEST_PLATFORM[3]) / 2 + SEAT_PITCH)
                                            # (x0, y0, x1, y1) the low soban table on the platform: a 4-seat grill
                                            # table's top, long axis y, on the room's table line, centred on the
                                            # platform's length
WEST_PLATFORM_CUSHIONS = tuple(((WEST_SOBAN[0] + WEST_SOBAN[2]) / 2 + s * (TABLE_DEPTH_SMALL / 2 + CHAIR_GAP +
                                                                          FLOOR_CUSHION / 2),
                                (WEST_SOBAN[1] + WEST_SOBAN[3]) / 2 + t * SEAT_PITCH / 2)
                               for s in (-1, 1) for t in (-1, 1))   # (x, y) floor-cushion centres: two on each
                                            # long side of the soban, a chair's gap off it, a seat pitch apart, each
                                            # facing the soban
HWA_DOWN_PITCH = 3 * SEAT_PITCH             # hidden ceiling downlights along the communal counter: one per three
                                            # stools a side
HWA_DOWN_SEATING = tuple((x, (COMMUNAL[1] + COMMUNAL[3]) / 2) for x in
                         pitch_row(COMMUNAL[0], COMMUNAL[2], HWA_DOWN_PITCH)) + \
    tuple(LOUNGE_GROUPS) + tuple((tx + SEAT_PITCH, ty) for (tx, ty) in HWA_OPEN_TABLES)   # (x, y) hidden downlights
                                            # recessed in HWA lower's ceiling over its seating: along the communal
                                            # counter's centreline, over each bar-lounge group's table, and over
                                            # each open-floor table's east end, half its length off the hood
HWA_DOWN_WALK = (ARRIVAL_LOWER,) + \
    tuple((VOID[2] + CLEAR_PRIMARY / 2, y) for y in pitch_row(VOID[1], VOID[3], LOWER_TILE)) + \
    tuple((x, BAR_GLASS[3] + CLEAR_PRIMARY / 2) for x in pitch_row(VOID[0], VOID[2], LOWER_TILE)) + \
    (((CORE[2] + CROSS[0] - CROSS_SPAN / 2) / 2, CROSS[1]),
     ((CORE[2] + CROSS[0] - CROSS_SPAN / 2) / 2, (CROSS[1] + CROSS_SPAN / 2 + CORE[3]) / 2),
     (INT_X - CLEAR_PRIMARY / 2, CLUB_AXIS_Y),
     ((NOOK_RUG[0] + NOOK_RUG[2]) / 2, (NOOK_RUG[1] + NOOK_RUG[3]) / 2),
     (INT_X - CLEAR_PRIMARY / 2, (NOOK_BENCH[1] + NOOK_BENCH[3]) / 2))   # (x, y) hidden downlights over HWA
                                            # lower's walkways, on their centrelines: the stair foot; east of the
                                            # stair and along the glass bar, a slate tile apart; the lane between
                                            # the core and the centre column and north of it; before the flush
                                            # door; over the UMBRA-door rug; by the nook's bench. None over the
                                            # private rooms (their hoods) or under the stair
# the bookcase doors swing into UMBRA and park open flat against its face (180 deg, like every swing leaf),
# from the hinge jamb named here: the bar-lounge one north of its opening, the ECLIPSE one east of it
UMBRA_DOOR_LEAF = (INT_X + INT_WALL, UMBRA_DOOR[1], INT_X + 2 * INT_WALL, 2 * UMBRA_DOOR[1] - UMBRA_DOOR[0])
SPEAK_DOOR_LEAF = (SPEAK_DOOR[1], PARTITION_Y - PARTITION_T, 2 * SPEAK_DOOR[1] - SPEAK_DOOR[0], PARTITION_Y)
UMBRA_SPINE = (INT_X + INT_WALL, INT_X + INT_WALL + CLEAR_PRIMARY)   # x: the 12-wide route along UMBRA's west
                                            # wall between its two bookcase doors, kept clear of seating


CLUB_CHAIR_OFF = round(CLUB_TABLE_HALF + CLUB_CHAIR_GAP + CLUB_CHAIR_HALF, 2)   # club table centre to chair
                                            # centre (rounded: no float noise in the export)
BANQUETTE_REACH = round(2 * (CLUB_CHAIR_GAP + CLUB_TABLE_HALF + CLUB_CHAIR_HALF), 2)   # bench front
                                            # to the far side of the chair opposite
NOOK_READING = (INT_X - CLUB_CHAIR_HALF, LOWER_WALL[1] + CLUB_CHAIR_HALF + CLUB_CHAIR_OFF)   # the reading nook's
                                            # side table (centre) in the corner south of the plants: a leather
                                            # armchair each side of it, north and south, facing it; the floor lamp
                                            # by the table on the wall side
# HWA lower's extras (5c2): each floor-standing piece is registered, and each display piece has an approach target
AGING_CABINET = (CORE[0] + HWA_PIECE_GAP, CORE[1] - AGING_CABINET_D, CORE[0] + HWA_PIECE_GAP + AGING_CABINET_L,
                 CORE[1])                   # the lit dry-aging cabinet on the core's south face west of the core door,
                                            # facing the stair foot (brief 21 item 8: out of the A2 pocket)
SOJU_FRIDGE = (AGING_CABINET[2] + HWA_PIECE_GAP, CORE[1] - HWA_CASE_D,
               AGING_CABINET[2] + HWA_PIECE_GAP + SOJU_FRIDGE_L, CORE[1])   # the lit soju and makgeolli fridge
                                            # beside it, toward the door
assert SOJU_FRIDGE[2] <= CORE_DOOR[0] - HWA_PIECE_GAP, "the cases reach the core door"
KIMCHI_FRIDGE = (CORE[0] - HWA_CASE_D, RING[1] - KIMCHI_FRIDGE_L / 2, CORE[0],
                 RING[1] + KIMCHI_FRIDGE_L / 2)   # the lit kimchi fridge on the core's west face, on column A2's
                                            # line: across the staff lane from the pocket's opening, where the lane
                                            # widens into the pocket, on the staff route from the service lift
_open1 = table_bbox(*HWA_OPEN_TABLES[0], seats=4)   # the open-floor table by the glass bar, with its chairs
HWA_SCREENS = ((WEST_ROOM_X - HWA_SCREEN_T, WEST_ROOMS[1][1], WEST_ROOM_X, RING[1] - COL_R),
               (WEST_ROOM_X - HWA_SCREEN_T, RING[1] + COL_R, WEST_ROOM_X, WEST_ROOMS[2][0]),
               (NOOK_READING[0] - CLUB_CHAIR_HALF - CLEAR_AISLE - HWA_SCREEN_T, LOWER_WALL[1],
                NOOK_READING[0] - CLUB_CHAIR_HALF - CLEAR_AISLE, NOOK_READING[1] + CLUB_CHAIR_OFF),
               ((BAR_GLASS[2] + _open1[0] - HWA_SCREEN_T) / 2, _open1[1],
                (BAR_GLASS[2] + _open1[0] + HWA_SCREEN_T) / 2, _open1[3]))   # slatted walnut screens (x0, y0, x1,
                                            # y1): two in line with the west room fronts across the A2 pocket's
                                            # mouth, from each room wall to column A2's face, so the opening frames
                                            # the column; one west of the reading nook, an aisle from its armchairs,
                                            # from the south wall to the north armchair's centre (where it keeps
                                            # CLEAR_COLUMN to column B1); one in the gap
                                            # between the glass bar and the open-floor table's unseated end
HWA_PLANTERS = ((SHAFT[0] + HWA_PLANTER / 2, SHAFT[1] - HWA_PLANTER / 2),
                (SHAFT[2] - HWA_PLANTER / 2, SHAFT[1] - HWA_PLANTER / 2),
                (LOWER_WALL[1] + HWA_PLANTER / 2, LOWER_WALL[1] + HWA_PLANTER / 2),
                (BAR_GLASS[0] - HWA_PLANTER / 2, LOWER_WALL[1] + HWA_PLANTER / 2),
                (HWA_SCREENS[2][0] - HWA_PLANTER / 2, LOWER_WALL[1] + HWA_PLANTER / 2))   # (x, y) planter centres:
                                            # two at the light shaft's base, under the landing in the shaft's light;
                                            # the two south corners of the pocket round column A1; at the foot of
                                            # the reading nook's screen, on its west side
HWA_SHELVES = ((BAR_GLASS[2], LOWER_WALL[1], RING[1] - COL_R, LOWER_WALL[1] + HWA_SHELF_D),
               (LOWER_WALL[1], WEST_ROOMS[0][0] - HWA_SHELF_D, WEST_ROOM_X, WEST_ROOMS[0][0]),
               (LOWER_WALL[1], RING[0] + COL_R, LOWER_WALL[1] + HWA_SHELF_D, WEST_ROOMS[0][0] - HWA_SHELF_D))
                                            # wall shelving (x0, y0, x1, y1) with onggi jars, ceramics and books:
                                            # the south wall from the glass bar to column B1's west face, under its
                                            # cove; in the pocket round column A1, the first west room's south wall
                                            # and the west wall north of the column's face, meeting in the corner
ROOM_SIDEBOARD_L = WEST_ROOM_TABLE_GAP - 2 * HWA_PIECE_GAP   # a private-room sideboard's length: fits between a
                                            # west room's two tables, a gap from the folding screens behind them
ROOM_SIDEBOARDS = tuple((tx - ROOM_SIDEBOARD_L / 2, PLATE - LOWER_WALL[1] - ROOM_SIDEBOARD_D,
                         tx + ROOM_SIDEBOARD_L / 2, PLATE - LOWER_WALL[1]) for (_, _, tx) in NORTH_ROOMS) + \
    tuple((LOWER_WALL[1], (b + d) / 2 - ROOM_SIDEBOARD_L / 2, LOWER_WALL[1] + ROOM_SIDEBOARD_D,
           (b + d) / 2 + ROOM_SIDEBOARD_L / 2) for k, (b, d) in enumerate(WEST_ROOMS)
          if k != WEST_RESTROOM_ROOM)   # (x0, y0, x1, y1), one per private room on its back wall: behind the
                                            # table a north room's screen door is centred on, and between a west
                                            # room's two tables; none in the restroom room
BYEONGPUNG = tuple((LOWER_WALL[1], y0, LOWER_WALL[1] + BYEONGPUNG_D, y1) for (y0, y1) in
                   sorted([(y - SEAT_PITCH, y + SEAT_PITCH) for ys in WEST_ROOM_TABLES for y in ys] +
                          [(WEST_SOBAN[1], WEST_SOBAN[3])]))   # (x0, y0, x1, y1) folding screens on the west rooms'
                                            # back wall, one behind each table and the soban, as long as it (the
                                            # soban's stands on the platform)
HWA_INLAY = (ARRIVAL_LOWER[0] - HWA_INLAY_S / 2, ARRIVAL_LOWER[1] - HWA_INLAY_S / 2,
             ARRIVAL_LOWER[0] + HWA_INLAY_S / 2, ARRIVAL_LOWER[1] + HWA_INLAY_S / 2)   # the tile inlay with the
                                            # brass HWA logo, flush in the floor at the stair foot (walkable)
HWA_DUCT = (COMMUNAL[0] + TRENCH_INSET, (COMMUNAL[1] + COMMUNAL[3] - TRENCH_W) / 2, COMMUNAL[2] - TRENCH_INSET,
            (COMMUNAL[1] + COMMUNAL[3] + TRENCH_W) / 2)   # the extraction duct on brass hangers under the ceiling,
                                            # over the trench and as long and wide as it (overhead, not registered)
_trench_down = pitch_row(COMMUNAL[0], COMMUNAL[2], HWA_DOWN_PITCH)   # the downlights along the trench
HWA_LOUVRES = tuple(((a + b) / 2 - HWA_DOWN_PITCH / 4, HWA_DUCT[1], (a + b) / 2 + HWA_DOWN_PITCH / 4, HWA_DUCT[3])
                    for a, b in zip(_trench_down, _trench_down[1:]))   # louvred panels in the duct's underside,
                                            # half a downlight pitch long, one midway between each two downlights
C1_CLEAR_Y =RING[0] + COL_R + CLEAR_COLUMN  # north of this, seating in UMBRA's east is clear of column C1
FACE_N, FACE_W, FACE_S, FACE_E = 0, 90, 180, 270   # plan yaws of a seat or front facing north, west, south,
                                            # east (the build's convention: counter-clockwise from north)
CART_BAR_STAND = 0.9                        # a worker's stand off a work top: Kit.Npc.CounterGap (0.3 + 0.5 x
                                            # NpcScale 1.2), the animations' reach; a literal here as this script
                                            # has no Kit (Kit asserts the two agree)
CART_BAR_POST = (CART_STRIP[0] + CART_BAR_STAND, (CART_Y[0] + CART_Y[1]) / 2, FACE_W)   # (x, y, yaw) the drinks cart's
                                            # bartender: behind the counter in the work strip, mid-run, facing west
CART_BAR_PICKUP = ((CART_STRIP[0] + CART_STRIP[2]) / 2, CART_Y[1] + CLEAR_AISLE / 2)   # where a tray leaves the cart:
                                            # half an aisle out of the work strip's north end
# the three lower bars' pickups (phase 6b2, decision 24): where a bartender takes a made drink out to its seat, at one
# end of the work strip between the counter and the back-bar, mid-strip (the bartenders' posts stay along their
# counters, Life's POSTS). The glass bar's and UMBRA's stand half an aisle past the counter's west end; the service
# bar's half an aisle inside its south end, as the club's banquette and cocktail table south of the strip leave no
# aisle's width past it (the strip is exactly an aisle wide)
GLASS_BAR_PICKUP = (BAR_COUNTER[0] - CLEAR_AISLE / 2, (BACK_BAR[3] + BAR_COUNTER[1]) / 2)
UMBRA_BAR_PICKUP = (UMBRA_BAR[0] - CLEAR_AISLE / 2, (UMBRA_BAR[3] + UMBRA_BACK[1]) / 2)
SERVICE_BAR_PICKUP = ((SERVICE_BACK[2] + SERVICE_BAR[0]) / 2, SERVICE_BAR[1] + CLEAR_AISLE / 2)
ROOM_COAT_RACK = NOOK_DISPLAY_D             # a private room's standing coat rack, square, its coats hanging inside
                                            # it: as deep as the nook's display pieces


def coat_rack(o0, o1, d0, d1, face, inward):
    """A room's coat rack (x0, y0, x1, y1) inside its screen, beside the walk-in gap d0..d1 of the screen opening
    o0..o1: on the side of the shorter screen run (the gap's sliding leaf parks behind the longer one, the low one
    on a tie, as Fitout.screenFront parks it), HWA_PIECE_GAP from the gap's edge and from the screen's room face
    (face, the room on its `inward` side, +1/-1), so it clears the parked leaf wherever it parks. Along the
    opening as (a0, a1), across it as (c0, c1)."""
    s, g = ROOM_COAT_RACK, HWA_PIECE_GAP
    a = (d1 + g, d1 + g + s) if d0 - o0 >= o1 - d1 else (d0 - g - s, d0 - g)
    c = sorted((face + inward * g, face + inward * (g + s)))
    return a, c


ROOM_COAT_RACKS = tuple((a[0], c[0], a[1], c[1]) for (a, c) in
                        (coat_rack(x0 + ROOM_OPEN_INSET, x1 - ROOM_OPEN_INSET, d0, d1, NORTH_ROOM_Y + ROOM_WALL, 1)
                         for (x0, x1, _), (d0, d1) in zip(NORTH_ROOMS, NORTH_SCREEN_DOORS))) + \
    tuple((c[0], a[0], c[1], a[1]) for (a, c) in
          (coat_rack(y0 + ROOM_OPEN_INSET, y1 - ROOM_OPEN_INSET, d0, d1, WEST_ROOM_X - ROOM_WALL, -1)
           for k, ((y0, y1), (d0, d1)) in enumerate(zip(WEST_ROOMS, WEST_SCREEN_DOORS))
           if k != WEST_RESTROOM_ROOM))   # (x0, y0, x1, y1) one standing coat rack per private room (none in the
                                            # restroom room), inside its screen by the walk-in gap the room's first
                                            # table faces (registered; no target of its own)
BOOKABLE_NORTH_ROOMS = (0, 1, 2, 3)         # the north rooms (0-based NORTH_ROOMS indices) the host desk books
                                            # (brief 29 item 2: "the 4 lower private rooms"), each with a brass
                                            # door plate carrying the booker's display name
BOOKABLE_WEST_ROOMS = (WEST_PLATFORM_ROOM,)  # the west rooms (0-based WEST_ROOMS indices) it books: the soban room
DOOR_PLATE_GAP = 0.3                        # a door plate's ends to its walk-in gap's jamb and to its screen run's
                                            # far end: a frame stile's width (the build's MULLION) clear of each
DOOR_PLATE_T = 0.1                          # the plate's plan reserve proud of its front's corridor face: a house
                                            # plate's thickness (the build's SIGN_T); proud of the wall face on a
                                            # stub, and inside the wall line on a screen run (the screen's corridor
                                            # face stands inside it)


def door_runs(o0, o1, gaps):
    """For each walk-in gap (d0, d1) of a room front's opening o0..o1 (the gaps in order along it): the screen run
    beside it that carries the room's door plate, (r0, r1, side, gap), side -1 below the gap and +1 above it. The longer
    run either side, up to the opening's end or the neighbouring gap, the lower on a tie: across the gap from the
    coat rack, which coat_rack puts by the shorter run (the upper on a tie)."""
    out = []
    for k, (d0, d1) in enumerate(gaps):
        lo = gaps[k - 1][1] if k > 0 else o0
        hi = gaps[k + 1][0] if k + 1 < len(gaps) else o1
        out.append((lo, d0, -1, (d0, d1)) if d0 - lo >= hi - d1 else (d1, hi, 1, (d0, d1)))
    return out


def _north_gaps(i):
    """North room i's (0-based) walk-in gaps in order: its screen door and any second one."""
    return sorted([NORTH_SCREEN_DOORS[i]] + [dr for (k, _), dr in zip(NORTH_ROOM_EXTRA_TABLES,
                                                                       NORTH_EXTRA_SCREEN_DOORS) if k == i])


_door_runs_north = tuple(door_runs(x0 + ROOM_OPEN_INSET, x1 - ROOM_OPEN_INSET, _north_gaps(i))
                         for i, (x0, x1, _) in enumerate(NORTH_ROOMS))
_door_runs_west = tuple(door_runs(y0 + ROOM_OPEN_INSET, y1 - ROOM_OPEN_INSET, [WEST_SCREEN_DOORS[k]])
                        for k, (y0, y1) in enumerate(WEST_ROOMS))
DOOR_PLATE_W = min(r1 - r0 for runs in ([_door_runs_north[i] for i in BOOKABLE_NORTH_ROOMS] +
                                        [_door_runs_west[k] for k in BOOKABLE_WEST_ROOMS])
                   for (r0, r1, _, _) in runs) - 2 * DOOR_PLATE_GAP   # a door plate's width: the most the shortest
                                            # screen run beside a booked room's gap holds, DOOR_PLATE_GAP clear of
                                            # both its ends (one line of the name; a longer name shrinks to a
                                            # readable minimum, then is cut, in the build and runtime)


def _plate_span(r0, r1, side):
    """A door plate's span along its front: DOOR_PLATE_GAP from the gap's jamb, on the run (r0, r1, side)."""
    a = r1 - DOOR_PLATE_GAP if side < 0 else r0 + DOOR_PLATE_GAP
    return (round(a - DOOR_PLATE_W, 2), round(a, 2)) if side < 0 else (round(a, 2), round(a + DOOR_PLATE_W, 2))


def _north_recess(a0, a1):
    """The depth of the recess a north-front span a0..a1 looks onto, or None where it looks onto the open lane: west of
    the west rooms' front, the pocket between the north front and the north wall of the last west room."""
    return NORTH_ROOM_Y - WEST_ROOMS[-1][1] if a0 < WEST_ROOM_X else None


def _plate_spot(run, o0, o1, w0, w1, recess=lambda a0, a1: None):
    """Where a booked room's door plate goes for its gap's screen run `run` (door_runs) in the opening o0..o1 of a
    front whose solid wall stubs reach out to w0..w1 (the room's side walls' faces): (a0, a1, (s0, s1), side, kind,
    jamb), (s0, s1) the run or stub it is on and jamb the gap's edge nearest it.
    On the screen run, DOOR_PLATE_GAP from the jamb ("screen"), unless the span looks onto a recess shallower than a
    primary route (recess(a0, a1)); then on the solid wall stub at the opening's other end ("stub"), DOOR_PLATE_GAP
    past the screen's end, facing the lane (the user, brief 29: north room 1's plate on its east stub)."""
    r0, r1, side, (d0, d1) = run
    a0, a1 = _plate_span(r0, r1, side)
    depth = recess(a0, a1)
    if depth is None or depth >= CLEAR_PRIMARY:
        return (a0, a1, (r0, r1), side, "screen", d0 if side < 0 else d1)
    if side < 0:
        s0, s1 = o1, w1
        a0, a1 = round(o1 + DOOR_PLATE_GAP, 2), round(o1 + DOOR_PLATE_GAP + DOOR_PLATE_W, 2)
    else:
        s0, s1 = w0, o0
        a0, a1 = round(o0 - DOOR_PLATE_GAP - DOOR_PLATE_W, 2), round(o0 - DOOR_PLATE_GAP, 2)
    assert s0 + DOOR_PLATE_GAP <= a0 + 1e-6 and a1 <= s1 - DOOR_PLATE_GAP + 1e-6, "door plate: the stub is too short"
    return (a0, a1, (s0, s1), -side, "stub", d1 if side < 0 else d0)


_DOOR_SPOTS_NORTH = tuple(tuple(_plate_spot(run, x0 + ROOM_OPEN_INSET, x1 - ROOM_OPEN_INSET, x0 + ROOM_WALL,
                                            x1 - ROOM_WALL, _north_recess) for run in runs)
                          if i in BOOKABLE_NORTH_ROOMS else ()
                          for i, ((x0, x1, _), runs) in enumerate(zip(NORTH_ROOMS, _door_runs_north)))
_DOOR_SPOTS_WEST = tuple(tuple(_plate_spot(run, y0 + ROOM_OPEN_INSET, y1 - ROOM_OPEN_INSET, y0 + ROOM_WALL,
                                           y1 - ROOM_WALL) for run in runs)
                         if k in BOOKABLE_WEST_ROOMS else ()
                         for k, ((y0, y1), runs) in enumerate(zip(WEST_ROOMS, _door_runs_west)))
NORTH_DOOR_PLATES = tuple(tuple((a0, NORTH_ROOM_Y - DOOR_PLATE_T, a1, NORTH_ROOM_Y, FACE_S)
                                for (a0, a1, *_) in spots) for spots in _DOOR_SPOTS_NORTH)   # per north room,
                                            # one plate (x0, y0, x1, y1, face: the plan yaw it reads toward) by each
                                            # walk-in gap of a booked room (_plate_spot), () for one not booked; on
                                            # the front's corridor (south) face, read from the lane; its centre at
                                            # the build's eye height (PLAQUE_Z)
WEST_DOOR_PLATES = tuple(tuple((WEST_ROOM_X, a0, WEST_ROOM_X + DOOR_PLATE_T, a1, FACE_E)
                               for (a0, a1, *_) in spots) for spots in _DOOR_SPOTS_WEST)   # per west room, as
                                            # NORTH_DOOR_PLATES: on the front's corridor (east) face
HWA_EXIT_SIGN_SET = HWA_PIECE_GAP           # an exit sign hangs this far out from its doorway's wall line
HWA_EXIT_SIGNS = ((sum(FIRE_DOOR_LOWER) / 2, CORE[3] + HWA_EXIT_SIGN_SET, FACE_N),
                  (ARRIVAL_LOWER[0], VOID[3] + HWA_EXIT_SIGN_SET, FACE_N),
                  (sum(BAR_DOOR) / 2, BAR_GLASS[3] - HWA_EXIT_SIGN_SET, FACE_S))   # (x, y, plan yaw its face looks)
                                            # small exit signs hung from HWA lower's ceiling at its ways out: the
                                            # fire-stair door on the core's north face, the foot of the stair up
                                            # to the main floor, and inside the glass bar over its door (overhead:
                                            # drawn, not registered)
HWA_HOOD_RODS = tuple((tx, NORTH_ROOM_TABLE_Y) for (_, _, tx) in NORTH_ROOMS) + \
    tuple((x, NORTH_ROOM_TABLE_Y) for (_, x) in NORTH_ROOM_EXTRA_TABLES) + \
    tuple((WEST_ROOM_TABLE_X, y) for ys in WEST_ROOM_TABLES for y in ys) + \
    (((WEST_SOBAN[0] + WEST_SOBAN[2]) / 2, (WEST_SOBAN[1] + WEST_SOBAN[3]) / 2),) + \
    tuple(HWA_OPEN_TABLES)                  # (x, y) where HWA lower's hood rods meet the ceiling: over each grill
                                            # table's centre (the private rooms', the soban's, the open floor's)
# --- 5c3: room downlights ---
# One hidden ceiling downlight per HWA lower private room (brief 08 item 25.1), over its table zone and clear of its
# hood rods: in a north room, over its own table (NORTH_ROOMS' table x) half a table length east of the hood, as the
# open-floor tables' (HWA_DOWN_SEATING), and in the north room a column splits, one more over the bay past the column
# (NORTH_ROOM_EXTRA_TABLES), half a table length west of its hood: each bay's light over its table's end that faces
# the column, the pair mirrored about it (the far end sits under HWA_CEILING_CLEAR from the room's end wall); in a
# west room, midway between its two hood rods (its two tables, or its table and the soban), over the aisle between
# them. The restroom room (WEST_RESTROOM_ROOM) has its own lights.
_west_room_rods = tuple(tuple(sorted(y for (x, y) in HWA_HOOD_RODS if x < WEST_ROOM_X and y0 < y < y1))
                        for (y0, y1) in WEST_ROOMS)   # (y, …) per west room: its hood rods
ROOM_DOWNLIGHTS = tuple((tx + SEAT_PITCH, NORTH_ROOM_TABLE_Y) for (_, _, tx) in NORTH_ROOMS) + \
    tuple((x - SEAT_PITCH, NORTH_ROOM_TABLE_Y) for (_, x) in NORTH_ROOM_EXTRA_TABLES) + \
    tuple((WEST_ROOM_TABLE_X, round((ys[0] + ys[-1]) / 2, 2)) for k, ys in enumerate(_west_room_rods)
          if k != WEST_RESTROOM_ROOM)       # (x, y) the private rooms' hidden downlights, north rooms, the split
                                            # room's second bay, then west (rounded: no float noise in the export;
                                            # overhead: drawn, not registered)
# --- end 5c3 ---
HWA_CEILING_CLEAR = SEAT_PITCH / 2         # the least plan distance from a ceiling service or an exit sign to a
                                            # downlight, a hood rod, the duct or a wall: room for a downlight's trim
                                            # and a service's plate side by side with a gap between


def hwa_ceiling_walls():
    """HWA lower's walls, glass, core, stair void, columns and the duct in plan, for the ceiling services' spacing:
    rects (x0, y0, x1, y1) and circles (x, y, r)."""
    wi, rw, ny, wx = LOWER_WALL[1], ROOM_WALL, NORTH_ROOM_Y, WEST_ROOM_X
    rects = [CORE, VOID, HWA_DUCT, (INT_X, 0, PLATE, PLATE)]
    for (a, b, _) in NORTH_ROOMS:
        rects += [(a, ny, a + rw, PLATE - wi), (b - rw, ny, b, PLATE - wi), (a, ny, b, ny + rw)]
    for (b, d) in WEST_ROOMS:
        rects += [(wi, b, wx, b + rw), (wi, d - rw, wx, d), (wx - rw, b, wx, d)]
    gx0, gy0, gx1, gy1 = BAR_GLASS
    rects += [(gx0, gy0, gx0, gy1), (gx1, gy0, gx1, gy1), (gx0, gy1, gx1, gy1)]
    a, b = CROSS_ARM / 2, CROSS_SPAN / 2
    rects += [(CROSS[0] - a, CROSS[1] - b, CROSS[0] + a, CROSS[1] + b),
              (CROSS[0] - b, CROSS[1] - a, CROSS[0] + b, CROSS[1] + a)]
    return rects, [(x, y, COL_R) for (x, y) in COLS]


def overhead_gap(x, y, points, rects, circles):
    """Plan distance from (x, y) to the nearest of the points, rects and circles (0 inside one)."""
    d = [math.dist((x, y), q) for q in points]
    d += [math.hypot(max(x0 - x, 0, x - x1), max(y0 - y, 0, y - y1)) for (x0, y0, x1, y1) in rects]
    d += [max(0.0, math.dist((x, y), (cx, cy)) - r) for (cx, cy, r) in circles]
    return min(d)


_overhead = tuple(HWA_DOWN_SEATING) + tuple(HWA_DOWN_WALK) + HWA_HOOD_RODS + tuple((x, y) for (x, y, _) in
                                                                                    HWA_EXIT_SIGNS)
# --- 5c3: room downlights ---
_overhead += ROOM_DOWNLIGHTS                # the ceiling services keep clear of the room downlights too
# --- end 5c3 ---
_walls = hwa_ceiling_walls()
_tiles = [LOWER_TILE / 2 + k * LOWER_TILE for k in range(PLATE // LOWER_TILE)]   # the slate tiles' centre lines
_restroom = (LOWER_WALL[1], WEST_ROOMS[WEST_RESTROOM_ROOM][0], WEST_ROOM_X, WEST_ROOMS[WEST_RESTROOM_ROOM][1])   # its rect
HWA_CEILING_SERVICES = tuple((x, y) for y in _tiles for x in _tiles
                             if LOWER_WALL[1] < x < INT_X and LOWER_WALL[1] < y < PLATE - LOWER_WALL[1]
                             and not (_restroom[0] < x < _restroom[2] and _restroom[1] < y < _restroom[3])
                             and overhead_gap(x, y, _overhead, *_walls) >= HWA_CEILING_CLEAR)   # (x, y) HWA lower's
                                            # ceiling services (sprinklers, detectors, speaker grilles, diffusers)
                                            # over the slate tiles' centres, each HWA_CEILING_CLEAR from every
                                            # downlight, hood rod, exit sign, the duct and every wall, none in the
                                            # restroom room (overhead: drawn, not registered)


def umbra_banquettes():
    """UMBRA's banquette runs, each (x0, y0, x1, y1, plan yaw the seats face: 90 west, 180 south), one along
    the partition east of the
    back-bar, and one along the east facade glass from column C1's clearance up to UMBRA_AISLE short of the
    partition run's chairs."""
    t, e = BOOTH_ARM, PLATE - GLASS_IN
    north = (UMBRA_BACK[2] + UMBRA_AISLE, PARTITION_Y - t, e, PARTITION_Y, FACE_S)
    east = (e - t, C1_CLEAR_Y, e, math.floor(PARTITION_Y - t - BANQUETTE_REACH - UMBRA_AISLE), FACE_W)   # whole stud
    return (east, north)


UMBRA_BANQUETTES = umbra_banquettes()
UMBRA_BANQUETTE_TABLES = tuple(tuple(pitch_row(y0, y1, UMBRA_BANQUETTE_PITCH)) if side == FACE_W else
                               tuple(pitch_row(x0, x1, UMBRA_BANQUETTE_PITCH))
                               for (x0, y0, x1, y1, side) in UMBRA_BANQUETTES)   # along each run, in order


UMBRA_TILT_S, UMBRA_TILT_M, UMBRA_TILT_L = 12, 20, 25   # off-axis turns (degrees) of UMBRA's seating clusters:
                                            # the user's "natural organic variation", not a grid
UMBRA_CHAIR_TWIST = 10                      # a chair turned this far (degrees) toward its neighbour
UMBRA_CHAIR_PUSH = 0.3                      # a chair set this much further from (or closer to) its table


def club_seats(n, push=0, twist=0):
    """Seat entries (angle, dist, seats, twist) round a club table: n armchairs evenly round it (n = 2, 3 or 4),
    or n = 0 for a two-seat sofa south and an armchair at each of its ends, east and west, facing in. push moves
    the second chair out and the last one in; twist turns the first chair one way and the last the other."""
    d = CLUB_CHAIR_OFF
    if n == 0:                                  # the armchairs sit where a four-chair table's east and west ones
        return ((270, d, 2, 0), (0, d, 1, twist), (180, d, 1, -twist))   # would, clear of the sofa's ends
    step = 360 / n
    start = 90 if n == 3 else 0
    out = []
    for k in range(n):
        dk = d + (push if k == 1 else -push if k == n - 1 and n > 2 else 0)
        tk = twist if k == 0 else -twist if k == n - 1 else 0
        out.append((start + k * step, round(dk, 2), 1, tk))
    return tuple(out)


ts, tm, tl, cp, ct = UMBRA_TILT_S, UMBRA_TILT_M, UMBRA_TILT_L, UMBRA_CHAIR_PUSH, UMBRA_CHAIR_TWIST   # short
                                            # names for the table below (lower case: not exported)
UMBRA_CLUSTERS = (                          # (cx, cy, yaw, seats): authored, staggered, close to UMBRA_AISLE apart
    (164.5, 28.5, 0, club_seats(4, cp, ct)),
    (180.0, 27.6, ts, club_seats(3)),
    (192.7, 28.5, FACE_W + ts, club_seats(2)),
    (201.0, 28.5, FACE_W, club_seats(2)),
    (165.0, 44.5, tm, club_seats(3, 0, ct)),
    (181.0, 43.5, 0, club_seats(0)),
    (197.0, 44.2, ts, club_seats(4)),
    (216.0, 41.0, -ts, club_seats(4, 0, ct)),
    (216.0, 58.0, tl, club_seats(3)),
)


def club_parts(cluster):
    """Axis-aligned bounding boxes of a cluster's table and each seat, as the checks see them (a turned seat
    registers its box, which is larger than the seat), plus each seat's centre, facing angle and box half."""
    cx, cy, yaw, seats = cluster
    th, ch = CLUB_TABLE_HALF, CLUB_CHAIR_HALF
    boxes, out = [(cx - th, cy - th, cx + th, cy + th)], []
    for (a, d, n, tw) in seats:
        t = math.radians(a + yaw)
        px, py = cx + d * math.cos(t), cy + d * math.sin(t)
        r = math.radians(a + yaw + tw)
        hl, hd = ch * n, ch                     # half along the table's tangent, half toward it
        ex = abs(hl * math.sin(r)) + abs(hd * math.cos(r))
        ey = abs(hl * math.cos(r)) + abs(hd * math.sin(r))
        boxes.append((px - ex, py - ey, px + ex, py + ey))
        out.append((px, py, t, ex, ey, r, hl, hd))
    return boxes, out


UMBRA_CHANDELIERS = tuple((c[0], c[1]) for c in UMBRA_CLUSTERS if sum(s[2] for s in c[3]) >= 3) + \
    tuple((x0 + BOOTH / 2, UMBRA_BOOTH_Y + (BOOTH_ARM + BOOTH) / 2) for x0 in UMBRA_BOOTH_X)   # over clusters of 3+
                                            # seats and the booth tables
UMBRA_POT = 2.4                             # pot size of UMBRA's two potted trees (README section 10's one gesture)
UMBRA_PLANTS = ((INT_X + INT_WALL + UMBRA_POT / 2, UMBRA_BOOTH_Y + BOOTH / 2),    # in the glazed south corners,
                (PLATE - GLASS_IN - UMBRA_POT / 2, UMBRA_BOOTH_Y + BOOTH / 2))    # west of the booths and south
                                            # of column C1; the build insets the glass side like the booths
# UMBRA's extras (5c2): the library wall with its fireplace, the humidor, the piano corner, the gramophone, the
# card table, the fans and the art
UMBRA_LIBRARY_D = 1.5                       # the library wall's shelves off the west wall, with the rolling ladder
                                            # parked flat on its rail: the spine keeps 12 to cluster 5 (13.55 clear
                                            # of the wall); umbra_spine_report() checks it
UMBRA_LIBRARY = (INT_X + INT_WALL, UMBRA_DOOR_LEAF[3], INT_X + INT_WALL + UMBRA_LIBRARY_D, PARTITION_Y)   # floor to
                                            # ceiling along the spine, from the parked bookcase leaf to the partition
UMBRA_FIREPLACE_W = 6                       # the fireplace surround's width along its wall (about 1.9 m)
UMBRA_HEARTH_D = 1.5                        # the raised stone hearth in front of the surround
UMBRA_FIREPLACE = (UMBRA_LIBRARY[0], (UMBRA_LIBRARY[1] + UMBRA_LIBRARY[3] - UMBRA_FIREPLACE_W) / 2,
                   UMBRA_LIBRARY[2] + UMBRA_HEARTH_D, (UMBRA_LIBRARY[1] + UMBRA_LIBRARY[3] + UMBRA_FIREPLACE_W) / 2)
                                            # set into the library, centred on its run, with its hearth: north of
                                            # cluster 5, where the spine is widest
UMBRA_HUMIDOR = (SPEAK_DOOR_LEAF[2], PARTITION_Y - NOOK_DISPLAY_D, UMBRA_BACK[0], PARTITION_Y)   # the lit glass
                                            # humidor and whisky case on the partition, between the parked speak-door
                                            # leaf and the back-bar, as deep as the nook's glass case
UMBRA_PIANO_W = 4.5                         # a baby grand's case across the keyboard (about 1.45 m)
UMBRA_PIANO_L = 5.5                         # its case, keyboard to tail (about 1.75 m)
UMBRA_LAMP_S = 0.8                          # a floor lamp's base, square
UMBRA_PIANO = ((INT_X + INT_WALL + UMBRA_BOOTH_X[0]) / 2, UMBRA_PLANTS[0][1] + UMBRA_POT / 2 + UMBRA_PIANO_L / 2,
               FACE_N)                      # (x, y, yaw): the case's centre and the way its keyboard faces; in the
                                            # foyer inside the bar-lounge bookcase door, between the west wall and
                                            # the first booth, its tail at the south-west corner's tree


def umbra_piano_parts(p):
    """The piano corner's footprints (x0, y0, x1, y1) from (x, y, yaw), keyboard north or south: the case; the
    bench at the keyboard, as wide and deep as a chair; the floor lamp beside the bench on the case's west edge; the
    rug under them, a chair's depth past the bench (walkable)."""
    cx, cy, yaw = p
    s = 1 if yaw == FACE_N else -1
    case = (cx - UMBRA_PIANO_W / 2, cy - UMBRA_PIANO_L / 2, cx + UMBRA_PIANO_W / 2, cy + UMBRA_PIANO_L / 2)
    k = cy + s * UMBRA_PIANO_L / 2              # the keyboard edge
    bench = (cx - CHAIR_W / 2, min(k, k + s * CHAIR_DEPTH), cx + CHAIR_W / 2, max(k, k + s * CHAIR_DEPTH))
    lamp = (case[0], min(k, k + s * UMBRA_LAMP_S), case[0] + UMBRA_LAMP_S, max(k, k + s * UMBRA_LAMP_S))
    far = k + s * 2 * CHAIR_DEPTH
    rug = (case[0], min(cy - s * UMBRA_PIANO_L / 2, far), case[2], max(cy - s * UMBRA_PIANO_L / 2, far))
    return case, bench, lamp, rug


UMBRA_GRAMOPHONE_S = 2                      # the gramophone's record console, square
UMBRA_GRAMOPHONE = (PLATE - GLASS_IN - UMBRA_GRAMOPHONE_S, UMBRA_PLANTS[1][1] + UMBRA_POT / 2, PLATE - GLASS_IN,
                    UMBRA_PLANTS[1][1] + UMBRA_POT / 2 + UMBRA_GRAMOPHONE_S)   # by the south-east corner's tree,
                                            # north of it on the east glass (inset like the tree)
UMBRA_CARD_TABLE = UMBRA_CLUSTERS[0][:2]    # (x, y): the cluster whose round table is the square card table, on
                                            # the same footprint (2 CLUB_TABLE_HALF square); its four seats stay
UMBRA_ART = ((INT_X + INT_WALL, UMBRA_PLANTS[0][1] + UMBRA_POT / 2, INT_X + INT_WALL, UMBRA_DOOR[0]),
             (INT_X + INT_WALL, PARTITION_Y, SPEAK_DOOR[0], PARTITION_Y),
             (UMBRA_BACK[0], PARTITION_Y, UMBRA_BAR[0], PARTITION_Y),
             (UMBRA_BAR[2], PARTITION_Y, UMBRA_BACK[2], PARTITION_Y),
             (UMBRA_BANQUETTES[1][0], PARTITION_Y, UMBRA_BANQUETTES[1][2], PARTITION_Y))   # wall lines (x0, y0, x1,
                                            # y1) for salon-hung art in gold frames: the west wall over the piano;
                                            # the partition west of the speak door, over the back-bar's two ends
                                            # and over the north banquette (wall-hung, not registered)
UMBRA_COFFER_PITCH = 12                     # UMBRA's coffer grid, over the seating field only
UMBRA_CHANDELIER_CLEAR = 3                  # a coffer beam stops this far from a chandelier's centre
UMBRA_COFFER_W = 1                          # coffer beam width
UMBRA_COFFER_FIELD = (UMBRA_SPINE[1], UMBRA_BOOTH_Y + BOOTH, UMBRA_BANQUETTES[0][0] - BANQUETTE_REACH,
                      UMBRA_FRONT - BAR_STOOL_SET - STOOL_HALF)   # (x0, y0, x1, y1) the seating field under the
                                            # coffers: east of the spine, between the booths and the bar stools,
                                            # west of the east banquette's reach
UMBRA_FAN_COUNT = 4                         # wicker ceiling fans in UMBRA's coffer bays
UMBRA_FAN_R = 2                             # a fan's blade radius (about 1.3 m across)


def umbra_fans():
    """Fan centres (x, y): the UMBRA_FAN_COUNT whole coffer bays farthest from any chandelier, among the bays that
    hold no chandelier and clear every column's face."""
    x0, y0, x1, y1 = UMBRA_COFFER_FIELD
    p = UMBRA_COFFER_PITCH
    bays = [(x0 + i * p, y0 + j * p, x0 + (i + 1) * p, y0 + (j + 1) * p)
            for i in range(int((x1 - x0) // p)) for j in range(int((y1 - y0) // p))]
    free = [b for b in bays if not any(b[0] <= x <= b[2] and b[1] <= y <= b[3] for (x, y) in UMBRA_CHANDELIERS)
            and all(math.hypot(max(b[0] - x, 0, x - b[2]), max(b[1] - y, 0, y - b[3])) >= COL_R for (x, y) in COLS)]
    far = sorted(free, key=lambda b: -min(math.hypot((b[0] + b[2]) / 2 - x, (b[1] + b[3]) / 2 - y)
                                          for (x, y) in UMBRA_CHANDELIERS))
    return tuple(sorted(((b[0] + b[2]) / 2, (b[1] + b[3]) / 2) for b in far[:UMBRA_FAN_COUNT]))


UMBRA_FANS = umbra_fans()


def umbra_coffers():
    """Coffer beam centre lines (x0, y0, x1, y1): a regular grid at UMBRA_COFFER_PITCH over the seating field
    (UMBRA_COFFER_FIELD), each beam broken where it passes within UMBRA_CHANDELIER_CLEAR of a chandelier, so the
    larger coffer holds it, and stopped at any column's face."""
    x0, y0, x1, y1 = UMBRA_COFFER_FIELD
    beams = []
    for horizontal, lo, hi, a0, a1 in ((True, y0, y1, x0, x1), (False, x0, x1, y0, y1)):
        c = lo + UMBRA_COFFER_PITCH
        while c < hi:
            cuts = []
            for (px, py, rad, edge) in [(x, y, UMBRA_CHANDELIER_CLEAR, 0) for (x, y) in UMBRA_CHANDELIERS] + \
                                       [(x, y, COL_R, UMBRA_COFFER_W / 2) for (x, y) in COLS]:
                # a beam also stops where its near edge meets a column's face
                off = max(abs((py - c) if horizontal else (px - c)) - edge, 0)
                if off < rad:
                    h = math.sqrt(rad ** 2 - off ** 2)
                    m = px if horizontal else py
                    if m + h > a0 and m - h < a1:   # only cuts that fall on this beam's run
                        cuts.append((m - h, m + h))
            pos = a0
            for (u, w) in sorted(cuts) + [(a1, a1)]:
                u = min(u, a1)
                if u > pos:
                    seg = (pos, c, u, c) if horizontal else (c, pos, c, u)
                    beams.append(tuple(round(v, 2) for v in seg))   # rounded: no float noise in the export
                pos = max(pos, w)
            c += UMBRA_COFFER_PITCH
    return tuple(beams)


UMBRA_COFFERS = umbra_coffers()
TINTED_GLASS = ((INT_X, PLATE - GLASS_IN, PLATE - GLASS_IN, PLATE - GLASS_IN),         # the lower facade east of
                (PLATE - GLASS_IN, GLASS_IN, PLATE - GLASS_IN, PLATE - GLASS_IN),        # INT_X as lines (north,
                (INT_X, GLASS_IN, PLATE - GLASS_IN, GLASS_IN))                           # east, south): black-tinted
                                            # glass, no wall behind
VIP_RAILS = vip_rails()

# ---------------------------------------------------------------- ECLIPSE fit-out: furniture, dressing and rig
DOOR_LEAF_T = 0.4                           # door leaf thickness: the build's Kit.Detail.LEAF_T, which the parked
                                            # flush-door leaf below is registered with
CLUB_DOOR_LEAF = (INT_X - DOOR_LEAF_T, CLUB_DOOR[1], INT_X, 2 * CLUB_DOOR[1] - CLUB_DOOR[0])   # the flush door
                                            # parked open flat on the HWA face, north of its opening (hinged there)
CLUB_PLAQUE_W = 2                           # backlit ECLIPSE plaque beside the flush door: a hand span wide
CLUB_PLAQUE_GAP = 1                         # door jamb to the plaque: room for the door's edge-glow frame
CLUB_DOOR_PLAQUE = (CLUB_DOOR[0] - CLUB_PLAQUE_GAP - CLUB_PLAQUE_W, CLUB_DOOR[0] - CLUB_PLAQUE_GAP)   # (y range) on
                                            # INT_X's HWA face, south of the door: the parked leaf covers the north
LEDGE_D = 1                                 # leaning ledges (pit rail, walls, column rings): a drink and a forearm
                                            # deep, out from the rail line or the wall face
LEDGE_FOOT_SET = 0.7                        # rail line or wall face to the foot rail's centre: under the ledge, so
                                            # a standing guest's toes find it and the footprint stays LEDGE_D
CLUB_COL_RINGS = tuple((x, y) for (x, y) in COLS if x > INT_X and y > PARTITION_Y)   # C2 and C3, the columns
                                            # standing in ECLIPSE: each wears a drink-ledge ring at standing height
CLUB_COL_RING_R = COL_R + LEDGE_D           # the ring's outer radius, as deep as the other ledges; furniture keeps
                                            # CLEAR_AISLE from it for the people standing there
club_ring_keep = CLUB_COL_RING_R + CLEAR_AISLE   # a ring's centre to the nearest furniture (lower case: not exported)

# HWA lower's decor in its empty spots (brief 21): the column wraps on B2, A1 and B1, the tea alcove under the stair
# landing and the art screen at the stair foot. A wrap stands on its column (registered solid, so the column rule
# does not measure it against its own column; walking stops at it); every other piece of furniture keeps
# CLEAR_AISLE from a wrap's bench fronts and ledges, as from ECLIPSE's drink rings, for the people sitting and
# standing there (clearance_report, "column wraps").
COL_BENCH_SEAT = CHAIR_DEPTH                # a wrap bench's seat depth: a chair's
COL_BENCH_BACK = 0.5                        # its back: a charcoal pad on the column, which is the backrest (a literal:
                                            # the one free depth of the wrap; the bench's footprint follows from it)
COL_BENCH_D = COL_BENCH_BACK + COL_BENCH_SEAT   # the column's face to the bench's front (brass edge)
COL_A1 = (RING[0], RING[0])                 # the two round columns that take a wrap: A1 in the pocket west of the
COL_B1 = (RING[1], RING[0])                 # glass bar, B1 among the open-floor table, the booths and the nook
A1_BENCH_A0 = 30                            # where A1's bench starts (its end is 135): the part facing the pocket's
                                            # mouth and the north shelves; A1's east face from -45 is a ledge, with
                                            # the lounge pair east of it (brief 21 item 13). A literal: the pair keeps
                                            # CLEAR_AISLE to the bench as well as to the ledge from here
COL_BENCH_ARCS = (                          # (cx, cy, r0, r1, a0, a1) annular sectors (degrees anticlockwise from
                                            # plan east), each a run of bench following the round:
    (*COL_A1, COL_R, COL_R + COL_BENCH_D, A1_BENCH_A0, 135),   # A1's side facing the pocket's open floor and its
                                            # mouth by the glass bar; its other half faces the perimeter walls 7 off
    (*COL_B1, COL_R, COL_R + COL_BENCH_D, 5, 55),      # B1's north-east, toward the UMBRA-door lane, between the
                                            # nook's HWA screen and the north-east booth's back
    (*COL_B1, COL_R, COL_R + COL_BENCH_D, 110, 135),   # B1's north-west, between the north-west booth's back and the
                                            # open-floor table's corner
)
COL_LEDGE_ARCS = (                          # (cx, cy, r0, r1, a0, a1) drink ledges (LEDGE_D, top at COUNTER_Z)
                                            # following the round where a bench does not run:
    (*COL_A1, COL_R, COL_R + LEDGE_D, 135, 315),       # A1's wall side: CLEAR_AISLE stays to both walls
    (*COL_B1, COL_R, COL_R + LEDGE_D, 210, 315),       # B1's south side, toward the south wall's shelves, from
                                            # clear of the open-floor table's corner (the way round it to the
                                            # table's south chairs and the shelves stays an aisle wide)
    (*COL_A1, COL_R, COL_R + LEDGE_D, -45, A1_BENCH_A0),   # A1's east face, between the ledge's wall side and
                                            # the bench, facing the lounge pair
)
                                            # B1's other faces are too close to furniture for CLEAR_AISLE in front
                                            # of a bench or a ledge (the open-floor table's end west, the nook's
                                            # screen east, the north-east booth's back north): they stay bare
_ca, _cs = CROSS_ARM / 2, CROSS_SPAN / 2    # the cross's half arm and half span (lower case: not exported)
_cd = _ca + COL_BENCH_D
COL_CROSS_BENCH_SET = HWA_PIECE_GAP         # a B2 bench leg stops this short of its arm's end: the arm's corner
                                            # stays clean, and the band under the south arm to the north-west
                                            # booth keeps its CLEAR_PRIMARY with room to spare
_ce = _cs - COL_CROSS_BENCH_SET
COL_CROSS_BENCHES = tuple(                  # (x0, y0, x1, y1, facing degrees) B2's benches: one L in each of the
    b for (sx, sy) in ((1, 1), (-1, 1), (-1, -1), (1, -1))   # cross's four inside corners, inside its square (its
    for b in (                              # arm ends face routes: the core corridor, the band to the UMBRA door,
                                            # the lane to the bar-lounge wall); each leg runs from the corner block to
                                            # the arm's end, along an arm's side face, facing out of it
        (min(CROSS[0] + sx * _cd, CROSS[0] + sx * _ce), min(CROSS[1] + sy * _ca, CROSS[1] + sy * _cd),
         max(CROSS[0] + sx * _cd, CROSS[0] + sx * _ce), max(CROSS[1] + sy * _ca, CROSS[1] + sy * _cd),
         90 if sy > 0 else 270),
        (min(CROSS[0] + sx * _ca, CROSS[0] + sx * _cd), min(CROSS[1] + sy * _cd, CROSS[1] + sy * _ce),
         max(CROSS[0] + sx * _ca, CROSS[0] + sx * _cd), max(CROSS[1] + sy * _cd, CROSS[1] + sy * _ce),
         0 if sx > 0 else 180)))
COL_CROSS_CORNERS = tuple(                  # (x0, y0, x1, y1) the walnut corner block where an L's legs meet: a
    (min(CROSS[0] + sx * _ca, CROSS[0] + sx * _cd), min(CROSS[1] + sy * _ca, CROSS[1] + sy * _cd),   # side table
     max(CROSS[0] + sx * _ca, CROSS[0] + sx * _cd), max(CROSS[1] + sy * _ca, CROSS[1] + sy * _cd))   # at seat height
    for (sx, sy) in ((1, 1), (-1, 1), (-1, -1), (1, -1)))
COL_CROSS_LEDGES = ((CROSS[0] - _ca, CROSS[1] + _cs, CROSS[0] + _ca, CROSS[1] + _cs + LEDGE_D, 90),)   # (x0, y0,
                                            # x1, y1, facing) B2's drink ledge on its north arm's end, the one end
                                            # whose band to the next booth is wider than an aisle
COL_ART_PANELS = tuple(                     # (x, y, facing degrees) each hanging art panel's anchor on its column's
                                            # face: a tall ink painting or calligraphy hung from a rail under the
                                            # ceiling, its own picture light over it
    tuple(round(c, 2) for c in p) for p in   # (rounded: no float noise in the export)
    [(CROSS[0] + _cs * math.cos(math.radians(a)), CROSS[1] + _cs * math.sin(math.radians(a)), a)
     for a in (0, 90, 180, 270)] +          # B2: one on each arm's end
    [(c[0] + COL_R * math.cos(math.radians(a)), c[1] + COL_R * math.sin(math.radians(a)), a)
     for (c, a) in ((COL_A1, 15), (COL_A1, 75),   # A1: over its east ledge (the lounge pair's) and its bench
                    (COL_B1, 30), (COL_B1, 165))])   # B1: over its north-east bench, and on its bare west face
# the tea alcove (bangseok style) under the landing, east of the walk-under lane: from the light shaft's west face
# to the east flight's east edge, from the void's south line (the 12 walkway along the glass bar stays) to the two
# HWA planters at the shaft's foot. One soban stands in its middle, long axis north-south, its cushions on its east
# and west sides with the platform's open floor behind them (seating floats off the walls: rules.md)
TEA_ALCOVE = (SHAFT[0], VOID[1], FLIGHT_W[1][1], SHAFT[1] - HWA_PLANTER)   # (x0, y0, x1, y1) its raised floor
TEA_ALCOVE_RISE = STAIR_RISER               # one riser, as the west room's floor-seating platform
_tm = ((TEA_ALCOVE[0] + TEA_ALCOVE[2]) / 2, (TEA_ALCOVE[1] + TEA_ALCOVE[3]) / 2)   # the alcove's middle
TEA_SOBAN = (_tm[0] - TABLE_DEPTH_SMALL / 2, _tm[1] - SEAT_PITCH, _tm[0] + TABLE_DEPTH_SMALL / 2, _tm[1] + SEAT_PITCH)
                                            # (x0, y0, x1, y1) the low tea table at SOBAN_Z: the west room's soban's
                                            # top (a 4-seat grill table's), long axis north-south
TEA_CUSHIONS = tuple((_tm[0] + s_ * (TABLE_DEPTH_SMALL / 2 + CHAIR_GAP + FLOOR_CUSHION / 2),
                      _tm[1] + t * SEAT_PITCH / 2, 0 if s_ < 0 else 180)
                     for s_ in (-1, 1) for t in (-1, 1))   # (x, y, facing) floor cushions, two on each long side, a
                                            # chair's gap off it, facing it
# the art screen: a free-standing byeongpung painted with an ink landscape, against the core's south face east of
# the core door, on the east flight's line, so a guest coming down the stair faces it over the HWA inlay
ART_SCREEN = (FLIGHT_W[1][0], CORE[1] - HWA_PIECE_GAP - BYEONGPUNG_D, FLIGHT_W[1][1], CORE[1] - HWA_PIECE_GAP)
                                            # (x0, y0, x1, y1) its zigzag's footprint, a piece gap off the core wall


def pit_ledges():
    """The PIT_RAILS segments that carry a leaning ledge, as (x0, y0, x1, y1) lines: the west runs, stopped half a
    primary route past the vestibule's corners so the 12-wide routes round its inner door keep their width, and
    the north runs, stopped where their footprint keeps CLEAR_AISLE from C3's ring. The south runs face the aisle
    to the VIP gap (VIP rail to pit 6.8, less than a ledge plus an aisle), so they stay plain rails."""
    px0, py0, px1, py1 = DANCE
    lo, hi = VESTIBULE[1] - CLEAR_PRIMARY / 2, VESTIBULE[3] + CLEAR_PRIMARY / 2
    rx, ry = max(CLUB_COL_RINGS, key=lambda c: c[1])   # C3, north-east of the pit
    stop = math.floor(rx - math.sqrt(club_ring_keep ** 2 - (ry - py1 - LEDGE_D) ** 2))   # whole stud
    out = []
    for (x0, y0, x1, y1) in PIT_RAILS:
        if x0 == x1 == px0:
            for (a, b) in ((y0, min(y1, lo)), (max(y0, hi), y1)):
                if b > a:
                    out.append((x0, a, x1, b))
        elif y0 == y1 == py1:
            out.append((x0, y0, min(x1, stop), y1))
    return tuple(out)


PIT_LEDGES = pit_ledges()
CLUB_WALL_LEDGES = (                        # (x0, y0, x1, y1, face): wall lines carrying a leaning ledge (standing
                                            # only); face = plan yaw its front faces, away from the wall
    (INT_X + INT_WALL, PARTITION_Y + PARTITION_T + SPEAK_DOOR[1] - SPEAK_DOOR[0], INT_X + INT_WALL, VESTIBULE[1],
     FACE_E),                               # west wall south of the vestibule, from a door's width north of the
                                            # partition: clear of the bookcase leaf's swing and its walk target
    (INT_X + INT_WALL + LEDGE_D, VESTIBULE[1], VESTIBULE[2], VESTIBULE[1], FACE_S),   # the vestibule's south wall,
                                            # outside, meeting the west-wall ledge at its outer edge
)


def ledge_box(x0, y0, x1, y1, face):
    """Footprint of a ledge on the wall line or rail line (x0, y0)-(x1, y1), LEDGE_D deep toward its front."""
    d = LEDGE_D
    return {FACE_E: (x0, y0, x0 + d, y1), FACE_W: (x0 - d, y0, x0, y1),
            FACE_N: (x0, y0, x1, y0 + d), FACE_S: (x0, y0 - d, x1, y0)}[face]


def pit_ledge_face(seg):
    """The club-floor side of a pit ledge: west runs face west, north runs north."""
    return FACE_W if seg[0] == seg[2] else FACE_N


CLUB_HIGHTOP_R = 1.5                        # round counter-height top (brass footring): four drinks and elbows
CLUB_HIGHTOP_STOOL_OFF = round(CLUB_HIGHTOP_R + CLUB_CHAIR_GAP + STOOL_HALF, 2)   # top centre to a stool's centre:
                                            # tucked in as UMBRA's chairs at their tables (rounded: no float noise)
CLUB_HIGHTOP_REACH = round(CLUB_HIGHTOP_STOOL_OFF + STOOL_HALF, 2)   # top centre to a stool's outer edge
club_hightop_steps = {2: (0, 180), 3: (0, 90, 270), 4: (0, 90, 180, 270)}   # stool yaws from the first: two face
                                            # each other, three leave the side opposite the first open
club_north_y = DANCE[3] + LEDGE_D + CLEAR_AISLE + CLUB_HIGHTOP_R   # the north band's high-top row: an aisle off
                                            # the pit's north ledges (lower case: not exported)
CLUB_HIGHTOPS = (                           # (x, y, stools, yaw): stools at bar height, the first at plan yaw `yaw`
                                            # from the top's centre (0 north, 90 west), the rest per the steps above
    (156, 92, 2, 0), (156, 106, 2, 0), (156, 120, 2, 0),   # west floor: two-tops midway between the west-wall
                                            # ledge and the VIP rail, stools north and south, at a top's reach
                                            # both ways plus an aisle (14)
    (158, 141, 4, 0),                       # the west floor's north end, past the VIP rail's corner
    (218.5, 89, 2, FACE_W), (218.5, 100, 2, FACE_W),   # south-east corner, between the VIP rail and the east
                                            # banquette, south of C2's ring
)


def hightop_stools(top):
    """Stool centres and the plan yaw each faces (toward the top) round one CLUB_HIGHTOPS entry."""
    x, y, n, yaw = top
    out = []
    for s in club_hightop_steps[n]:
        a = (yaw + s) % 360
        t = math.radians(a)
        out.append((round(x - CLUB_HIGHTOP_STOOL_OFF * math.sin(t), 2), round(y + CLUB_HIGHTOP_STOOL_OFF * math.cos(t), 2),
                    (a + FACE_S) % 360))    # FACE_S is half a turn: the stool faces back toward the top
    return tuple(out)


def standing_box(top):
    """Footprint of a standing high-top: the top alone."""
    x, y = top
    return (x - CLUB_HIGHTOP_R, y - CLUB_HIGHTOP_R, x + CLUB_HIGHTOP_R, y + CLUB_HIGHTOP_R)


def hightop_box(top):
    """Axis-aligned footprint of a high-top and its stools."""
    x, y = top[0], top[1]
    xs = [x - CLUB_HIGHTOP_R, x + CLUB_HIGHTOP_R] + [sx + d * STOOL_HALF for (sx, _, _) in hightop_stools(top)
                                                     for d in (-1, 1)]
    ys = [y - CLUB_HIGHTOP_R, y + CLUB_HIGHTOP_R] + [sy + d * STOOL_HALF for (_, sy, _) in hightop_stools(top)
                                                     for d in (-1, 1)]
    return (round(min(xs), 2), round(min(ys), 2), round(max(xs), 2), round(max(ys), 2))


CLUB_HIGHTOP_STOOLS = tuple(hightop_stools(t) for t in CLUB_HIGHTOPS)   # per top: (x, y, yaw faced) of each stool
# the west nook (brief 21 items 7-9): A2, the one west column bare in open floor, in the pocket between west rooms
# 2 and 3 (A3 stands inside north room 1), becomes a standing-drinks nook with a small library: drink ledges on A2's
# east and west faces, a standing high-top in each south corner, a deep cognac reading chair in each north corner
# with its side table and lamp on A2's side, library shelving on the south room wall. Every piece stays
# CLEAR_COLUMN off A2 and CLEAR_AISLE off its ledges
COL_A2 = (RING[0], RING[1])
WEST_NOOK = (LOWER_WALL[1], WEST_ROOMS[1][1], WEST_ROOM_X - HWA_SCREEN_T, WEST_ROOMS[2][0])   # (x0, y0, x1, y1) the
                                            # pocket: perimeter wall to the screens at its mouth, room wall to room wall
WEST_NOOK_LEDGES = (                        # (cx, cy, r0, r1, a0, a1) A2's drink ledges, as COL_LEDGE_ARCS
    (*COL_A2, COL_R, COL_R + LEDGE_D, -30, 30),        # its east face, toward the pocket's mouth, short of the
                                            # turns from the mouth into the north and south bands
    (*COL_A2, COL_R, COL_R + LEDGE_D, 150, 210),       # its west face, short of the corner pieces; CLEAR_AISLE stays
)                                           # to the perimeter wall (north and south faces bare: the shelves face them)
WEST_NOOK_TABLES = tuple((round(x, 2), round(WEST_NOOK[1] + HWA_SHELF_D + HWA_PIECE_GAP + CLUB_HIGHTOP_R, 2))
                         for x in (WEST_NOOK[0] + HWA_PIECE_GAP + CLUB_HIGHTOP_R,
                                   WEST_NOOK[2] - HWA_PIECE_GAP - CLUB_HIGHTOP_R))   # (x, y) the two standing
                                            # high-tops (CLUB_HIGHTOP_R, counter height, brass foot ring), a piece gap
                                            # off the wall or screen and off the shelves' line
WEST_NOOK_FLOAT = 1.5                       # a reading chair's back and side off the walls: the user's exception to
                                            # seating off walls (rules.md; DECISIONS b21-15), a snug reading corner;
                                            # a literal: the most the pocket gives, as a chair any further out comes
                                            # within CLEAR_COLUMN of A2
WEST_NOOK_CHAIRS = tuple((round(x, 2), round(WEST_NOOK[3] - WEST_NOOK_FLOAT - CLUB_CHAIR_HALF, 2), 270)
                         for x in (WEST_NOOK[0] + WEST_NOOK_FLOAT + CLUB_CHAIR_HALF,
                                   WEST_NOOK[2] - WEST_NOOK_FLOAT - CLUB_CHAIR_HALF))   # (x, y, facing) facing the
                                            # pocket, south
WEST_NOOK_SIDE_R = CHAIR_W / 2             # a reading chair's round side table: a chair's width across
WEST_NOOK_SIDES = tuple((round(x + s_ * (CLUB_CHAIR_HALF + CLUB_CHAIR_GAP + WEST_NOOK_SIDE_R), 2),
                         round(WEST_NOOK[3] - WEST_NOOK_FLOAT - WEST_NOOK_SIDE_R, 2))
                        for (x, _, _), s_ in zip(WEST_NOOK_CHAIRS, (1, -1)))   # (x, y) each on its chair's A2 side,
                                            # its back line with the chair's, the reading lamp on it
WEST_NOOK_SHELVES = (                       # (x0, y0, x1, y1, facing) library shelving on the south room wall,
    (round(WEST_NOOK_TABLES[0][0] + CLUB_HIGHTOP_R + STAND_REACH, 2), WEST_NOOK[1],   # between the high-tops' standing
     round(WEST_NOOK_TABLES[1][0] - CLUB_HIGHTOP_R - STAND_REACH, 2), WEST_NOOK[1] + HWA_SHELF_D, 90),   # room; the north wall
)                                           # stays bare: the band behind the reading chairs to it is narrower than
                                            # an aisle where it passes them, so no shelf there could be reached
WEST_NOOK_PANEL = (COL_A2[0] + COL_R, COL_A2[1], 0)   # (x, y, facing) its art panel, over the east ledge
# A1's lounge pocket (brief 21 items 10 and 13): two deep cognac lounge chairs (CLUB_CHAIR_HALF, as the west nook's)
# face to face across a round low table (CLUB_TABLE_HALF) in the open floor east of A1, CLEAR_AISLE off A1's east
# ledge, the south chair a piece gap north of the pocket's south-east planter's line; a floor lamp (UMBRA_LAMP_S)
# on the table's glass side. (Four chairs do not fit: CLEAR_COLUMN and the entrance's aisle to the shelves leave a
# band too narrow for them)
_a1y = LOWER_WALL[1] + HWA_PLANTER + HWA_PIECE_GAP + CLUB_CHAIR_HALF   # the south chair's centre
_a1x = COL_A1[0] + COL_R + LEDGE_D + CLEAR_AISLE + CLUB_CHAIR_HALF
A1_LOUNGE_CHAIRS = ((_a1x, _a1y, 90), (_a1x, _a1y + 2 * CLUB_CHAIR_OFF, 270))   # (x, y, facing) south, north
A1_LOUNGE_TABLE = (_a1x, _a1y + CLUB_CHAIR_OFF)   # (x, y) the low table's centre
_a1l = (_a1x + CLUB_TABLE_HALF + CLUB_CHAIR_GAP, A1_LOUNGE_TABLE[1] - UMBRA_LAMP_S / 2)
A1_LOUNGE_LAMP = tuple(round(c, 2) for c in (*_a1l, _a1l[0] + UMBRA_LAMP_S, _a1l[1] + UMBRA_LAMP_S))   # (x0, y0,
                                            # x1, y1) its base (rounded: no float noise in the export)
CLUB_STANDING_TOPS = ((176, club_north_y), (185, club_north_y), (203.5, club_north_y))   # (x, y) standing high-tops
                                            # (CLUB_HIGHTOP_R, no stools): the north band's drink zone between the
                                            # pit's north ledges and the sunken lounge, an aisle from each. The
                                            # first stands CLEAR_PRIMARY clear of the service bar's stools, the
                                            # second an aisle east of it, west of the pit's north opening (x 189-201,
                                            # kept clear); the third east of the opening, CLEAR_AISLE from C3's ring.
                                            # Registered as the top alone: guests stand in the aisles round it, as
                                            # at the ledges
CLUB_BANQUETTE_SEAT = 2.5                   # ECLIPSE's low black-leather lounge seats: a deep seat
CLUB_BANQUETTE_BACK = 1                     # and an upholstered back
CLUB_BANQUETTE_D = CLUB_BANQUETTE_SEAT + CLUB_BANQUETTE_BACK
# HWA lower's bar-lounge horseshoe booths (brief 20), one round each LOUNGE_GROUPS centre, open at LOUNGE_BOOTH_OPEN
LOUNGE_BOOTH_WRAP = 270                     # the banquette's wrap round its table (degrees): the user's horseshoe
                                            # (brief 20 answer 3), one gap of the rest to get in
LOUNGE_BOOTH_SEATS = 5                      # Seat parts along the banquette: the user's "about 5" (answer 2)
LOUNGE_BOOTH_TABLE_R = BOOTH_TABLE_HALF     # round dark-stone low table's radius: as wide as a U booth's table
LOUNGE_BOOTH_SEAT = CLUB_BANQUETTE_SEAT     # seat depth and upholstered back: ECLIPSE's low lounge banquette, the
LOUNGE_BOOTH_BACK = CLUB_BANQUETTE_BACK     # house's banquette at a low table
LOUNGE_BOOTH_FRONT_R = LOUNGE_BOOTH_TABLE_R + BANQUETTE_GAP   # table centre to the seat front: a banquette's gap
LOUNGE_BOOTH_SEAT_R = LOUNGE_BOOTH_FRONT_R + LOUNGE_BOOTH_SEAT / 2   # to each Seat part's centre (mid seat)
LOUNGE_BOOTH_R = LOUNGE_BOOTH_FRONT_R + LOUNGE_BOOTH_SEAT + LOUNGE_BOOTH_BACK   # to the back's outer face: the
                                            # booth's footprint radius
assert math.radians(LOUNGE_BOOTH_WRAP) * LOUNGE_BOOTH_SEAT_R >= LOUNGE_BOOTH_SEATS * SEAT_PITCH, \
    "the bar-lounge banquette is too short for its seats at a grill-table seat pitch"
CLUB_COCKTAIL_R = 1.2                       # low round cocktail table in front of a banquette
CLUB_BANQUETTE_PITCH = 2 * SEAT_PITCH       # one cocktail table per two seats
club_e = PLATE - GLASS_IN                   # the club's east and north tinted glass line (lower case: not exported)
CLUB_BANQUETTES = (                         # (x0, y0, x1, y1, face): runs against a wall or the tinted glass (the
                                            # build insets a glass-side back by MULLION_D / 2); face = plan yaw the
                                            # seats face
    (club_e - CLUB_BANQUETTE_D, PARTITION_Y + PARTITION_T, club_e, 110, FACE_W),   # east glass south of C2: it
                                            # ends where its last table keeps CLEAR_AISLE from C2's ring
    (club_e - CLUB_BANQUETTE_D, 130, club_e, DJ_PLATFORM[1], FACE_W),   # east glass from C2 (its first table keeps
                                            # CLEAR_AISLE from the ring) to the DJ's south speaker
    (club_e - CLUB_BANQUETTE_D, DJ_PLATFORM[3], club_e, 206, FACE_W),   # east glass from the DJ's north speaker,
                                            # ending 14 south of C3: out of the corner round C3
    (INT_X + INT_WALL, VESTIBULE[3], INT_X + INT_WALL + CLUB_BANQUETTE_D, VESTIBULE[3] + CLEAR_AISLE, FACE_E),
                                            # the west-wall lounge alcove between the vestibule and the back-bar,
                                            # an aisle long: its table keeps CLEAR_AISLE from the service bar's end
)


def banquette_tables(run):
    """Cocktail-table centres (x, y) along a banquette run, BANQUETTE_GAP off its seat front, one per
    CLUB_BANQUETTE_PITCH; a run shorter than the pitch takes one table at its middle."""
    x0, y0, x1, y1, face = run
    along = (y0, y1) if face in (FACE_E, FACE_W) else (x0, x1)
    cs = pitch_row(*along, CLUB_BANQUETTE_PITCH) or [sum(along) / 2]
    off = BANQUETTE_GAP + CLUB_COCKTAIL_R
    if face == FACE_W:
        return tuple((round(x0 - off, 2), c) for c in cs)
    if face == FACE_E:
        return tuple((round(x1 + off, 2), c) for c in cs)
    if face == FACE_S:
        return tuple((c, round(y0 - off, 2)) for c in cs)
    return tuple((c, round(y1 + off, 2)) for c in cs)


CLUB_BANQUETTE_TABLES = tuple(banquette_tables(r) for r in CLUB_BANQUETTES)   # per run, in order
CLUB_BANQUETTE_SEATS = tuple(round(max(r[2] - r[0], r[3] - r[1]) / SEAT_PITCH) for r in CLUB_BANQUETTES)   # seats
                                            # per run at SEAT_PITCH, to the nearest whole seat
CLUB_LOUNGE_DROP = PIT_DEPTH / 2            # the sunken sofa lounge: one of the pit's two risers down
CLUB_LOUNGE = (math.ceil(SERVICE_FRONT + BAR_STOOL_SET + STOOL_HALF + CLEAR_AISLE),   # (x0, y0, x1, y1) along the
               club_north_y + CLUB_HIGHTOP_R + CLEAR_AISLE,   # north glass: an aisle (whole stud) east of the
               CLUB_COL_RINGS[-1][0] - club_ring_keep, club_e)   # service bar's stools, an aisle north of the
                                            # north high-tops, and out of C3's corner (CLEAR_AISLE from its ring)
CLUB_COFFEE_HALF = (SEAT_PITCH - BANQUETTE_GAP, 1.5)   # lit coffee table (half x, half y): the sofa across it seats
                                            # two at SEAT_PITCH; 3 deep, an arm's reach from every seat
CLUB_SOFA_D = CLUB_BANQUETTE_D              # the lounge sofas: the banquettes' seat and back
club_group_w = 2 * (CLUB_COFFEE_HALF[0] + BANQUETTE_GAP + CLUB_SOFA_D)   # a sofa group's width (not exported)
CLUB_SOFA_GROUPS = tuple((x, CLUB_LOUNGE[1] + CLUB_SOFA_D + BANQUETTE_GAP + CLUB_COFFEE_HALF[1])
                         for x in (CLUB_LOUNGE[0] + club_group_w / 2, CLUB_LOUNGE[2] - club_group_w / 2))   # coffee
                                            # table centres: one U of sofas at each end of the lounge, open north to
                                            # the glass and the city, the step opening between them


def sofa_group(g):
    """The three sofas (x0, y0, x1, y1, face) of a lounge group round its coffee table at g: one along the lounge's
    south edge facing the city, one each side facing in, as long as the table is deep plus BANQUETTE_GAP."""
    cx, cy = g
    h, d, y0 = club_group_w / 2, CLUB_SOFA_D, CLUB_LOUNGE[1]
    ye = cy + CLUB_COFFEE_HALF[1]
    return ((cx - h, y0, cx + h, y0 + d, FACE_N), (cx - h, y0 + d, cx - h + d, ye, FACE_E),
            (cx + h - d, y0 + d, cx + h, ye, FACE_W))


CLUB_SOFAS = tuple(s for g in CLUB_SOFA_GROUPS for s in sofa_group(g))   # (x0, y0, x1, y1, face), three per group
CLUB_SOFA_SEATS = tuple(round(max(s[2] - s[0] - (2 * CLUB_SOFA_D if s[4] == FACE_N else 0), s[3] - s[1])
                              / SEAT_PITCH) for s in CLUB_SOFAS)   # seats per sofa (the south one between the
                                            # side sofas), to the nearest whole seat
VIP_RAIL_TABLE_D = 2                        # counter-height table inside the VIP rail's north run: a bucket deep
VIP_HOST_STAND = (VIP_GAP[1], VIP_RAIL_Y - (SECURITY_PODIUM[3] - SECURITY_PODIUM[1]),
                  VIP_GAP[1] + SECURITY_PODIUM[2] - SECURITY_PODIUM[0], VIP_RAIL_Y)   # the vestibule podium's size, on
                                            # the ledge against the rail at the gap's east jamb: the gap stays whole
VIP_RAIL_TABLE = ((VIP_LEDGE[0], VIP_RAIL_Y - VIP_RAIL_TABLE_D, VIP_GAP[0], VIP_RAIL_Y),
                  (VIP_HOST_STAND[2], VIP_RAIL_Y - VIP_RAIL_TABLE_D,
                   min(VIP_LEDGE[2], CLUB_COL_RINGS[0][0] - club_ring_keep), VIP_RAIL_Y))   # both sides of the gap,
                                            # looking down at the pit and the DJ; the east one stops CLEAR_AISLE
                                            # (through the rail) from C2's ring
VIP_RAIL_STOOL_Y = VIP_RAIL_Y - VIP_RAIL_TABLE_D - BAR_STOOL_SET   # stools on the tables' south side
VIP_RAIL_STOOLS = tuple(tuple(pitch_row(t[0], t[2], SERVICE_STOOL_PITCH)) for t in VIP_RAIL_TABLE)   # (x) per
                                            # table, at the club's bar-stool pitch
VIP_DANCE_TILE = 4                          # the VIP dance inlay's lit tiles, square: a dancer's spot each, a body width
                                            # plus elbow room (Kit asserts it holds ClubLife's pit spot spacing)
VIP_DANCE_TILES = (4, 2)                    # tiles across (x) and deep (y): eight spots for 4 to 6 dancers, so some
                                            # stay free to drift to; two deep is what the aisles either side leave
vip_dance_c = ((VIP_LEDGE[0] + VIP_LEDGE[2]) / 2,
               round((VIP_BOOTH_Y + BOOTH + VIP_RAIL_STOOL_Y - STOOL_HALF) / 2))   # the open floor's middle: the
                                            # ledge's centre line (between the VIP speaker pair), halfway from the booth
                                            # fronts to the rail stools, on a whole stud (lower case: not exported)
CLUB_VIP_DANCE = (vip_dance_c[0] - VIP_DANCE_TILES[0] * VIP_DANCE_TILE / 2,
                  vip_dance_c[1] - VIP_DANCE_TILES[1] * VIP_DANCE_TILE / 2,
                  vip_dance_c[0] + VIP_DANCE_TILES[0] * VIP_DANCE_TILE / 2,
                  vip_dance_c[1] + VIP_DANCE_TILES[1] * VIP_DANCE_TILE / 2)   # the VIP dance inlay, flush in the
                                            # ledge's top; registered as an item (its dancers stand there), so the
                                            # aisles round it to the booths, the rail stools and the restroom door keep
                                            # CLEAR_AISLE
CLUB_VIP_DANCE_SPOTS = tuple((CLUB_VIP_DANCE[0] + (i + 0.5) * VIP_DANCE_TILE,
                              CLUB_VIP_DANCE[1] + (j + 0.5) * VIP_DANCE_TILE)
                             for j in range(VIP_DANCE_TILES[1]) for i in range(VIP_DANCE_TILES[0]))   # (x, y) the
                                            # dancers' spots: each tile's centre, west to east, south row first
VIP_RESTROOM_DOOR = ((VIP_LEDGE[0] + VIP_BOOTH_X[0]) / 2 - (SPEAK_DOOR[1] - SPEAK_DOOR[0]) / 2,
                     (VIP_LEDGE[0] + VIP_BOOTH_X[0]) / 2 + (SPEAK_DOOR[1] - SPEAK_DOOR[0]) / 2)   # (x range) decor
                                            # door in the partition west of the booths, as wide as the club's other
                                            # single door
VIP_CHAMPAGNE_WALL = (VIP_BOOTH_X[0], VIP_BOOTH_X[-1] + BOOTH)   # (x range) lit, on the partition behind and above
                                            # the booths
PHOTO_WALL = (SECURITY_PODIUM[2] + 1, VESTIBULE[2] - VESTIBULE_WALL, FACE_N)   # (x0, x1, face) lit ECLIPSE wordmark
                                            # on the vestibule's south wall, inside face: from a stud past the
                                            # security podium to the east wall
CLUB_RIG_MIN_Z = 2 * AVATAR_H               # nothing in the rig hangs lower than this over a walkable floor
HALO_OUTER = ((DANCE[0] + DANCE[2]) / 2, (DANCE[1] + DANCE[3]) / 2, 15, 30)   # (cx, cy, rx, ry) the halo's outer
                                            # oval over the pit's centre, its long axis along the pit's; it hangs
                                            # inside the pit's edge, so its heads reach the whole pit and the VIP
HALO_INNER = (HALO_OUTER[0], HALO_OUTER[1], 8, 8)   # the inner ring, a circle on the same centre: a moon's halo
# fixtures and cables at parametric angles (degrees, counter-clockwise from plan +x round each ring's oval)
HALO_OUTER_HEADS = (0, 90, 180, 270)        # 4 moving heads at E, N, W and S
HALO_OUTER_STROBES = (45, 135, 225, 315)    # 4 strobes on the diagonals
HALO_INNER_HEADS = (45, 135, 225, 315)      # 4 moving heads on the inner ring's diagonals
HALO_INNER_STROBES = (90, 270)              # 2 strobes at N and S
halo_fix = sorted(HALO_OUTER_HEADS + HALO_OUTER_STROBES)
HALO_OUTER_CABLES = tuple((a + b) / 2 for a, b in zip(halo_fix, halo_fix[1:] + [halo_fix[0] + 360]))   # 8 cables
                                            # midway between the outer fixtures, so the ring's 8 loads and its 8
                                            # cables alternate round it and every clamp carries one of them
HALO_INNER_CABLES = (0, 90, 180, 270)       # 4 cables at E, N, W and S: N and S on the strobes' clamps, E and W
                                            # on their own clamps between the inner heads, so the circle hangs
                                            # level from its four quarters
WASH_PARS = tuple(a for a in HALO_OUTER_CABLES if abs(math.sin(math.radians(a))) > abs(math.cos(math.radians(a))))
                                            # the colour wash's 4 par cans (item 17) on the outer ring: its cable
                                            # points nearest the pit's north and south ends, so each can carries a
                                            # cable and shines down into the pit's long ends
CORONA = ((DANCE[0] + DANCE[2]) / 2, (DANCE[1] + DANCE[3]) / 2, (DANCE[2] - DANCE[0]) / 2,
          (DANCE[3] - DANCE[1]) / 2)        # (cx, cy, rx, ry) the corona: a thin LED oval flush under the ceiling
                                            # round the halo, the dance pit's inscribed oval on the halo's centre
CORONA_LIGHTS = tuple(range(0, 360, 45))    # 8 lights on hidden carriers under the corona, at parametric angles
                                            # (as the halo's) evenly round it, one per octant


def halo_point(o, deg):
    """The plan point of oval o (cx, cy, rx, ry) at parametric angle deg."""
    t = math.radians(deg)
    return (o[0] + o[2] * math.cos(t), o[1] + o[3] * math.sin(t))


club_grid = tuple(float(DANCE[0] + k * CLUB_RIG_GRID) for k in range(1, int((DANCE[2] - DANCE[0]) // CLUB_RIG_GRID)))
                                            # the rig grid's lines inside the pit, from its west edge; the pit's width
                                            # is not a whole number of grids, so the odd part falls at its east end
                                            # (floats, so the export prints the rig's x as the place's Plan has them)
club_tx, club_ty = (club_grid[0], club_grid[-1]), (DANCE[1] + CLUB_RIG_GRID, DANCE[3] - CLUB_RIG_GRID)
CLUB_ARRAYS = ((club_tx[0], club_ty[0]), (club_tx[1], club_ty[0]), (club_tx[0], club_ty[1]),
               (club_tx[1], club_ty[1]))    # flown line arrays, each on its own pair of cables, on the outer rig
                                            # grid lines a grid in from the pit's ends, nearest the sound points at
                                            # DANCE's corners (same order: SW, SE, NW, NE)
CLUB_SPEAKER_PAIR = 3 * CLUB_RIG_GRID       # the VIP's ceiling pair, a cabinet each side of the ledge's centre:
                                            # that centre lies half a grid off the rig grid, so an odd number of
                                            # grids apart puts each cabinet's ceiling plate on a grid line (the west
                                            # one in line with the west arrays)
CLUB_VIP_SPEAKERS = tuple(((VIP_LEDGE[0] + VIP_LEDGE[2]) / 2 + s * CLUB_SPEAKER_PAIR / 2,
                           (VIP_LEDGE[1] + VIP_LEDGE[3]) / 2) for s in (-1, 1))   # (x, y), about its sound point
CLUB_BAR_SPEAKER = (INT_X + INT_WALL, (SERVICE_BAR[1] + SERVICE_BAR[3]) / 2)   # wall speaker over the back-bar, on the
                                            # west wall's face at the service bar's sound point
# ---- 5d: ECLIPSE's south-west corner speaker (the user's dead spot, 2026-10-29; brief 13 round 1 item 3) ----
CLUB_SW_SPEAKER = (INT_X + INT_WALL, (CLUB_HIGHTOPS[0][1] + CLUB_HIGHTOPS[1][1]) / 2)   # wall speaker on the
                                            # west wall's face midway between the two southern high-tops, aimed
                                            # east: the twin of the bar speaker at that wall's other end
CLUB_SW_SOUND = (CLUB_HIGHTOPS[0][0], CLUB_SW_SPEAKER[1])   # its sound point (the 8th club emitter), on the
                                            # high-tops' line between their stools
CLUB_SW_SPEAKER_BAY = 2                     # the break in the west wall's acoustic panels round each SW speaker:
                                            # one panel (Kit.Detail.ACOUSTIC_PANEL) wide, clear of the 1.4-wide
                                            # cabinet (Kit.Detail.SPK_W), which the plan can't read
CLUB_SW_CORNER_SPEAKER = (INT_X + INT_WALL, (PARTITION_Y + PARTITION_T + CLUB_HIGHTOPS[0][1]) / 2)   # a second
                                            # wall speaker for the corner itself (brief 13 item 11): on the west
                                            # wall's face midway between the partition and the southern high-top
CLUB_SW_CORNER_REACH = 4                    # its sound point's distance out from the wall: where the Play test's
                                            # emitter on the corner stood (bugs.md, Play-test 2)
CLUB_SW_CORNER_SOUND = (CLUB_SW_CORNER_SPEAKER[0] + CLUB_SW_CORNER_REACH, CLUB_SW_CORNER_SPEAKER[1])   # the 9th
                                            # club emitter
# ---- end 5d ----
CLUB_LED_WALL_T = 1                         # LED panel wall behind the DJ
CLUB_LED_WALL = (club_e - CLUB_LED_WALL_T, DJ_CLUB[1], club_e, DJ_CLUB[3])   # against the east glass, as long as
                                            # the console
CLUB_LASERS = tuple(((s[0] + s[2]) / 2, (s[1] + s[3]) / 2) for s in DJ_CLUB_SPEAKERS)   # violet laser emitters on
                                            # top of the DJ's speakers
CLUB_HAZE_SET = 1                           # a haze machine's centre back from the DJ platform's front edge (on
                                            # it) or out in front of it (on the club floor)
CLUB_HAZE_FLOOR = ((DJ_CLUB[0] - CLUB_HAZE_SET, (DJ_CLUB_SPEAKERS[0][1] + DJ_CLUB_SPEAKERS[0][3]) / 2),)   # on the
                                            # club floor in front of the south speaker stack, so the gap between
                                            # it and the console is the DJs' way into the booth (brief 18 item 26)
CLUB_HAZE = ((DJ_CLUB[0] + CLUB_HAZE_SET, (DJ_CLUB[3] + DJ_CLUB_SPEAKERS[1][1]) / 2),)   # on the platform, in the
                                            # gap between the console's north end and the north speakers
# ---- brief 51: ECLIPSE's laser rig (items 12, 45, 58, 62, 69, 70). The tuples' layouts are the rig contract's
# (studio/club/client/RigTypes.luau, RigTypes.TUPLE and RigTypes.HALO); yaw is degrees counter-clockwise from plan +x,
# face a FACE_* value. Wall gear and overhead, so nothing here is registered; Kit.ShowVenues.eclipse.Rig holds the sets'
# counts, aims and switches. ----
laser_z = CLUB_RIG_MIN_Z + max(VIP_RISE, DJ_PLINTH)   # every new emitter's lens: the rig's clearance over the
                                            # highest floor in the club (the VIP ledge and the DJ plinth, a riser
                                            # up), so a level beam stays that clearance over every floor
CLUB_LASER_CEILING = laser_z                # the laser ceiling's plane: the lenses' own, so the walls' level sheets
                                            # lie in it
CLUB_LASER_STAGE = ((DJ_CLUB[0] + DJ_CLUB[2]) / 2, (DJ_CLUB[1] + DJ_CLUB[3]) / 2,
                    Z_LOWER + DJ_PLINTH + SPEAKER_H)   # (x, y, z) the star's point: over the console's centre, level
                                            # with the speaker stacks' tops (today's lasers' lenses), over the lens
                                            # plane so the booth's beams rise to it
CLUB_LASER_FLOOR = ((DANCE[0] + DANCE[2]) / 2, (DANCE[1] + DANCE[3]) / 2, Z_LOWER - PIT_DEPTH)   # (x, y, z) the
                                            # dance floor's centre, on the pit's floor
CLUB_LASER_HALO = CORONA + (laser_z,)       # (cx, cy, rx, ry, z) the ring round the floor: the pit's inscribed oval
                                            # (the corona's, outside the halo rig's rings and clear of its cables and
                                            # the line arrays in plan: corona_report) in the lens plane


def laser_bearing(x0, y0, x1, y1):
    """Degrees counter-clockwise from plan +x, from (x0, y0) toward (x1, y1), in (-180, 180]."""
    a = math.degrees(math.atan2(y1 - y0, x1 - x0))
    return 180.0 if a <= -180 else a + 0.0


def laser_face_yaw(face):
    """The yaw (degrees counter-clockwise from plan +x) a wall's inner face looks along: its inward normal."""
    nx, ny = {FACE_N: (0, 1), FACE_S: (0, -1), FACE_E: (1, 0), FACE_W: (-1, 0)}[face]
    return laser_bearing(0, 0, nx, ny)


def laser_mirror(x, y, yaw):
    """(x, y, yaw) reflected across the line through the stage point and the floor's centre (Mirror Across)."""
    (ax, ay), (bx, by) = CLUB_LASER_STAGE[:2], CLUB_LASER_FLOOR[:2]
    ux, uy = (bx - ax) / math.dist((ax, ay), (bx, by)), (by - ay) / math.dist((ax, ay), (bx, by))
    t = (x - ax) * ux + (y - ay) * uy
    rx, ry = 2 * (ax + t * ux) - x, 2 * (ay + t * uy) - y
    axis = math.degrees(math.atan2(uy, ux))
    return rx, ry, laser_bearing(0, 0, math.cos(math.radians(2 * axis - yaw)), math.sin(math.radians(2 * axis - yaw)))


def laser_partners(rows):
    """Each row (x, y, z, yaw, ...) with its mirror partner's 1-based place inserted after the yaw: of the rows whose
    yaw is the row's mirrored yaw, the one nearest its mirrored point. Partners must be mutual."""
    out = []
    for (x, y, z, yaw, *rest) in rows:
        mx, my, myaw = laser_mirror(x, y, yaw)
        same = [k for k, r in enumerate(rows) if abs(math.remainder(r[3] - myaw, 360)) < 1e-6]
        k = min(same, key=lambda j: math.dist((mx, my), rows[j][:2]))
        out.append((x, y, z, yaw, k + 1, *rest))
    assert all(out[r[4] - 1][4] == i + 1 for i, r in enumerate(out)), "render_plan: laser partners aren't mutual"
    return tuple(out)


laser_booth_slots = 4                       # Kit.ShowVenues.eclipse.Rig's Booth Count, which the plan can't read
CLUB_LASERS_BOOTH = laser_partners(tuple(
    ((DJ_CLUB[2] + CLUB_LED_WALL[0]) / 2, DJ_CLUB[1] + (k + 0.5) * (DJ_CLUB[3] - DJ_CLUB[1]) / laser_booth_slots,
     laser_z, laser_bearing(*CLUB_LASER_STAGE[:2], *CLUB_LASER_FLOOR[:2]))
    for k in range(laser_booth_slots)))     # (x, y, z, yaw, partner) behind the DJ booth: midway from the console's
                                            # back to the LED wall's face (on a bar between the speaker stacks' tops),
                                            # evenly along the console's length, facing down the DJ's axis to the
                                            # floor; two pairs mirrored across that axis
laser_west = INT_X + INT_WALL               # the west wall's inner face
laser_west_off = (VESTIBULE[3] + SERVICE_BACK[1]) / 2 - CLUB_AXIS_Y   # the west pair's offset from the axis: the
                                            # middle of the clear gap between the vestibule and the service back-bar;
                                            # both west lenses stand on CLUB_ACOUSTIC_RUNS entries (y 100-156 and
                                            # 184-192) on stand-off brackets
laser_south = PARTITION_Y + PARTITION_T     # the south partition's ECLIPSE face
laser_ns_x = ((SPEAK_DOOR[0] + SPEAK_DOOR[1]) / 2, (VIP_RESTROOM_DOOR[0] + VIP_RESTROOM_DOOR[1]) / 2)   # the north
                                            # and south pairs' x: over the partition's two doors west of the VIP,
                                            # the partition's only stretches clear of the acoustic runs and the
                                            # champagne wall at the lens height; the north glass straight across
CLUB_LASER_STANDOFF = 2                     # a wall laser's lens centre off its wall's face line, along the inward
                                            # normal: the bar unit's depth behind its lens and a gap clear of the deeper
                                            # acoustic panels (Kit.Detail's LASER_UNIT_D, CLUB_LINE and ACOUSTIC_D, which
                                            # the plan can't read; Kit asserts the gap), so the plan's lens is the built
                                            # one


def laser_off_face(x, y, face):
    """(x, y) on a wall's face line moved CLUB_LASER_STANDOFF in along the face's inward normal."""
    t = math.radians(laser_face_yaw(face))
    return x + CLUB_LASER_STANDOFF * round(math.cos(t)), y + CLUB_LASER_STANDOFF * round(math.sin(t))


CLUB_LASERS_WALL = laser_partners(
    tuple((*laser_off_face(laser_west, CLUB_AXIS_Y + s * laser_west_off, FACE_E), laser_z, laser_face_yaw(FACE_E),
           FACE_E) for s in (-1, 1))
    + tuple((*laser_off_face(x, club_e, FACE_S), laser_z, laser_face_yaw(FACE_S), FACE_S) for x in laser_ns_x)
    + tuple((*laser_off_face(x, laser_south, FACE_N), laser_z, laser_face_yaw(FACE_N), FACE_N) for x in laser_ns_x)
)                                           # (x, y, z, yaw, partner, face) a pair on each of the west wall, the north
                                            # glass and the south partition, each lens CLUB_LASER_STANDOFF off the
                                            # wall's face line (Build holds the west and south units on stand-off
                                            # brackets and hangs the north glass's from the ceiling), each facing in
                                            # along the wall's inward normal; the west pair mirror each other, the north
                                            # pair the south pair
# ---- end brief 51 ----
CLUB_ACOUSTIC_RUNS = (                      # (x0, y0, x1, y1, face): black fabric panels on the wall faces, skipping
                                            # the vestibule, the back-bar, the doors, the champagne wall and the
                                            # SW speakers
    (INT_X + INT_WALL, PARTITION_Y + PARTITION_T, INT_X + INT_WALL,
     CLUB_SW_CORNER_SPEAKER[1] - CLUB_SW_SPEAKER_BAY / 2, FACE_E),   # 5d: the west wall's south runs, broken for
    (INT_X + INT_WALL, CLUB_SW_CORNER_SPEAKER[1] + CLUB_SW_SPEAKER_BAY / 2, INT_X + INT_WALL,   # the two SW speakers
     CLUB_SW_SPEAKER[1] - CLUB_SW_SPEAKER_BAY / 2, FACE_E),
    (INT_X + INT_WALL, CLUB_SW_SPEAKER[1] + CLUB_SW_SPEAKER_BAY / 2, INT_X + INT_WALL, VESTIBULE[1], FACE_E),
    (INT_X + INT_WALL, VESTIBULE[3], INT_X + INT_WALL, SERVICE_BACK[1], FACE_E),
    (INT_X + INT_WALL, SERVICE_BACK[3], INT_X + INT_WALL, club_e, FACE_E),
    (INT_X + INT_WALL, PARTITION_Y + PARTITION_T, SPEAK_DOOR[0], PARTITION_Y + PARTITION_T, FACE_N),
    (SPEAK_DOOR[1], PARTITION_Y + PARTITION_T, VIP_RESTROOM_DOOR[0], PARTITION_Y + PARTITION_T, FACE_N),
    (VIP_CHAMPAGNE_WALL[1], PARTITION_Y + PARTITION_T, club_e, PARTITION_Y + PARTITION_T, FACE_N),
)


def core(v, spawn=True, svc_door="west"):
    x0, y0, x1, y1 = CORE
    cx = (x0 + x1) / 2
    t = CORE_WALL
    out = [v.rect(x0, y0, x1, y1, fill=POCHE)]
    out.append(v.rect(*LOBBY, fill=DARK_STONE if spawn else STONE_LO))
    lifts_w, lifts_e = lift_shafts()
    lw = max(0.5, v.sc * 0.14)
    for (a, b, c, d) in lifts_w + lifts_e:
        out.append(v.rect(a, b, c, d, fill="#cfc8bc"))
        out.append(v.line(a, b, c, d, stroke=FAINT, stroke_width=lw))
        out.append(v.line(a, d, c, b, stroke=FAINT, stroke_width=lw))
    jamb = (LIFT_SIZE - LIFT_DOOR) / 2
    for (a, b, c, d) in lifts_w:
        out.append(v.line(c, b + jamb, c, d - jamb, stroke=BRASS, stroke_width=lw * 3))
    for (a, b, c, d) in lifts_e:
        out.append(v.line(a, b + jamb, a, d - jamb, stroke=BRASS, stroke_width=lw * 3))
    # service lift (west, opens to the kitchen) and fire stair (east)
    svc = SVC_LIFT
    out.append(v.rect(*svc, fill="#cfc8bc"))
    out.append(v.line(svc[0], svc[1], svc[2], svc[3], stroke=FAINT, stroke_width=lw))
    out.append(v.line(svc[0], svc[3], svc[2], svc[1], stroke=FAINT, stroke_width=lw))
    if svc_door == "west":
        out.append(v.rect(x0 - 0.2, SVC_DOOR_MAIN[0], x0 + t + 0.2, SVC_DOOR_MAIN[1], fill=STONE))
    else:
        out.append(v.rect(SVC_DOOR_LOWER[0], y1 - t - 0.2, SVC_DOOR_LOWER[1], y1 + 0.2, fill=STONE_LO))
    fs = FIRE_STAIR
    if svc_door == "west":
        out.append(v.rect(FIRE_DOOR_MAIN[0], LOBBY[3] - 0.2, FIRE_DOOR_MAIN[1], LOBBY[3] + LOBBY_WALL + 0.2,
                          fill=DARK_STONE))
    else:
        out.append(v.rect(FIRE_DOOR_LOWER[0], y1 - t - 0.2, FIRE_DOOR_LOWER[1], y1 + 0.2, fill=STONE_LO))
    out.append(v.rect(*fs, fill="#d9d2c6"))
    for xx in range(int(cx - 2), int(x1 - t), 2):
        out.append(v.line(xx, fs[1], xx, fs[3], stroke=FAINT, stroke_width=lw))
    # door to the hall, with the brass wordmark west of it (the host desk is east)
    out.append(v.rect(CORE_DOOR[0], y0 - 0.2, CORE_DOOR[1], y0 + t + 0.2, fill=DARK_STONE if spawn else STONE_LO))
    out.append(v.line(*WORDMARK, stroke=BRASS, stroke_width=max(1.2, v.sc * 0.4)))
    fs_txt = max(7, v.sc * 1.9)
    if spawn:
        out.append(v.text(cx, 138, "SPAWN", size=fs_txt * 1.15, fill="#efe6d4", weight=700, halo=False))
        out.append(v.text(cx, 133, "LIFT LOBBY", size=fs_txt * 0.9, fill="#d7cbb3", halo=False))
        out.append(v.text(cx, 128.5, "dark stone + brass", size=fs_txt * 0.8, fill="#b9ad97", halo=False))
    else:
        out.append(v.text(cx, 135, "CORE", size=fs_txt, fill=INK, weight=700, halo=False))
    out.append(v.text((svc[0] + svc[2]) / 2, 156.5, "SVC", size=fs_txt * 0.8, fill=INK, weight=700, halo=False))
    out.append(v.text((fs[0] + fs[2]) / 2, 156.5, "FIRE STAIR", size=fs_txt * 0.75, fill=INK, weight=600,
                      halo=False))
    return out


def facade_fins(v, x0, y0, x1, y1, normal, step=FIN_STEP):
    """Glass line from (x0,y0) to (x1,y1) with kinetic fins on the outward side."""
    lw = max(0.6, v.sc * 0.22)
    out = [v.line(x0, y0, x1, y1, stroke=GLASS, stroke_width=lw * 1.6)]
    length = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / length, (y1 - y0) / length
    nx, ny = normal
    n = int(length // step)
    ang = math.radians(FIN_ANGLE)
    fx = nx * math.cos(ang) - ny * math.sin(ang)
    fy = nx * math.sin(ang) + ny * math.cos(ang)
    for i in range(n + 1):
        px, py = x0 + ux * i * step, y0 + uy * i * step
        out.append(v.line(px, py, px + fx * FIN_DEPTH, py + fy * FIN_DEPTH, stroke="#7d756b", stroke_width=lw * 1.3))
    return out


def stair_plan(v, level):
    """Monolithic U-stair around the light shaft. level: 'main' or 'lower'."""
    vx0, vy0, vx1, vy1 = VOID
    (w0, w1), (e0, e1) = FLIGHT_W
    lw = max(0.6, v.sc * 0.16)
    out = []
    lower = level == "lower"
    if not lower:
        out.append(v.rect(vx0, vy0, vx1, vy1, fill="#3a3632"))          # looking down into the void
    out.append(v.rect(*SHAFT, fill=LIGHT, filter="url(#glow)", opacity="0.9"))
    out.append(v.rect(*SHAFT, fill="url(#shaft_v)", stroke="#e0a948", stroke_width=lw))
    # landing at +10: overhead on the lower floor, walkable underneath
    if lower:
        for r in ((vx0, vy0, vx1, LANDING_Y), (w1, LANDING_Y, e0, LANDING_N)):
            out.append(v.rect(*r, fill="none", stroke=POCHE, stroke_width=lw,
                              stroke_dasharray=f"{v.sc * 1.5:.1f} {v.sc:.1f}"))
    else:
        for r in ((vx0, vy0, vx1, LANDING_Y), (w1, LANDING_Y, e0, LANDING_N)):
            out.append(v.rect(*r, fill="url(#conc_lt)", stroke=POCHE, stroke_width=lw))
    # west flight (main -> landing), east flight (landing -> lower)
    for (a, b), upper in (((w0, w1), True), ((e0, e1), False)):
        solid = (level == "main" and upper) or (lower and not upper)
        fill = "url(#conc_lt)" if solid else ("none" if lower else "#8b847a")
        out.append(v.rect(a, LANDING_Y, b, vy1, fill=fill, stroke=POCHE, stroke_width=lw * 1.5,
                          stroke_dasharray="" if solid else f"{v.sc * 1.5:.1f} {v.sc:.1f}"))
        for yy in range(LANDING_Y + STAIR_TREAD, vy1, STAIR_TREAD):
            out.append(v.line(a, yy, b, yy, stroke=POCHE if solid else "#5e5850", stroke_width=lw,
                              stroke_dasharray="" if solid else f"{v.sc:.1f} {v.sc * 0.6:.1f}"))
    if level == "main":
        out.append(f'<path d="M{v.X((w0 + w1) / 2):.1f},{v.Y(vy1 - 2):.1f} L{v.X((w0 + w1) / 2):.1f},{v.Y(LANDING_Y + 2):.1f}" '
                   f'stroke="{INK}" stroke-width="{lw * 1.6:.2f}" marker-end="url(#arr)"/>')
        out.append(v.text((w0 + w1) / 2, vy1 + 2.6, "DN", size=max(7, v.sc * 2), weight=700))
        # glass balustrade around the void except the top of the west flight
        for seg in ((w1, vy1, vx1, vy1), (vx1, vy1, vx1, vy0), (vx1, vy0, vx0, vy0), (vx0, vy0, vx0, vy1)):
            out.append(v.line(*seg, stroke=GLASS, stroke_width=lw * 2.2))
    else:
        out.append(f'<path d="M{v.X((e0 + e1) / 2):.1f},{v.Y(vy1 - 2):.1f} L{v.X((e0 + e1) / 2):.1f},{v.Y(LANDING_Y + 2):.1f}" '
                   f'stroke="{INK}" stroke-width="{lw * 1.6:.2f}" marker-end="url(#arr)"/>')
        out.append(v.text((e0 + e1) / 2, vy1 + 2.6, "UP", size=max(7, v.sc * 2), weight=700))
        out.append(v.text((vx0 + vx1) / 2, vy0 - CLEAR_AISLE / 2,   # in the walkway south of the landing: the
                                            # tea alcove fills the floor under it east of the walk-under lane
                          f"walk under · headroom {Z_LANDING - Z_LOWER - LANDING_SLAB}+",
                          size=max(6, v.sc * 1.6), weight=700, fill=FAINT, spacing=0.3))
    if not lower:
        out.append(v.rect(vx0, vy0, vx1, vy1, fill="none", stroke=POCHE, stroke_width=lw * 3))
    return out


# --- 5c3: dining ---
# The main floor's dining as data (brief 08 section 2 items 7 to 9; G4): grill tables, booths, benches, window
# ledges, the floor-seating platform and the service stations, one group of constants per zone. main_plan draws
# and registers them through dining_plan(); the build reads the same tuples.
SIDES_BOTH, SIDES_HIGH, SIDES_LOW = 3, 2, 1  # a table's chaired long sides: both; the +y side only (+x when turned);
                                            # the -y side only (-x): a bench seats the other side
STATION_D = ROOM_SIDEBOARD_D                # walnut service station off its wall or glass: as deep as a sideboard
STATION_L = 2 * SEAT_PITCH                  # its length: two place settings of drawers, plates and pitchers
WINDOW_LEDGE_D = LEDGE_D                    # window bar ledge on the glass: a drink and a forearm deep, as the
                                            # leaning ledges; its stools sit COMMUNAL_STOOL_SET off its front
WINDOW_LEDGE_REACH = WINDOW_LEDGE_D + COMMUNAL_STOOL_SET + STOOL_HALF   # glass line to the stools' backs
WINDOW_LEDGE_MIN = 3                        # stools on the shortest ledge run kept: a shorter piece between columns
                                            # reads as leftover, not a counter


def booth_bbox(cx, cy, seats, rot):
    """A grill booth's footprint: the table's top along its axis, a built-in bench BANQUETTE_GAP off each long
    side, BANQUETTE_DEPTH deep (the north banquette's bench)."""
    length, depth = SEAT_PITCH * (seats // 2), (TABLE_DEPTH if seats == 6 else TABLE_DEPTH_SMALL)
    half = depth / 2 + BANQUETTE_GAP + BANQUETTE_DEPTH
    return ((cx - half, cy - length / 2, cx + half, cy + length / 2) if rot else
            (cx - length / 2, cy - half, cx + length / 2, cy + half))


booth_across = {s: 2 * booth_bbox(0, 0, s, False)[3] for s in (4, 6)}   # a booth's width across its benches, by
                                            # seats (not exported)


def ledge_runs(line, a0, a1, face, horizontal, keep=()):
    """Window-ledge rects (x0, y0, x1, y1, face) on the glass line `line` from a0 to a1, broken where the ledge
    and its stools would come within CLEAR_COLUMN of a ring column, and around the (b0, b1) spans in keep;
    each run's ends on whole studs."""
    d = WINDOW_LEDGE_REACH
    c0, c1 = (line, line + d) if face in (FACE_N, FACE_E) else (line - d, line)
    cuts = list(keep)
    for (px, py) in COLS:
        p, q = (px, py) if horizontal else (py, px)
        off = max(0, c0 - q, q - c1)
        r = COL_R + CLEAR_COLUMN
        if off < r:
            hw = math.sqrt(r * r - off * off)
            cuts.append((p - hw, p + hw))
    runs, pos = [], a0
    for (b0, b1) in sorted(cuts) + [(a1, a1)]:
        lo, hi = math.ceil(pos), math.floor(min(b0, a1))
        if hi - lo >= WINDOW_LEDGE_MIN * STOOL_PITCH:
            runs.append((lo, hi))
        pos = max(pos, b1)
    w0, w1 = (line, line + WINDOW_LEDGE_D) if face in (FACE_N, FACE_E) else (line - WINDOW_LEDGE_D, line)
    return tuple(((lo, w0, hi, w1) if horizontal else (w0, lo, w1, hi)) + (face,) for (lo, hi) in runs)


# south dining (hall, east of the water), under SOUTH_RAFT
DINING_SOUTH = tuple((SOUTH_TABLE_X[0], y, 6, 0, SIDES_BOTH) for y in SOUTH_TABLE_Y)   # (5c3 south b)
GLASS_FURNITURE_SET = 0.5                   # built-in seating and stations stand this far off a glass line: clear of
                                            # the mullions' inner half (the build's MULLION_D / 2) with a little to spare
BOOTHS_SOUTH = tuple((INT_X - GLASS_FURNITURE_SET - 3 * SEAT_PITCH / 2, y, 6, 0, FACE_W) for y in (42, 58, 74))   # 6-seat
                                            # booths on the portal glass, back to back, mouths west
BENCHES_SOUTH = ()                          # built-in oak benches (x0, y0, x1, y1) seating tables' bench sides


# core-side dining, under CORE_RAFT
DINING_CORE = ()                            # (5c3 platform core) the platform takes the zone
BOOTHS_CORE = ()
BENCHES_CORE = ()


# north dining, under NORTH_RAFTS
DINING_NORTH = ((23.5, 182, 2, 0, SIDES_BOTH),) + \
    tuple((x, 182, 6, 0, SIDES_BOTH) for x in (37.5, 57.5, 77.5, 97.5, 117.5)) + \
    tuple((x, 200, s, 0, SIDES_BOTH) for (x, s) in ((27.5, 6), (47.5, 6), (67.5, 6), (81.5, 2), (91.5, 2),
                                                    (107.5, 6), (121.5, 2)))   # (5c3 north c) row 1: a 2-top
                                            # and five 6-tops; row 2 staggered half a pitch, 2-tops either side
                                            # of the raft joint and at its east end
BOOTHS_NORTH = tuple((GLASS_IN + GLASS_FURNITURE_SET + 3 * SEAT_PITCH / 2, KITCHEN[3] + (2 * k + 1) * booth_across[6] / 2, 6, 0,
                      FACE_E) for k in (0, 1)) + \
    tuple((INT_X - GLASS_FURNITURE_SET - 3 * SEAT_PITCH / 2, 172 + (2 * k + 1) * booth_across[6] / 2, 6, 0, FACE_W) for k in (0, 1))
                                            # 6-seat booths, back to back, two on the west glass (the first flush
                                            # with the kitchen pass's north face) and two on the portal glass (from
                                            # y 172: an aisle off the core-side zone)


# north dining's banquette on the north glass
DINING_NORTH_BANQUETTE = tuple((x, BANQUETTE_TABLE_Y, 6, 0, SIDES_LOW) for x in BANQUETTE_TABLE_X)   # tables
                                            # seated by a bench on one side
BENCHES_NORTH = (BANQUETTE,)


# east wing, under WING_RAFT
WING_BANQUETTE_X = PORTAL_X1 + 0.5 + BANQUETTE_DEPTH + BANQUETTE_GAP + TABLE_DEPTH / 2   # the bench on the
                                            # portal glass (its line PORTAL_X1, half a stud thick), its tables
                                            # BANQUETTE_GAP off it
WING_BANQUETTE_Y = (39, 59, 79, 99, 140, 160, 180, 200)   # two runs of four at the north banquette's pitch (20),
                                            # broken on the sliding opening and around C2
WING_TWO_Y = (40, 57, 74, 91, 140, 157, 174, 191)   # 2-tops down the column line, an aisle apart
DINING_WING = tuple((WING_BANQUETTE_X, y, 6, 1, SIDES_HIGH) for y in WING_BANQUETTE_Y) + \
    tuple((223.5, y, 2, 0, SIDES_BOTH) for y in WING_TWO_Y)   # (5c3 wing c) the west glass banquette's tables
                                            # (long axis y, chairs on the room side) and the 2-tops between their
                                            # chairs and the east glass's window ledge
BOOTHS_WING = ()
BENCHES_WING = ((PORTAL_X1 + 0.5, WING_BANQUETTE_Y[0] - TABLE_DEPTH, PORTAL_X1 + 0.5 + BANQUETTE_DEPTH,
                  WING_BANQUETTE_Y[3] + TABLE_DEPTH),
                (PORTAL_X1 + 0.5, WING_BANQUETTE_Y[4] - TABLE_DEPTH, PORTAL_X1 + 0.5 + BANQUETTE_DEPTH,
                 WING_BANQUETTE_Y[7] + TABLE_DEPTH))   # the portal glass banquette, two runs


# window bar ledges (item 9): counters on the glass with bar stools facing the view, no grill; the east wing's
LEDGES_WING = ledge_runs(PLATE - GLASS_IN, GLASS_IN, PLATE - GLASS_IN, FACE_W, False)   # the east
                                            # glass, broken round C1-C3


# the hall's south glass, beside the DJ
LEDGES_HALL = ledge_runs(GLASS_IN, CHANNELS[0][2], DJ_SPEAKERS[0][0] - HWA_PIECE_GAP, FACE_N, True) + \
    ledge_runs(GLASS_IN, DJ_SPEAKERS[1][2] + HWA_PIECE_GAP, CHANNELS[1][0], FACE_N, True)   # the hall's south glass either side
                                            # of the DJ, between the water channels and the speaker slabs


# south dining's south glass
LEDGES_SOUTH = ()


# the lounge's west glass
LEDGES_LOUNGE = ()


# the floor-seating platform (G4, A16): one riser high, low sobans with a grill each, floor cushions
DINING_PLATFORM = (106, 146, INT_X - GLASS_FURNITURE_SET, 166)   # (x0, y0, x1, y1) one riser high: x 106, the core route's
                                            # 12 off extras' wine wall (x 92-94) west of it; south of it the
                                            # core-side service station; north of it an aisle to north dining's
                                            # portal-glass booths; its sobans' targets 3 off their cushions inside it
DINING_SOBANS = tuple((x, 156, 6, 0) for x in CORE_SIDE_TABLE_X)   # (cx, cy, seats, rot): two 6-seat
                                            # sobans where the tables stood


# walnut service stations (item 8), one per dining area
STATIONS = ((60, CORE[3], 60 + STATION_L, CORE[3] + STATION_D, FACE_N),   # north: the core's blank north face
            (INT_X - GLASS_FURNITURE_SET - STATION_D, 18, INT_X - GLASS_FURNITURE_SET, 18 + STATION_L, FACE_W),   # south: the portal glass,
                                            # south of the tables, east of B1
            (INT_X - GLASS_FURNITURE_SET - STATION_D, 132, INT_X - GLASS_FURNITURE_SET, 132 + STATION_L, FACE_W),   # core-side: the portal
                                            # glass, between the centre column and the tables
            (PORTAL_X1 + 0.5, 213, PORTAL_X1 + 0.5 + STATION_D, 213 + STATION_L, FACE_E))   # east wing: the
                                            # portal glass at its north end, west of C3 (by the sliding opening it
                                            # would close the only way north past C2 once the window ledge is in)


DINING_BOOTHS = BOOTHS_SOUTH + BOOTHS_CORE + BOOTHS_NORTH + BOOTHS_WING
DINING_BENCHES = BENCHES_SOUTH + BENCHES_CORE + BENCHES_NORTH + BENCHES_WING
DINING_LEDGES = LEDGES_WING + LEDGES_HALL + LEDGES_SOUTH + LEDGES_LOUNGE
DINING_LEDGE_STOOLS = tuple(tuple(pitch_row(r[0], r[2], STOOL_PITCH) if r[4] in (FACE_N, FACE_S) else
                                  pitch_row(r[1], r[3], STOOL_PITCH)) for r in DINING_LEDGES)   # per ledge, in
                                            # order: its stools' centres along it (x on a north or south ledge)


def window_ledge_box(r):
    """A window ledge with its stools, as one registered footprint, and the stools' centre line."""
    x0, y0, x1, y1, face = r
    s = WINDOW_LEDGE_REACH - WINDOW_LEDGE_D
    return {FACE_N: ((x0, y0, x1, y1 + s), y1 + COMMUNAL_STOOL_SET), FACE_S: ((x0, y0 - s, x1, y1), y0 - COMMUNAL_STOOL_SET),
            FACE_E: ((x0, y0, x1 + s, y1), x1 + COMMUNAL_STOOL_SET), FACE_W: ((x0 - s, y0, x1, y1), x0 - COMMUNAL_STOOL_SET)}[face]


def soban_seats(cx, cy, seats, rot):
    """Floor-cushion centres (x, y) on both long sides of a soban, CHAIR_GAP off it, SEAT_PITCH apart."""
    per = seats // 2
    off = (TABLE_DEPTH if per == 3 else TABLE_DEPTH_SMALL) / 2 + CHAIR_GAP + FLOOR_CUSHION / 2
    out = []
    for s in (1, -1):
        for i in range(per):
            a = (i - (per - 1) / 2) * SEAT_PITCH
            out.append((cx + s * off, cy + a) if rot else (cx + a, cy + s * off))
    return out


def dining_plan(v, zones, fittings=True):
    """Draw and register the given zones' grill tables ((target name, rows) pairs), and, with the interior's,
    with fittings, the booths, benches, window ledges, platform and service stations."""
    out = []
    for name, rows in zones:
        for (cx, cy, seats, rot, sides) in rows:
            out += table(v, "main", name, cx, cy, rot=bool(rot), sides=(bool(sides & SIDES_HIGH), bool(sides & SIDES_LOW)),
                         seats=seats)
    if not fittings:
        return out
    for r in DINING_BENCHES:
        out.append(v.rect(*r, fill=OAK, stroke=INK, stroke_width=1))
        reg("main", "dining bench", *r)
    for (cx, cy, seats, rot, mouth) in DINING_BOOTHS:
        b = booth_bbox(cx, cy, seats, rot)
        out += grill_table(v, cx, cy, rot=bool(rot), sides=(False, False), seats=seats)
        d = BANQUETTE_DEPTH
        benches = ((b[0], b[1], b[0] + d, b[3]), (b[2] - d, b[1], b[2], b[3])) if rot else \
            ((b[0], b[1], b[2], b[1] + d), (b[0], b[3] - d, b[2], b[3]))
        for r in benches:
            out.append(v.rect(*r, fill=OAK, stroke=INK, stroke_width=1))
        reg("main", "dining booth", *b)
        face = {FACE_N: "N", FACE_S: "S", FACE_E: "E", FACE_W: "W"}[mouth]
        for _ in benches:                   # both benches are reached through the booth's open end
            target("main", "dining booth", [front_point(b, face)])
    for r, stools in zip(DINING_LEDGES, DINING_LEDGE_STOOLS):
        box, line = window_ledge_box(r)
        out.append(v.rect(*r[:4], fill=WALNUT, stroke=INK, stroke_width=0.8))
        for a in stools:
            x, y = (a, line) if r[4] in (FACE_N, FACE_S) else (line, a)
            out.append(v.circle(x, y, STOOL_HALF, fill=OAK_LT, stroke=INK, stroke_width=0.6))
        reg("main", "window ledge", *box)
        face = {FACE_N: "N", FACE_S: "S", FACE_E: "E", FACE_W: "W"}[r[4]]
        target("main", "window ledge", [front_point(box, face)])
    if DINING_PLATFORM:
        out.append(v.rect(*DINING_PLATFORM, fill=OAK, fill_opacity="0.55", stroke=WALNUT, stroke_width=1.2))
        reg("main", "floor-seating platform", *DINING_PLATFORM, kind="raised")
        fh = FLOOR_CUSHION / 2
        for (cx, cy, seats, rot) in DINING_SOBANS:
            per = seats // 2
            length, depth = SEAT_PITCH * per, (TABLE_DEPTH if per == 3 else TABLE_DEPTH_SMALL)
            w, h = (depth, length) if rot else (length, depth)
            for (x, y) in soban_seats(cx, cy, seats, rot):
                out.append(v.rect(x - fh, y - fh, x + fh, y + fh, fill="#efe7d8", stroke=INK, stroke_width=0.6))
            out.append(v.rect(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2, fill=WALNUT, stroke=INK, stroke_width=0.8))
            hood_r = HOOD_R if per == 3 else HOOD_R_SMALL
            out.append(v.circle(cx, cy, hood_r * GRILL_R, fill=EMBER))
            out.append(v.circle(cx, cy, hood_r, fill="none", stroke=BLACK, stroke_width=1.2))
            reach = depth / 2 + CHAIR_GAP + FLOOR_CUSHION
            box = (cx - reach, cy - length / 2, cx + reach, cy + length / 2) if rot else \
                (cx - length / 2, cy - reach, cx + length / 2, cy + reach)
            reg("main", "soban + floor cushions", *box)
            for face in (("E", "W") if rot else ("N", "S")):
                target("main", "floor cushions", [front_point(box, face)])
    for r in STATIONS:
        out.append(v.rect(*r[:4], fill=WALNUT, stroke=INK, stroke_width=1))
        reg("main", "service station", *r[:4])
        face = {FACE_N: "N", FACE_S: "S", FACE_E: "E", FACE_W: "W"}[r[4]]
        target("main", "service station", [front_point(r[:4], face)])
    return out
# --- end 5c3 ---


# ---------------------------------------------------------------- 01 main floor
def main_plan(v):
    out = []
    # slab + floors
    out.append(v.rect(0, 0, PLATE, PLATE, fill="#d9d1c4", stroke=POCHE, stroke_width=2.5))
    out.append(v.rect(GLASS_IN, GLASS_IN, INT_X, PLATE - GLASS_IN, fill=STONE))
    out.append(v.rect(PORTAL_X1, GLASS_IN, PLATE - GLASS_IN, PLATE - GLASS_IN, fill=STONE))
    # portal paving
    out.append(v.rect(INT_X, 0, PORTAL_X1, PLATE, fill="#e0d8ca"))
    for xx in range(INT_X + PAVING, PORTAL_X1, PAVING):
        out.append(v.line(xx, 0, xx, PLATE, stroke="#cbc2b3", stroke_width=0.7))
    for yy in range(PAVING, PLATE, PAVING):
        out.append(v.line(INT_X, yy, PORTAL_X1, yy, stroke="#cbc2b3", stroke_width=0.7))

    # rafts (drawn early so furniture sits on top; the kitchen's after the kitchen floor, which would hide it)
    for r in RAFTS:
        if r != KITCHEN_RAFT:
            out += raft(v, *r)

    # water channels with stone cubes
    for ch in CHANNELS:
        out.append(v.rect(*ch, fill=WATER, stroke=WATER_EDGE, stroke_width=1))
        for cube in channel_cubes(ch):
            out.append(v.rect(*cube, fill=BLACK))

    out += stair_plan(v, "main")
    out += core(v, spawn=True)

    reg_core("main")
    reg("main", "stair void", *VOID, kind="solid")
    for ch in CHANNELS:                   # the water is walkable; only the stone cubes block
        for cube in channel_cubes(ch):
            reg("main", "channel cube", *cube, kind="solid")
    target("main", "stair top", [((FLIGHT_W[0][0] + FLIGHT_W[0][1]) / 2, VOID[3] + CLEAR_PRIMARY / 2 + 2)], CLEAR_PRIMARY)

    # host desk against the core, east of the lift-lobby door
    hx0, hy0, hx1, hy1 = HOST_DESK
    out.append(v.rect(hx0, hy0, hx1, hy1, fill=DARK_STONE, stroke=INK, stroke_width=1))
    out.append(v.line(hx0, hy0, hx1, hy0, stroke=BRASS, stroke_width=1.6))          # brass front edge
    reg("main", "host desk", *HOST_DESK)
    target("main", "host desk", [((hx0 + hx1) / 2, hy0 - CLEAR_PRIMARY / 2)], CLEAR_PRIMARY)

    # DJ booth on the axis, back against the south façade, facing the hall
    out.append(v.rect(*DJ_CONSOLE, fill=POCHE, stroke=INK, stroke_width=1))
    out.append(v.line(DJ_CONSOLE[0], DJ_BRASS_Y, DJ_CONSOLE[2], DJ_BRASS_Y, stroke=BRASS, stroke_width=1.6))
    out.append(v.circle(*DJ_SPOT, 1.3, fill=INK))
    for r in DJ_SPEAKERS:
        out.append(v.rect(*r, fill=BLACK))
    reg("main", "DJ booth", DJ_SPEAKERS[0][0], DJ_SPEAKERS[0][1], DJ_SPEAKERS[1][2], DJ_BRASS_Y)
    target("main", "DJ (front)", [DJ_FRONT], CLEAR_PRIMARY)

    # standing tables between the water channels, 2 x 2 about the axis; 12-wide lanes along both channels
    # and on the axis between the pairs
    top, reach = STAND_TOP / 2, STAND_TOP / 2 + STAND_REACH
    for sx in STAND_X:
        for sy in STAND_Y:
            out.append(v.rect(sx - reach, sy - reach, sx + reach, sy + reach, fill="none", stroke=FAINT,
                              stroke_width=0.8, stroke_dasharray="3 2"))
            out.append(v.rect(sx - top, sy - top, sx + top, sy + top, fill=DARK_STONE, stroke=INK, stroke_width=1))
            reg("main", "standing table", sx - reach, sy - reach, sx + reach, sy + reach)
            face = sx - reach - CLEAR_AISLE / 2 if sx < AXIS_X else sx + reach + CLEAR_AISLE / 2
            target("main", "standing table", [(face, sy)])
    lane_y = (STAND_Y[0] + STAND_Y[1]) / 2
    (w0, e0), r0 = STAND_X, STAND_TOP / 2 + STAND_REACH
    target("main", "standing tables: west lane", [((CHANNELS[0][2] + w0 - r0) / 2, lane_y)], CLEAR_PRIMARY)
    target("main", "standing tables: east lane", [((e0 + r0 + CHANNELS[1][0]) / 2, lane_y)], CLEAR_PRIMARY)
    target("main", "standing tables: axis", [(AXIS_X, lane_y)], CLEAR_PRIMARY)

    # lounge (south-west of hall): sofas face each other across a table, long axis north-south,
    # leaving a 12-wide lane along the water channel
    (sw0, sw1), (se0, se1) = LOUNGE_SOFA_X
    for ty in LOUNGE_Y:
        out.append(v.rect(sw0, ty - LOUNGE_SOFA_HALF, sw1, ty + LOUNGE_SOFA_HALF, fill="#efe7d8", stroke=INK,
                          stroke_width=1))
        out.append(v.rect(se0, ty - LOUNGE_SOFA_HALF, se1, ty + LOUNGE_SOFA_HALF, fill="#efe7d8", stroke=INK,
                          stroke_width=1))
        out.append(v.rect(LOUNGE_TABLE_X[0], ty - LOUNGE_TABLE_HALF, LOUNGE_TABLE_X[1], ty + LOUNGE_TABLE_HALF,
                          fill=OAK, stroke=INK, stroke_width=1))
        reg("main", "lounge group", sw0, ty - LOUNGE_SOFA_HALF, se1, ty + LOUNGE_SOFA_HALF)
        target("main", "lounge group", [(23.5, ty)])
    # raw-stone tree plinth between the two groups
    (tx, ty), h = LOUNGE_TREE, LOUNGE_PLINTH / 2
    out.append(v.rect(tx - h, ty - h, tx + h, ty + h, fill="url(#conc_lt)", stroke=INK, stroke_width=1))
    out.append(v.circle(tx, ty, h * 0.75, fill="#86a465", stroke="#4f6b3b", stroke_width=0.8))
    out.append(v.circle(tx, ty, 0.5, fill="#5a4a3a"))
    reg("main", "lounge tree plinth", tx - h, ty - h, tx + h, ty + h)

    # kitchen (west of core)
    kx0, ky0, kx1, ky1 = KITCHEN
    out.append(v.rect(kx0, ky0, kx1, ky1, fill="#e2e2df", stroke=INK, stroke_width=1.2))
    out.append(v.rect(*KITCHEN_BACK, fill="#9ea2a3", stroke=INK, stroke_width=0.8))
    out.append(v.rect(*KITCHEN_WEST, fill="#b9bcbd", stroke=INK, stroke_width=0.8))
    out.append(v.rect(*KITCHEN_ISLAND, fill="#c9cccd", stroke=INK, stroke_width=1))
    out.append(v.rect(*KITCHEN_PASS, fill="#b9bcbd", stroke=INK, stroke_width=0.8))
    out.append(v.rect(*BUTCHER, fill="#f2d9c4", stroke=EMBER, stroke_width=1))
    for r in KITCHEN_SOUTH:
        out.append(v.rect(*r, fill="#b9bcbd", stroke=INK, stroke_width=0.8))
    out.append(v.rect(kx1 - ROOM_WALL, ky0, kx1, ky1, fill=POCHE))                 # east wall
    out.append(v.rect(kx1 - 0.8, KITCHEN_DOOR[0], kx1 + 0.8, KITCHEN_DOOR[1], fill=STONE))   # door to the service lift
    for name, r in (("kitchen west counter", KITCHEN_WEST), ("kitchen island", KITCHEN_ISLAND),
                    ("kitchen pass", KITCHEN_PASS), ("butcher display", BUTCHER),
                    ("kitchen back upstand", KITCHEN_BACK)) + \
            tuple(("kitchen south counter", r) for r in KITCHEN_SOUTH):
        reg("main", name, *r)
    wall_with_openings("main", kx1 - ROOM_WALL, ky0, kx1, ky1, [KITCHEN_DOOR], horizontal=False)
    out += raft(v, *KITCHEN_RAFT, label=False)
    target("main", "butcher counter", [((kx0 + kx1) / 2, ky0 - 3)])
    target("main", "butcher counter (east end)", [(BUTCHER[2] - CLEAR_AISLE / 2, BUTCHER[1] - CLEAR_AISLE / 2)])
    target("main", "kitchen pass", [((kx0 + kx1) / 2, ky1 + 3)])
    # staff aisles inside the kitchen, reached from the service lift through the kitchen door
    ix0, iy0, ix1, iy1 = KITCHEN_ISLAND
    kmid, imid = (kx0 + kx1) / 2, (iy0 + iy1) / 2
    target("main", "kitchen west aisle", [((KITCHEN_WEST[2] + ix0) / 2, imid)])
    target("main", "kitchen east aisle", [((ix1 + kx1 - ROOM_WALL) / 2, imid)])
    target("main", "kitchen behind the butcher display", [(kmid, (BUTCHER[3] + iy0) / 2)])
    target("main", "kitchen behind the pass", [(kmid, (iy1 + KITCHEN_PASS[1]) / 2)])

    # dining: south (hall), core side, north, banquette row along the north glass
    # --- 5c3: dining ---
    out += dining_plan(v, (("south dining table", DINING_SOUTH), ("core-side table", DINING_CORE),
                           ("north dining table", DINING_NORTH), ("banquette table", DINING_NORTH_BANQUETTE)))
    # --- end 5c3 ---

    # portal: terrace grills (12 off the glass), lawn, cabanas, planters, loungers; the row and the
    # planters break on the line of the two sliding openings
    out.append(v.rect(*LAWN_RECT, fill="url(#lawn)", stroke=PLANT, stroke_width=1))
    ch = CABANA / 2
    for cy in CABANA_Y:
        out.append(v.rect(CABANA_X - ch, cy - ch, CABANA_X + ch, cy + ch, fill="#f6f1e6", fill_opacity="0.75",
                          stroke=OAK, stroke_width=2))
        out.append(v.rect(CABANA_X - 4.8, cy - 4.8, CABANA_X + 4.8, cy + 4.8, fill="none", stroke="#d8cfbf",
                          stroke_width=1, stroke_dasharray="4 3"))
        out.append(v.circle(CABANA_X, cy, 0.9, fill=BRASS))
        reg("main", "cabana", CABANA_X - ch, cy - ch, CABANA_X + ch, cy + ch, kind="solid")
        target("main", "cabana", [(CABANA_X, cy - 9), (CABANA_X, cy + 9)])
    for cy in TERRACE_Y:
        out += table(v, "main", "terrace grill", TERRACE_X, cy, rot=True, hood="vent")
    for (px0, a, px1, b) in PLANTER_BAYS:
        out.append(v.rect(px0, a, px1, b, fill=PLANT, stroke="#4f6b3b", stroke_width=1))
        out.append(v.circle((px0 + px1) / 2, (a + b) / 2, 2.8, fill="#86a465", stroke="#4f6b3b", stroke_width=0.8))
        reg("main", "planter", px0, a, px1, b, kind="solid")
    for cx in LOUNGER_X:
        for (a, b) in LOUNGER_ROWS:
            out.append(v.rect(cx - LOUNGER_HALF, a, cx + LOUNGER_HALF, b, fill=OAK_LT, stroke=INK, stroke_width=0.8))
    for (a, b) in LOUNGER_ROWS:
        reg("main", "loungers", LOUNGER_X[0] - LOUNGER_HALF, a, LOUNGER_X[-1] + LOUNGER_HALF, b)
    th = LOUNGER_TABLE_HALF
    for (a, b) in LOUNGER_ROWS:
        ty = (a + b) / 2
        # approached from the garden side of its row (the row's edge toward the plate's middle)
        edge = b + CLEAR_AISLE / 2 if ty < PLATE / 2 else a - CLEAR_AISLE / 2
        for tx in LOUNGER_TABLE_X:
            out.append(v.rect(tx - th, ty - th, tx + th, ty + th, fill=OAK, stroke=INK, stroke_width=0.8))
            reg("main", "lounger side table", tx - th, ty - th, tx + th, ty + th)
            target("main", "lounger side table", [(tx, edge)])
    for (a, b) in BENCH_ROWS:
        out.append(v.rect(BENCH_X[0], a, BENCH_X[1], b, fill="#cfc6b6", stroke=INK, stroke_width=0.8))
    for (a, b) in BENCH_ROWS:
        reg("main", "bench", BENCH_X[0], a, BENCH_X[1], b)
    target("main", "garden lounge (south)", [(165, 22)])
    target("main", "garden lounge (north)", [(165, 218)])
    target("main", "portal (through the sliding opening)", [(INT_X + 8, sum(PORTAL_DOOR) / 2)], CLEAR_PRIMARY)
    target("main", "east wing (through the sliding opening)", [(PORTAL_X1 + 6, sum(WING_DOOR) / 2)], CLEAR_PRIMARY)
    for x in (160, 172, 184):
        out.append(f'<path d="M{v.X(x):.1f},{v.Y(-6):.1f} L{v.X(x):.1f},{v.Y(5):.1f}" stroke="{GLASS}" '
                   f'stroke-width="1.6" stroke-dasharray="5 4" marker-end="url(#arr_faint)"/>')
        out.append(f'<path d="M{v.X(x):.1f},{v.Y(235):.1f} L{v.X(x):.1f},{v.Y(246):.1f}" stroke="{GLASS}" '
                   f'stroke-width="1.6" stroke-dasharray="5 4" marker-end="url(#arr_faint)"/>')

    # east wing tables
    # --- 5c3: dining ---
    out += dining_plan(v, (("east wing table", DINING_WING),), fittings=False)
    # --- end 5c3 ---

    # façades: glass + kinetic fins on interior and east wing; railings on the portal ends
    g = GLASS_IN
    out += facade_fins(v, g, g, g, PLATE - g, (-1, 0))
    out += facade_fins(v, g, PLATE - g, INT_X, PLATE - g, (0, 1))
    out += facade_fins(v, g, g, INT_X, g, (0, -1))
    out += facade_fins(v, PORTAL_X1, PLATE - g, PLATE - g, PLATE - g, (0, 1))
    out += facade_fins(v, PORTAL_X1, g, PLATE - g, g, (0, -1))
    out += facade_fins(v, PLATE - g, g, PLATE - g, PLATE - g, (1, 0))
    for x, (d0, d1) in ((INT_X, PORTAL_DOOR), (PORTAL_X1, WING_DOOR)):
        for (a, b) in ((g, d0), (d1, PLATE - g)):
            out.append(v.line(x, a, x, b, stroke=GLASS, stroke_width=3))
        for yy in range(int(g) + 8, PLATE - int(g), 8):
            if not d0 <= yy <= d1:
                out.append(v.line(x - 0.8, yy, x + 0.8, yy, stroke=GLASS, stroke_width=1.6))
        # sliding panels parked beside the opening
        out.append(v.line(x - PANEL_OFFSET, d0 - (d1 - d0) / 2, x - PANEL_OFFSET, d0, stroke=GLASS, stroke_width=1.4))
        out.append(v.line(x - PANEL_OFFSET, d1, x - PANEL_OFFSET, d1 + (d1 - d0) / 2, stroke=GLASS, stroke_width=1.4))
        wall_with_openings("main", x - 0.5, g, x + 0.5, PLATE - g, [(d0, d1)], horizontal=False)
    for yy in (BALUSTRADE_INSET, PLATE - BALUSTRADE_INSET):
        out.append(v.line(INT_X, yy, PORTAL_X1, yy, stroke=INK, stroke_width=1.4))
        for xx in range(INT_X, PORTAL_X1 + 1, 4):
            out.append(v.circle(xx, yy, 0.45, fill=INK))

    # --- 5c3: extras ---
    out += extras_main(v)
    # --- end 5c3 ---
    out += columns(v)

    # ---- labels
    L = lambda *a, **k: out.append(v.text(*a, **k))
    L(74, 191, "NORTH DINING", size=14, weight=700, spacing=3)
    L(127, 53, "SOUTH DINING", size=12, weight=700, spacing=2.5)
    L(121, 142.5, "CORE-SIDE DINING", size=10, weight=700, spacing=2)
    L(CROSS[0], CROSS[1], "CENTRE", size=8, weight=700, fill=PAPER, spacing=1, halo=False)
    L(17, 99, "LOUNGE", size=13, weight=700, spacing=3)
    L(17, 95, "waiting · low oak + cream", size=9, fill=FAINT, spacing=0.5)
    L(21, 140.8, "BUTCHER COUNTER", size=8, weight=700, fill="#9a4f25", spacing=1)
    L(22, 152.5, "OPEN", size=11, weight=700, spacing=2.5)
    L(22, 149.5, "KITCHEN", size=11, weight=700, spacing=2.5)
    L(21, 171, "PASS → NORTH DINING", size=8, fill=FAINT, spacing=0.8)
    L(AXIS_X, 104, "ENTRANCE HALL", size=13, weight=700, spacing=3)
    L(AXIS_X, 100, "48 clear to mega-deck soffit", size=9, fill=FAINT, spacing=0.5)
    L((HOST_DESK[0] + HOST_DESK[2]) / 2, HOST_DESK[1] - 2.2, "HOST", size=8, weight=700, spacing=1.5)
    L(AXIS_X - 13, CORE[1] - 3.2, "wordmark", size=7.5, fill=BRASS, spacing=0.5)
    L(AXIS_X, 47.5, "MONOLITHIC STAIR · board-formed", size=9, weight=700, spacing=1)
    L(AXIS_X, 77, "LIGHT SHAFT", size=8.5, weight=700, rotate=-90, halo=False, fill="#7a4e12")
    L(AXIS_X, (DJ_BRASS_Y + min(STAND_Y) - STAND_TOP / 2 - STAND_REACH) / 2, "DJ · back to the façade", size=10,
      weight=700, spacing=1.5)
    L(AXIS_X, (STAND_Y[0] + STAND_Y[1]) / 2, "standing tables", size=8.5, fill=FAINT, spacing=0.4)
    L(175, 218, "WIND PORTAL", size=15, weight=700, spacing=4)
    L(175, 214, f"open air · oak-slat soffit +{Z_SOFFIT}", size=9, fill=FAINT, spacing=0.5)
    L(CABANA_X, 147, "LAWN", size=10, weight=700, fill="#4f6b3b", spacing=3)
    L(CABANA_X, 75, "CABANA", size=7.5, fill=WALNUT, weight=700, spacing=1)
    L(TERRACE_X, 199, "TERRACE GRILLS", size=8, weight=700, spacing=1, rotate=-90)
    L((INT_X + PORTAL_X1) / 2, 97, "← sliding openings →", size=7.5, fill=GLASS, weight=700, spacing=0.5)
    L((INT_X + PORTAL_X1) / 2, 4.6, "glass balustrade + updraft", size=7, fill=GLASS, weight=700,
      spacing=0.3)
    L((INT_X + PORTAL_X1) / 2, PLATE - 4.6, "glass balustrade + updraft", size=7, fill=GLASS,
      weight=700, spacing=0.3)
    L(175, 33, "GARDEN LOUNGE", size=9, weight=700, spacing=2)
    L(233, 120, "EAST WING · GLASS DINING PAVILION", size=11, weight=700, spacing=2.5, rotate=-90)
    L(175, -10, "WIND", size=9, fill=GLASS, weight=700, spacing=2)
    L(175, 250, "WIND", size=9, fill=GLASS, weight=700, spacing=2)

    # ---- grid, dims, section mark
    for i, x in enumerate(RING):
        out.append(v.line(x, -14, x, PLATE + 8, stroke=FAINT, stroke_width=0.8, stroke_dasharray="10 4 2 4"))
        out.append(v.circle(x, PLATE + 12, 4, fill=PAPER, stroke=INK, stroke_width=1.2))
        L(x, PLATE + 12, "ABC"[i], size=13, weight=700, halo=False)
    for i, y in enumerate(RING):
        out.append(v.line(-8, y, PLATE + 6, y, stroke=FAINT, stroke_width=0.8, stroke_dasharray="10 4 2 4"))
        out.append(v.circle(-12, y, 4, fill=PAPER, stroke=INK, stroke_width=1.2))
        L(-12, y, str(i + 1), size=13, weight=700, halo=False)

    def dim(x0, x1, y, label):
        out.append(v.line(x0, y, x1, y, stroke=INK, stroke_width=1))
        for x in (x0, x1):
            out.append(v.line(x, y - 1.6, x, y + 1.6, stroke=INK, stroke_width=1))
            out.append(v.line(x - 1, y - 1, x + 1, y + 1, stroke=INK, stroke_width=1.8))
        L((x0 + x1) / 2, y + 2.6, label, size=11, weight=600, spacing=0.5)

    dim(0, INT_X, PLATE + 21, f"INTERIOR {INT_X}")
    dim(INT_X, PORTAL_X1, PLATE + 21, f"PORTAL {PORTAL_X1 - INT_X}")
    dim(PORTAL_X1, PLATE, PLATE + 21, f"WING {PLATE - PORTAL_X1}")
    dim(0, PLATE, PLATE + 28, f"FLOOR PLATE {PLATE} × {PLATE} studs")

    sec_y = (VOID[1] + VOID[3]) / 2 + 4
    out.append(v.line(-6, sec_y, PLATE + 4, sec_y, stroke=INK, stroke_width=1.6, stroke_dasharray="18 5 3 5"))
    for x in (-6, PLATE + 4):
        out.append(f'<path d="M{v.X(x):.1f},{v.Y(sec_y):.1f} L{v.X(x):.1f},{v.Y(sec_y + 7):.1f}" '
                   f'stroke="{INK}" stroke-width="2" marker-end="url(#arr)"/>')
        L(x, sec_y - 3.5, "A", size=15, weight=800, halo=False)
    return out, sec_y


# ---------------------------------------------------------------- 02 lower floor
def eclipse_fitout(v):
    """ECLIPSE's furniture, dressing and overhead rig: drawn, registered and given walk targets."""
    out = []
    lw = 0.6
    leather, edge, violet = BLACK, "#f4f6f8", "#9b7bd8"   # black leather, white edge light, the violet accent
    ga = CLEAR_AISLE / 2

    # the flush door's leaf parked open on the HWA face, and the backlit plaque south of the door
    out.append(v.rect(*CLUB_DOOR_LEAF, fill="#57504a"))
    reg("lower", "club flush door (parked open)", *CLUB_DOOR_LEAF, kind="solid")
    out.append(v.rect(INT_X - DOOR_LEAF_T, CLUB_DOOR_PLAQUE[0], INT_X, CLUB_DOOR_PLAQUE[1], fill=edge))

    # vestibule: the security podium registered, the lit wordmark photo wall with room to stand before it
    reg("lower", "security podium", *SECURITY_PODIUM)
    pw0, pw1, _ = PHOTO_WALL
    py = VESTIBULE[1] + VESTIBULE_WALL
    out.append(v.rect(pw0, py, pw1, py + 0.5, fill=edge))
    target("lower", "club photo wall", [((pw0 + pw1) / 2, py + ga)])

    # leaning ledges: on the pit's west and north rails and along the walls, a foot rail under each
    for seg, face in [(s, pit_ledge_face(s)) for s in PIT_LEDGES] + [(l[:4], l[4]) for l in CLUB_WALL_LEDGES]:
        b = ledge_box(*seg, face)
        out.append(v.rect(*b, fill="#6b5a48", stroke=INK, stroke_width=lw))
        f = {FACE_E: (1, 0), FACE_W: (-1, 0), FACE_N: (0, 1), FACE_S: (0, -1)}[face]
        x0, y0, x1, y1 = seg
        out.append(v.line(x0 + f[0] * LEDGE_FOOT_SET, y0 + f[1] * LEDGE_FOOT_SET, x1 + f[0] * LEDGE_FOOT_SET,
                          y1 + f[1] * LEDGE_FOOT_SET, stroke=BRASS, stroke_width=0.8))
        reg("lower", "club ledge", *b)
    for (x, y) in CLUB_COL_RINGS:               # drink-ledge rings round C2 and C3
        out.append(v.circle(x, y, CLUB_COL_RING_R - LEDGE_D / 2, fill="none", stroke="#6b5a48",
                            stroke_width=LEDGE_D * v.sc))

    # high-tops: round counter-height tops with a brass footring, stools round them
    for top in CLUB_HIGHTOPS:
        x, y = top[0], top[1]
        for (sx, sy, _) in hightop_stools(top):
            out.append(v.rect(sx - STOOL_HALF, sy - STOOL_HALF, sx + STOOL_HALF, sy + STOOL_HALF, fill="#8a7560",
                              stroke=INK, stroke_width=lw))
            d = math.hypot(sx - x, sy - y)
            r = CLUB_HIGHTOP_REACH + ga         # every stool reachable from its own side
            target("lower", "club high-top stool", [(x + (sx - x) / d * r, y + (sy - y) / d * r)])
        out.append(v.circle(x, y, CLUB_HIGHTOP_R, fill="#2a2624", stroke=BRASS, stroke_width=1))
        reg("lower", "club high-top", *hightop_box(top))
    for (x, y) in CLUB_STANDING_TOPS:           # standing tops: the guests' reach drawn dashed, as the hall's
        out.append(v.circle(x, y, CLUB_HIGHTOP_R + STAND_REACH, fill="none", stroke=FAINT, stroke_width=0.6,
                            stroke_dasharray="3 2"))
        out.append(v.circle(x, y, CLUB_HIGHTOP_R, fill="#2a2624", stroke=BRASS, stroke_width=1))
        reg("lower", "club standing top", *standing_box((x, y)))
        r = CLUB_HIGHTOP_R + ga                 # any side
        target("lower", "club standing top", [(x, y - r), (x, y + r), (x - r, y), (x + r, y)])

    # low black-leather banquettes, edge-lit white, with cocktail tables (the west one is the lounge alcove)
    for run, tables in zip(CLUB_BANQUETTES, CLUB_BANQUETTE_TABLES):
        x0, y0, x1, y1, face = run
        out.append(v.rect(x0, y0, x1, y1, fill=leather, stroke="#6b5a48", stroke_width=lw))
        fx = {FACE_W: (x0, y0, x0, y1), FACE_E: (x1, y0, x1, y1)}[face]   # the lit seat front
        out.append(v.line(*fx, stroke=edge, stroke_width=1))
        reg("lower", "club banquette", x0, y0, x1, y1)
        for (tx, ty) in tables:
            out.append(v.circle(tx, ty, CLUB_COCKTAIL_R, fill="#2a2624", stroke=edge, stroke_width=0.6))
            reg("lower", "club cocktail table", tx - CLUB_COCKTAIL_R, ty - CLUB_COCKTAIL_R, tx + CLUB_COCKTAIL_R,
                ty + CLUB_COCKTAIL_R)
            s = 1 if face == FACE_E else -1     # toward the room
            target("lower", "club banquette", [(tx + s * (CLUB_COCKTAIL_R + ga), ty)])

    # sunken sofa lounge along the north glass, one riser down, open to the city
    out.append(v.rect(*CLUB_LOUNGE, fill="#2f2a27", stroke="#8a7560", stroke_width=1))
    for g in CLUB_SOFA_GROUPS:
        for (x0, y0, x1, y1, face) in sofa_group(g):
            out.append(v.rect(x0, y0, x1, y1, fill=leather, stroke="#6b5a48", stroke_width=lw))
            reg("lower", "club lounge sofa", x0, y0, x1, y1)
        hx, hy = CLUB_COFFEE_HALF
        out.append(v.rect(g[0] - hx, g[1] - hy, g[0] + hx, g[1] + hy, fill=LIGHT, opacity="0.55", stroke=edge,
                          stroke_width=0.6))
        reg("lower", "club lounge coffee table", g[0] - hx, g[1] - hy, g[0] + hx, g[1] + hy)
        target("lower", "club lounge sofa group", [(g[0], g[1] + hy + ga)])   # in through the U's open north side
    gap = (CLUB_SOFA_GROUPS[0][0] + CLUB_SOFA_GROUPS[1][0]) / 2
    target("lower", "club lounge (step opening)", [(gap, CLUB_LOUNGE[1])])

    # VIP: rail tables with stools looking down at the pit, the host stand at the gap, the restroom door and the
    # champagne wall on the partition
    for t, xs in zip(VIP_RAIL_TABLE, VIP_RAIL_STOOLS):
        out.append(v.rect(*t, fill="#2a2624", stroke=BRASS, stroke_width=0.8))
        for x in xs:
            out.append(v.rect(x - STOOL_HALF, VIP_RAIL_STOOL_Y - STOOL_HALF, x + STOOL_HALF,
                              VIP_RAIL_STOOL_Y + STOOL_HALF, fill="#8a7560", stroke=INK, stroke_width=lw))
        reg("lower", "VIP rail table", *t)
        reg("lower", "VIP rail stools", xs[0] - STOOL_HALF, VIP_RAIL_STOOL_Y - STOOL_HALF, xs[-1] + STOOL_HALF,
            VIP_RAIL_STOOL_Y + STOOL_HALF)
        target("lower", "VIP rail stools", [((t[0] + t[2]) / 2, VIP_RAIL_STOOL_Y - STOOL_HALF - ga)])
    # the VIP dance inlay: lit tiles flush in the ledge, a dancer's spot on each; its dancers block the aisles' way,
    # so it registers as an item, reached from the aisle on either long side
    dx0, dy0, dx1, dy1 = CLUB_VIP_DANCE
    out.append(v.rect(*CLUB_VIP_DANCE, fill="#dee4ec", opacity="0.35", stroke=CLUB_INK, stroke_width=0.8))
    for i in range(1, VIP_DANCE_TILES[0]):
        out.append(v.line(dx0 + i * VIP_DANCE_TILE, dy0, dx0 + i * VIP_DANCE_TILE, dy1, stroke=CLUB_INK,
                          stroke_width=0.4))
    for j in range(1, VIP_DANCE_TILES[1]):
        out.append(v.line(dx0, dy0 + j * VIP_DANCE_TILE, dx1, dy0 + j * VIP_DANCE_TILE, stroke=CLUB_INK,
                          stroke_width=0.4))
    reg("lower", "VIP dance inlay", *CLUB_VIP_DANCE)
    target("lower", "VIP dance inlay", [((dx0 + dx1) / 2, dy1 + ga), ((dx0 + dx1) / 2, dy0 - ga)])
    hs = VIP_HOST_STAND
    out.append(v.rect(*hs, fill=BRASS))
    reg("lower", "VIP host stand", *hs)
    target("lower", "VIP host stand (host)", [((hs[0] + hs[2]) / 2, hs[1] - ga)])
    pw = PARTITION_Y + PARTITION_T
    out.append(v.rect(VIP_RESTROOM_DOOR[0], PARTITION_Y, VIP_RESTROOM_DOOR[1], pw, fill="#57504a"))
    target("lower", "VIP restroom door", [(sum(VIP_RESTROOM_DOOR) / 2, pw + ga)])
    out.append(v.line(VIP_CHAMPAGNE_WALL[0], PARTITION_Y + 0.5, VIP_CHAMPAGNE_WALL[1], PARTITION_Y + 0.5,
                      stroke=LIGHT, stroke_width=2))
    target("lower", "UMBRA hidden door (ECLIPSE side)", [(sum(SPEAK_DOOR) / 2, pw + ga)])

    # acoustic panels on the wall faces
    for (x0, y0, x1, y1, face) in CLUB_ACOUSTIC_RUNS:
        d = 0.5                                 # drawn depth only (wall-mounted, not registered)
        r = (x0, y0, x0 + d, y1) if face == FACE_E else (x0, y0, x1, y0 + d)
        out.append(v.rect(*r, fill="#1a1817", stroke="#57504a", stroke_width=0.4))

    # overhead (not registered; nothing hangs below CLUB_RIG_MIN_Z over a walkable floor): the corona flush
    # under the ceiling (dashed, as a ceiling feature) with its 8 lights, the halo's two rings with their heads,
    # strobes and cables, the line arrays, the VIP and bar speakers; on the DJ platform the LED wall, lasers and
    # haze machines
    ring = [halo_point(CORONA, d) for d in range(360)]
    out.append(f'<polyline points="{" ".join(f"{v.X(x):.2f},{v.Y(y):.2f}" for x, y in ring + ring[:1])}" '
               f'fill="none" stroke="#f4f6f8" stroke-width="{0.5 * v.sc:.2f}" opacity="0.7" '
               f'stroke-dasharray="6 3"/>')
    for d in CORONA_LIGHTS:
        out.append(v.circle(*halo_point(CORONA, d), 0.4, fill="#f4f6f8", opacity="0.85"))
    for o, heads, strobes, cables in ((HALO_OUTER, HALO_OUTER_HEADS, HALO_OUTER_STROBES, HALO_OUTER_CABLES),
                                      (HALO_INNER, HALO_INNER_HEADS, HALO_INNER_STROBES, HALO_INNER_CABLES)):
        ring = [halo_point(o, d) for d in range(360)]
        out.append(f'<polyline points="{" ".join(f"{v.X(x):.2f},{v.Y(y):.2f}" for x, y in ring + ring[:1])}" '
                   f'fill="none" stroke="#9a9389" stroke-width="{v.sc:.2f}" opacity="0.7"/>')   # drawn a stud wide
        for d in heads:
            out.append(v.circle(*halo_point(o, d), 1, fill=violet, stroke=INK, stroke_width=0.5))
        for d in strobes:
            x, y = halo_point(o, d)
            out.append(v.rect(x - 0.7, y - 0.7, x + 0.7, y + 0.7, fill=edge, stroke=INK, stroke_width=0.5))
        for d in cables:
            out.append(v.circle(*halo_point(o, d), 0.35, fill=edge))
    for (x, y) in CLUB_ARRAYS + CLUB_VIP_SPEAKERS:
        out.append(v.rect(x - 1, y - 1, x + 1, y + 1, fill=BLACK, stroke=CLUB_INK, stroke_width=0.6))
    for bx, by in (CLUB_BAR_SPEAKER, CLUB_SW_SPEAKER, CLUB_SW_CORNER_SPEAKER):
        out.append(v.rect(bx, by - 1, bx + 1, by + 1, fill=BLACK, stroke=CLUB_INK, stroke_width=0.6))
    out.append(v.rect(*CLUB_LED_WALL, fill=edge, opacity="0.85"))
    for (x, y) in CLUB_LASERS:
        out.append(v.circle(x, y, 0.8, fill=violet))
    for (x, y, _z, yaw, *_rest) in CLUB_LASERS_BOOTH + CLUB_LASERS_WALL:   # brief 51's sets, a tick along each yaw
        t = math.radians(yaw)
        out.append(v.line(x, y, x + 2 * math.cos(t), y + 2 * math.sin(t), stroke=violet, stroke_width=0.4))
        out.append(v.circle(x, y, 0.8, fill=violet))
    for (x, y) in CLUB_HAZE + CLUB_HAZE_FLOOR:
        out.append(v.circle(x, y, 0.7, fill="#9a9389"))

    L = lambda *a, **k: out.append(v.text(*a, **k))
    L((CLUB_LOUNGE[0] + CLUB_LOUNGE[2]) / 2, club_e - 2, f"sunken lounge −{CLUB_LOUNGE_DROP:g}", size=5.5,
      fill="#b9a98f", spacing=0.3, halo=False)
    L((club_tx[0] + club_tx[1]) / 2, club_ty[0] - 1.6, "halo overhead · 8 heads · 6 strobes", size=5,
      fill="#b9a98f", spacing=0.2, halo=False)
    return out


def lower_plan(v, sec_y):
    out = []
    out.append(v.rect(0, 0, PLATE, PLATE, fill="#d9d1c4", stroke=POCHE, stroke_width=2))
    wo, wi = LOWER_WALL
    out.append(v.rect(wi, wi, INT_X, PLATE - wi, fill="#cbc1b2"))
    out.append(v.rect(INT_X, PARTITION_Y, PLATE - wi, PLATE - wi, fill=CLUB))
    out.append(v.rect(INT_X, wi, PLATE - wi, PARTITION_Y, fill=SPEAKEASY))
    # solid perimeter wall (no façade views); ECLIPSE sits behind a 2-stage door; UMBRA has its own hidden
    # door from the bar lounge and a second hidden door from ECLIPSE
    c0, c1 = CLUB_DOOR
    s0, s1 = SPEAK_DOOR
    u0, u1 = UMBRA_DOOR
    iw, pw = INT_X + INT_WALL, PARTITION_Y + PARTITION_T
    # east of INT_X the lower facade has no solid wall (ECLIPSE north and east, UMBRA east and south): black-tinted
    # facade glass instead
    perimeter = ((wo, wo, wi, PLATE - wo), (wo, PLATE - wi, INT_X, PLATE - wo), (wo, wo, INT_X, wi))
    for r in perimeter + ((INT_X, wo, iw, u0), (INT_X, u1, iw, c0), (INT_X, c1, iw, PLATE - wo),
                          (INT_X, PARTITION_Y, s0, pw), (s1, PARTITION_Y, PLATE - wo, pw)):
        out.append(v.rect(*r, fill=POCHE))
    out.append(v.rect(INT_X, c0, iw, c1, fill="#57504a"))                     # outer flush door
    out.append(v.rect(s0, PARTITION_Y, s1, pw, fill=WALNUT))                  # hidden door ECLIPSE -> UMBRA
    out.append(v.rect(INT_X, u0, iw, u1, fill=WALNUT))                        # hidden door bar lounge -> UMBRA
    for r in perimeter:
        reg("lower", "perimeter wall", *r, kind="solid")
    for r in TINTED_GLASS:
        out.append(v.line(*r, stroke=BLACK, stroke_width=2.4))
        x0, y0, x1, y1 = r                       # the glass line closes the floor to the plate edge beyond it
        if y0 == y1:
            reg("lower", "tinted facade glass", x0, min(y0, 0 if y0 < PLATE / 2 else PLATE), x1,
                max(y0, 0 if y0 < PLATE / 2 else PLATE), kind="solid")
        else:
            reg("lower", "tinted facade glass", min(x0, 0 if x0 < PLATE / 2 else PLATE), y0,
                max(x0, 0 if x0 < PLATE / 2 else PLATE), y1, kind="solid")
    wall_with_openings("lower", INT_X, wo, iw, PLATE - wo, [UMBRA_DOOR, CLUB_DOOR], horizontal=False)
    wall_with_openings("lower", INT_X, PARTITION_Y, PLATE - wo, pw, [SPEAK_DOOR], horizontal=True)
    reg_core("lower")
    target("lower", "lower lift lobby", [(AXIS_X, (LOBBY[1] + LOBBY[3]) / 2)], CLEAR_PRIMARY)
    reg("lower", "light shaft", *SHAFT, kind="solid")
    reg("lower", "east flight", FLIGHT_W[1][0], LANDING_Y, FLIGHT_W[1][1], VOID[3], kind="solid")
    g = GLASS_IN
    out += facade_fins(v, g, g, g, PLATE - g, (-1, 0))
    out += facade_fins(v, g, PLATE - g, PLATE - g, PLATE - g, (0, 1))
    out += facade_fins(v, g, g, PLATE - g, g, (0, -1))
    out += facade_fins(v, PLATE - g, g, PLATE - g, PLATE - g, (1, 0))

    # ---- night club (top two thirds): vestibule on the entry axis, stepped dance floor + DJ at the façade
    #      wall, bar to the north, raised VIP behind a low wall to the south
    def u_booth(x0, y0, opens_north, name, round_table=False, fill=WALNUT):
        b, t = BOOTH, BOOTH_ARM
        yb = y0 if opens_north else y0 + b - t
        out.append(v.rect(x0, yb, x0 + b, yb + t, fill=fill))
        out.append(v.rect(x0, y0, x0 + t, y0 + b, fill=fill))
        out.append(v.rect(x0 + b - t, y0, x0 + b, y0 + b, fill=fill))
        tcx, tcy, th = x0 + b / 2, (yb + t + y0 + b) / 2 if opens_north else (y0 + yb) / 2, BOOTH_TABLE_HALF
        if round_table:                         # UMBRA's tables are round (README section 8's exception)
            out.append(v.circle(tcx, tcy, th, fill="#2a2624", stroke=BRASS, stroke_width=0.8))
        else:
            out.append(v.rect(tcx - th, tcy - th, tcx + th, tcy + th, fill="#2a2624", stroke="#6b5a48",
                              stroke_width=0.8))
        reg("lower", name, x0, y0, x0 + b, y0 + b)

    vx0, vy0, vx1, vy1 = VESTIBULE
    out.append(v.rect(vx0, vy0, vx1, vy1, fill="#2a2624"))
    vt = VESTIBULE_WALL
    for r in ((vx0, vy1 - vt, vx1, vy1), (vx0, vy0, vx1, vy0 + vt), (vx1 - vt, vy0, vx1, c0), (vx1 - vt, c1, vx1, vy1)):
        out.append(v.rect(*r, fill=POCHE))
        reg("lower", "vestibule wall", *r, kind="solid")
    out.append(v.rect(*COAT_CHECK, fill=WALNUT))                               # coat check
    out.append(v.rect(*SECURITY_PODIUM, fill=BRASS))                          # security podium
    for y in (c0, c1):
        out.append(v.line(vx1, y, vx1 + 4, CLUB_AXIS_Y, stroke=CLUB_INK, stroke_width=1))   # inner door
    reg("lower", "coat check", *COAT_CHECK)
    target("lower", "club flush door (outside)", [(INT_X - 6, CLUB_AXIS_Y)], CLEAR_PRIMARY)
    target("lower", "club vestibule", [((vx0 + vx1) / 2, CLUB_AXIS_Y)])

    # sunken dance pit: rim, two steps down, polished black floor; rail on the rim, open toward the entry and the DJ
    px0, py0, px1, py1 = DANCE
    st = DANCE_STEP
    out.append(v.rect(px0, py0, px1, py1, fill="#3a3430", stroke="#8a7560", stroke_width=1.2))
    out.append(v.rect(px0 + st, py0 + st, px1 - st, py1 - st, fill="#2f2a27", stroke="#6b5a48", stroke_width=0.8))
    fx0, fy0, fx1, fy1 = px0 + 2 * st, py0 + 2 * st, px1 - 2 * st, py1 - 2 * st
    out.append(v.rect(fx0, fy0, fx1, fy1, fill="#4a4038", stroke="#6b5a48", stroke_width=1))
    cx_mid = (px0 + px1) / 2
    for seg in pit_rail_segments():
        out.append(v.line(*seg, stroke=CLUB_INK, stroke_width=1.2, opacity="0.7"))
    for (x0, y0, x1, y1) in ((px0 - 0.5, CLUB_AXIS_Y, px0 + 2 * st + 1, CLUB_AXIS_Y),
                             (cx_mid, py1 + 0.5, cx_mid, py1 - 2 * st - 1), (cx_mid, py0 - 0.5, cx_mid, py0 + 2 * st + 1)):
        out.append(f'<path d="M{v.X(x0):.1f},{v.Y(y0):.1f} L{v.X(x1):.1f},{v.Y(y1):.1f}" stroke="{CLUB_INK}" '
                   f'stroke-width="1.2" marker-end="url(#arr)" opacity="0.8"/>')
    target("lower", "dance floor", [((px0 + px1) / 2, CLUB_AXIS_Y)])
    target("lower", "club DJ (front)", [((px1 + DJ_CLUB[0]) / 2, CLUB_AXIS_Y)])

    # DJ platform against the façade wall: console in front, DJ behind it, speakers closing both sides
    jx0, jy0, jx1, jy1 = DJ_CLUB
    out.append(v.rect(*DJ_PLATFORM, fill="#2a2624", stroke="#6b5a48", stroke_width=0.8))
    out.append(v.rect(*DJ_CLUB, fill=POCHE, stroke=INK, stroke_width=1))
    out.append(v.line(jx0 - 0.4, jy0, jx0 - 0.4, jy1, stroke=BRASS, stroke_width=1.6))
    out.append(v.circle((jx1 + DJ_PLATFORM[2]) / 2, CLUB_AXIS_Y, 1.2, fill=CLUB_INK))
    for r in DJ_CLUB_SPEAKERS:
        out.append(v.rect(*r, fill=BLACK, stroke="#6b5a48", stroke_width=0.6))
    reg("lower", "club DJ platform", *DJ_PLATFORM)

    # small service bar tucked against the west wall, north of the vestibule
    sb, sk = SERVICE_BAR, SERVICE_BACK
    out.append(v.rect(*sk, fill=LIGHT, opacity="0.45"))
    out.append(v.rect(*sb, fill=WALNUT, stroke=INK, stroke_width=1))
    stool_x = sb[2] + BAR_STOOL_SET
    out.append(v.line(sb[2] + 0.4, sb[1], sb[2] + 0.4, sb[3], stroke="#f4f6f8", stroke_width=1.2))
    for y in SERVICE_STOOLS:
        out.append(v.rect(stool_x - STOOL_HALF, y - STOOL_HALF, stool_x + STOOL_HALF, y + STOOL_HALF,
                          fill="#8a7560", stroke=INK, stroke_width=0.6))
    reg("lower", "service bar + stools", sb[0], sb[1], stool_x + STOOL_HALF, sb[3])
    reg("lower", "service back-bar", *sk)
    target("lower", "service bar", [(stool_x + STOOL_HALF + CLEAR_AISLE / 2, (sk[1] + sk[3]) / 2)])   # stools' edge + half an aisle
    target("lower", "service bar (behind)", [((sk[2] + sb[0]) / 2, (sb[1] + sb[3]) / 2)])
    target("lower", "service bar pickup", [SERVICE_BAR_PICKUP])

    # raised VIP ledge to the south, rail overlooking the pit, two booths against the speakeasy wall
    out.append(v.rect(*VIP_LEDGE, fill="#3f3530"))
    for r in vip_rails():
        out.append(v.rect(*r, fill="#8a7560"))
        reg("lower", "VIP rail", *r, kind="solid")
    for x0 in VIP_BOOTH_X:
        u_booth(x0, VIP_BOOTH_Y, True, "club VIP booth", fill=BLACK)
        target("lower", "club VIP booth", [(x0 + BOOTH / 2, VIP_BOOTH_Y + BOOTH + CLEAR_AISLE / 2)])
    out += eclipse_fitout(v)

    # ---- speakeasy (bottom third): bar against the partition, armchairs, booths along the south wall
    ub, uk = UMBRA_BAR, UMBRA_BACK
    stool_y = ub[1] - BAR_STOOL_SET
    out.append(v.rect(*uk, fill=LIGHT, opacity="0.5"))
    out.append(v.rect(*ub, fill=WALNUT, stroke=INK, stroke_width=1))
    out.append(v.line(ub[0], ub[1] - 0.4, ub[2], ub[1] - 0.4, stroke=BRASS, stroke_width=1.4))
    for x in UMBRA_STOOLS:
        out.append(v.rect(x - STOOL_HALF, stool_y - STOOL_HALF, x + STOOL_HALF, stool_y + STOOL_HALF,
                          fill="#8a7560", stroke=INK, stroke_width=0.6))
    reg("lower", "speakeasy bar", ub[0], stool_y - STOOL_HALF, ub[2], ub[3])
    reg("lower", "speakeasy back-bar", *uk)
    target("lower", "speakeasy bar", [((uk[0] + uk[2]) / 2, 56)])
    target("lower", "speakeasy bar (behind)", [((ub[0] + ub[2]) / 2, (ub[3] + uk[1]) / 2)])
    target("lower", "speakeasy bar pickup", [UMBRA_BAR_PICKUP])
    th, ch, cg, ua = CLUB_TABLE_HALF, CLUB_CHAIR_HALF, CLUB_CHAIR_GAP, UMBRA_AISLE
    co = CLUB_CHAIR_OFF

    def club(tx, ty, offs):                     # a round club table (UMBRA only) with chairs at the offsets
        for dx, dy in offs:
            out.append(v.rect(tx + dx - ch, ty + dy - ch, tx + dx + ch, ty + dy + ch, fill="#184e52", stroke=INK,
                              stroke_width=0.6))
        out.append(v.circle(tx, ty, th, fill="#2a2624", stroke=BRASS, stroke_width=0.8))

    for k, cl in enumerate(UMBRA_CLUSTERS):     # organic clusters: turned seats round small round tables
        boxes, seats = club_parts(cl)
        cx, cy = cl[0], cl[1]
        for (px, py, t, ex, ey, r, hl, hd) in seats:
            ux, uy, vx, vy = math.cos(r), math.sin(r), -math.sin(r), math.cos(r)
            corners = [(px + sx * hd * ux + sy * hl * vx, py + sx * hd * uy + sy * hl * vy)
                       for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            out.append(v.poly(corners, fill="#184e52", stroke=INK, stroke_width=0.6))
            reach = [(px + (ex + ua / 2) * math.copysign(1, math.cos(t)) if abs(math.cos(t)) > 0.5 else px,
                      py + (ey + ua / 2) * math.copysign(1, math.sin(t)) if abs(math.sin(t)) > 0.5 else py)]
            reach += [(px + ex + ua / 2, py), (px - ex - ua / 2, py), (px, py + ey + ua / 2), (px, py - ey - ua / 2)]
            target("lower", "speakeasy cluster seat", reach, ua)
        out.append(v.circle(cx, cy, th, fill="#2a2624", stroke=BRASS, stroke_width=0.8))
        for b in boxes:
            reg("lower", "speakeasy cluster", *b)
    for (x0, y0, x1, y1, side), tables in zip(UMBRA_BANQUETTES, UMBRA_BANQUETTE_TABLES):
        out.append(v.rect(x0, y0, x1, y1, fill="#184e52", stroke=INK, stroke_width=0.6))
        front = x0 if side == FACE_W else y0    # the bench's seat front
        for t in tables:
            tc = front - cg - th                # table centre, off the bench front
            cc = tc - co                        # the chair opposite
            reach = cc - ch - ua / 2            # its back, plus half the aisle
            if side == FACE_W:
                club(tc, t, ((-co, 0),))
                target("lower", "speakeasy banquette", [(reach, t)], ua)
            else:
                club(t, tc, ((0, -co),))
                target("lower", "speakeasy banquette", [(t, reach)], ua)
        far = front - BANQUETTE_REACH
        if side == FACE_W:
            reg("lower", "speakeasy banquette", far, y0, x1, y1)
        else:
            reg("lower", "speakeasy banquette", x0, far, x1, y1)
    for x0 in UMBRA_BOOTH_X:
        u_booth(x0, UMBRA_BOOTH_Y, True, "speakeasy booth", round_table=True, fill="#184e52")   # teal velvet
        target("lower", "speakeasy booth", [(x0 + BOOTH / 2, UMBRA_BOOTH_Y + BOOTH + ua / 2)], ua)
    for (px, py) in UMBRA_PLANTS:               # potted trees, solid pots
        h = UMBRA_POT / 2
        out.append(v.rect(px - h, py - h, px + h, py + h, fill="#22252b", stroke=BRASS, stroke_width=0.6))
        out.append(v.circle(px, py, UMBRA_POT, fill="#4a6a3c", opacity="0.5"))
        reg("lower", "speakeasy plant", px - h, py - h, px + h, py + h)
    # UMBRA extras: the library wall with its fireplace, the humidor, the piano corner, the gramophone (registered,
    # each with a target); the card table on its cluster; the fans and the art (overhead and wall-hung)
    lb = UMBRA_LIBRARY
    out.append(v.rect(*lb, fill=WALNUT, stroke=BRASS, stroke_width=0.5))
    for y in range(math.ceil(lb[1]), math.floor(lb[3]), 2):   # shelf bays, drawn only
        out.append(v.line(lb[0], y, lb[2], y, stroke=OAK_LT, stroke_width=0.3, opacity="0.6"))
    reg("lower", "UMBRA library", *lb)
    target("lower", "UMBRA library", [front_point((lb[0], lb[1], lb[2], (lb[1] + lb[3]) / 2), "E")])
    fp = UMBRA_FIREPLACE
    on_west = fp[0] <= INT_X + INT_WALL         # set into the west wall's library, or on the partition
    out.append(v.rect(*fp, fill=STONE_LO, stroke=BRASS, stroke_width=0.6))
    box = (fp[0], fp[1] + 1, fp[0] + UMBRA_LIBRARY_D, fp[3] - 1) if on_west else \
        (fp[0] + 1, fp[3] - UMBRA_LIBRARY_D, fp[2] - 1, fp[3])   # the firebox in the surround (drawn only)
    out.append(v.rect(*box, fill=BLACK))
    out.append(v.rect(box[0] + 0.3, box[1] + 0.3, box[2] - 0.3, box[3] - 0.3, fill=EMBER))
    reg("lower", "UMBRA fireplace", *fp)
    target("lower", "UMBRA fireplace", [front_point(fp, "E" if on_west else "S")])
    out.append(v.rect(*UMBRA_HUMIDOR, fill=GLASS, opacity="0.8", stroke=BRASS, stroke_width=0.6))
    reg("lower", "UMBRA humidor", *UMBRA_HUMIDOR)
    target("lower", "UMBRA humidor", [front_point(UMBRA_HUMIDOR, "E" if UMBRA_HUMIDOR[0] <= INT_X + INT_WALL else "S")])
    case, bench, lamp, rug = umbra_piano_parts(UMBRA_PIANO)
    out.append(v.rect(*rug, fill="#8a6a4a", opacity="0.35", stroke=BRASS, stroke_width=0.5))
    out.append(v.rect(*case, fill=BLACK, stroke=BRASS, stroke_width=0.6))
    out.append(v.rect(*bench, fill="#184e52", stroke=INK, stroke_width=0.5))
    out.append(v.rect(*lamp, fill=LIGHT, stroke=BRASS, stroke_width=0.4))
    for r, name in ((case, "UMBRA piano"), (bench, "UMBRA piano bench"), (lamp, "UMBRA piano lamp")):
        reg("lower", name, *r)
    target("lower", "UMBRA piano bench", [front_point(bench, "N" if UMBRA_PIANO[2] == FACE_N else "S", ua)], ua)
    gr = UMBRA_GRAMOPHONE
    out.append(v.rect(*gr, fill=WALNUT, stroke=BRASS, stroke_width=0.5))
    out.append(v.circle((gr[0] + gr[2]) / 2, (gr[1] + gr[3]) / 2, UMBRA_GRAMOPHONE_S / 3, fill=BRASS))
    reg("lower", "UMBRA gramophone", *gr)
    target("lower", "UMBRA gramophone", [front_point(gr, "W", ua)], ua)
    out.append(v.rect(UMBRA_CARD_TABLE[0] - th, UMBRA_CARD_TABLE[1] - th, UMBRA_CARD_TABLE[0] + th,
                      UMBRA_CARD_TABLE[1] + th, fill="#184e52", stroke=BRASS, stroke_width=0.8))
    for (x, y) in UMBRA_FANS:
        out.append(v.circle(x, y, UMBRA_FAN_R, fill="none", stroke=CLUB_INK, stroke_width=0.6, opacity="0.6",
                            stroke_dasharray="2 1.5"))
    for r in UMBRA_ART:
        out.append(v.line(*r, stroke=BRASS, stroke_width=1.6, stroke_dasharray="2.5 1.2"))
    target("lower", "UMBRA hidden door (speak door, inside)", [(sum(SPEAK_DOOR) / 2, PARTITION_Y - CLEAR_AISLE)])   # an
                                            # aisle in from the partition, through a 6-wide door
    target("lower", "UMBRA hidden door (outside)", [(INT_X - 6, sum(UMBRA_DOOR) / 2)], CLEAR_PRIMARY)
    target("lower", "UMBRA hidden door (inside)", [(INT_X + 6, sum(UMBRA_DOOR) / 2)])   # through a 6-wide door
    for r in (UMBRA_DOOR_LEAF, SPEAK_DOOR_LEAF):     # bookcase leaves parked open
        out.append(v.rect(*r, fill=WALNUT, stroke=INK, stroke_width=0.6))
        reg("lower", "bookcase door (open)", *r, kind="solid")

    # ---- private rooms: north row (A3 / B3 stand as features in the wide end rooms) and west rows
    ny, wx, rw, ri = NORTH_ROOM_Y, WEST_ROOM_X, ROOM_WALL, ROOM_OPEN_INSET
    wi = LOWER_WALL[1]
    for k, ((a, b, tx), door) in enumerate(zip(NORTH_ROOMS, NORTH_SCREEN_DOORS)):
        extra = [(x, dr) for (i, x), dr in zip(NORTH_ROOM_EXTRA_TABLES, NORTH_EXTRA_SCREEN_DOORS) if i == k]
        out.append(v.rect(a, ny, b, PLATE - wi, fill="#b9ad9b", stroke=POCHE, stroke_width=1.6))
        out.append(v.line(a + ri, ny, b - ri, ny, stroke=LIGHT, stroke_width=3))
        reg("lower", "north private room", a, ny, b, PLATE - wi, kind="room")
        for r in ((a, ny, a + rw, PLATE - wi), (b - rw, ny, b, PLATE - wi)):
            reg("lower", "room wall", *r, kind="solid")
        wall_with_openings("lower", a, ny, b, ny + rw, [(a + ri, b - ri)], horizontal=True)
        doors = [door] + [dr for (_, dr) in extra]
        wall_with_openings("lower", a + ri, ny, b - ri, ny + rw, doors, horizontal=True)   # screens
        for (d0, d1) in doors:
            out.append(v.line(d0, ny, d1, ny, stroke=PAPER, stroke_width=3.4))
        for x in [tx] + [x for (x, _) in extra]:
            out += table(v, "lower", "private-room table", x, NORTH_ROOM_TABLE_Y, sides=(True, True), seats=4)
    for k, ((b, d), (d0, d1), ys) in enumerate(zip(WEST_ROOMS, WEST_SCREEN_DOORS, WEST_ROOM_TABLES)):
        out.append(v.rect(wi, b, wx, d, fill="#b9ad9b", stroke=POCHE, stroke_width=1.6))
        out.append(v.line(wx, b + ri, wx, d - ri, stroke=LIGHT, stroke_width=3))
        reg("lower", "west private room", wi, b, wx, d, kind="room")
        for r in ((wi, b, wx, b + rw), (wi, d - rw, wx, d)):
            reg("lower", "room wall", *r, kind="solid")
        wall_with_openings("lower", wx - rw, b, wx, d, [(b + ri, d - ri)], horizontal=False)
        if k != WEST_RESTROOM_ROOM:                     # the restroom room has no screen front: its front stays open
            wall_with_openings("lower", wx - rw, b + ri, wx, d - ri, [(d0, d1)], horizontal=False)   # screens
            out.append(v.line(wx, d0, wx, d1, stroke=PAPER, stroke_width=3.4))
        for y in ys:
            out += table(v, "lower", "private-room table", WEST_ROOM_TABLE_X, y, rot=True, sides=(True, True),
                         seats=4)
    # the floor-seating platform in place of one west room's second table: registered as "raised" (the column
    # rule applies; walking does not stop at one riser); the soban and its cushions block walking, and each cushion
    # has its own target behind it, as each seated side of a table has
    out.append(v.rect(*WEST_PLATFORM, fill=OAK, fill_opacity="0.55", stroke=WALNUT, stroke_width=1.2))
    reg("lower", "floor-seating platform", *WEST_PLATFORM, kind="raised")
    fh = FLOOR_CUSHION / 2
    sx = (WEST_SOBAN[0] + WEST_SOBAN[2]) / 2
    for (x, y) in WEST_PLATFORM_CUSHIONS:
        out.append(v.rect(x - fh, y - fh, x + fh, y + fh, fill=OAK_LT, stroke=INK, stroke_width=0.6))
        target("lower", "floor-seating cushion", [(x + math.copysign(fh + CLEAR_AISLE / 2, x - sx), y)])
    out.append(v.rect(*WEST_SOBAN, fill=WALNUT, stroke=INK, stroke_width=0.8))
    cx_ = [x for (x, _) in WEST_PLATFORM_CUSHIONS]
    reg("lower", "soban + floor cushions", min(cx_) - fh, WEST_SOBAN[1], max(cx_) + fh, WEST_SOBAN[3])
    # the booked rooms' brass door plates (brief 29 item 3) on the fronts' corridor faces beside their walk-in gaps,
    # reserved solid as if proud of the wall line
    for plates in NORTH_DOOR_PLATES + WEST_DOOR_PLATES:
        for (x0, y0, x1, y1, _) in plates:
            out.append(v.rect(x0, y0, x1, y1, fill=BRASS, stroke=BRASS, stroke_width=2.4))
            reg("lower", "door plate", x0, y0, x1, y1, kind="solid")

    # communal grill counter (north of core)
    cx0, cy0, cx1, cy1 = COMMUNAL
    cs = COMMUNAL_STOOL_SET
    out.append(v.rect(*COMMUNAL, fill="#2f2c2a", stroke=INK, stroke_width=1.2))
    tm, tw = (cy0 + cy1) / 2, TRENCH_W / 2      # one ember trench under a brass-edged grate, downdraft only
    out.append(v.rect(cx0 + TRENCH_INSET, tm - tw, cx1 - TRENCH_INSET, tm + tw, fill=EMBER, stroke=BRASS,
                      stroke_width=1.2))
    for dy in (-tw / 2, 0, tw / 2):
        out.append(v.line(cx0 + TRENCH_INSET, tm + dy, cx1 - TRENCH_INSET, tm + dy, stroke="#3a3632",
                          stroke_width=0.5))
    for x in COMMUNAL_STOOLS:
        for sy in (cy0 - cs, cy1 + cs):
            out.append(v.rect(x - STOOL_HALF, sy - STOOL_HALF, x + STOOL_HALF, sy + STOOL_HALF, fill=OAK_LT,
                              stroke=INK, stroke_width=0.6))
    reg("lower", "communal counter + stools", cx0, cy0 - cs - STOOL_HALF, cx1, cy1 + cs + STOOL_HALF)
    target("lower", "communal counter (south side)", [(84, 170)], CLEAR_PRIMARY)
    target("lower", "communal counter (north side)", [(84, 197)])
    target("lower", "north private rooms (front)", [(74, 198)], CLEAR_PRIMARY)

    # glass-enclosed bar at the stair foot, backlit back-bar along the south wall
    gx0, gy0, gx1, gy1 = BAR_GLASS
    bx0, by0, bx1, by1 = BAR_COUNTER
    bar_stool_y = by1 + BAR_STOOL_SET
    out.append(v.rect(*BAR_COUNTER, fill=WALNUT, stroke=INK, stroke_width=1.2))
    out.append(v.line(bx0, by1 + 0.4, bx1, by1 + 0.4, stroke=BRASS, stroke_width=1.6))
    out.append(v.rect(*BACK_BAR, fill=LIGHT, opacity="0.9"))
    out.append(v.rect(*BACK_BAR, fill=LIGHT, filter="url(#glow)", opacity="0.6"))
    for x in BAR_STOOLS:
        out.append(v.rect(x - STOOL_HALF, bar_stool_y - STOOL_HALF, x + STOOL_HALF, bar_stool_y + STOOL_HALF,
                          fill=OAK_LT, stroke=INK, stroke_width=0.6))
    reg("lower", "bar counter + stools", bx0, by0, bx1, bar_stool_y + STOOL_HALF)
    reg("lower", "back-bar", *BACK_BAR)
    target("lower", "glass bar (behind the counter)", [((bx0 + bx1) / 2, (BACK_BAR[3] + by0) / 2)])
    target("lower", "glass bar pickup", [GLASS_BAR_PICKUP])
    d0, d1 = BAR_DOOR
    out.append(v.rect(gx0, gy0, gx1, gy1, fill=GLASS, opacity="0.08"))
    for seg in ((gx0, gy0, gx0, gy1), (gx1, gy0, gx1, gy1), (gx0, gy1, d0, gy1), (d1, gy1, gx1, gy1)):
        out.append(v.line(*seg, stroke=GLASS, stroke_width=2.6))
    for x in range(gx0 + 6, gx1, 6):
        if not d0 <= x <= d1:
            out.append(v.line(x, gy1 - 0.8, x, gy1 + 0.8, stroke=GLASS, stroke_width=1.4))
    for y in range(gy0 + 6, gy1, 6):
        for x in (gx0, gx1):
            out.append(v.line(x - 0.8, y, x + 0.8, y, stroke=GLASS, stroke_width=1.4))
    for a, b in ((d0, (d0 + d1) / 2), (d1, (d0 + d1) / 2)):
        out.append(v.line(a, gy1, a + (b - a) * 0.7, gy1 + 4, stroke=GLASS, stroke_width=1.2))
    out.append(v.line(d0, gy1, d1, gy1, stroke=GLASS, stroke_width=0.8, stroke_dasharray="3 3"))
    reg("lower", "glass bar enclosure", gx0, gy0, gx1, gy1, kind="room")
    for r in ((gx0, gy0, gx0 + 0.8, gy1), (gx1 - 0.8, gy0, gx1, gy1)):
        reg("lower", "bar glass", *r, kind="solid")
    wall_with_openings("lower", gx0, gy1 - 0.8, gx1, gy1, [(d0, d1)], horizontal=True)
    target("lower", "glass bar door (outside)", [(sum(BAR_DOOR) / 2, gy1 + 6)], CLEAR_PRIMARY)
    target("lower", "glass bar (inside, at the stools)", [(sum(BAR_DOOR) / 2, gy1 - 6)])

    # bar lounge: horseshoe booths, a charcoal banquette (its back darker, its front piped in brass) round a round
    # low table, the seats marked; each registered as its real footprint (the banquette's arc and the table's disc)
    # with one target in its opening, at the table: a guest steps straight in
    for (tx, ty), od in zip(LOUNGE_GROUPS, LOUNGE_BOOTH_OPEN):
        bench, top = lounge_booth(tx, ty, od)
        _, _, rf, rb, a0, a1 = bench
        back = (tx, ty, rb - LOUNGE_BOOTH_BACK, rb, a0, a1)
        out.append(v.poly(sector_outline(bench), fill="#4a4743", stroke=INK, stroke_width=0.6))
        out.append(v.poly(sector_outline(back), fill="#2f2c2a", stroke=INK, stroke_width=0.4))
        front = sector_outline((tx, ty, rf, rf, a0, a1))   # the piping: the seat front's arc, there and back
        out.append(v.poly(front[:len(front) // 2], fill="none", stroke=BRASS, stroke_width=0.8))
        for k in range(1, LOUNGE_BOOTH_SEATS):      # the seams between the seats
            a = math.radians(a0 + LOUNGE_BOOTH_WRAP * k / LOUNGE_BOOTH_SEATS)
            out.append(v.line(tx + rf * math.cos(a), ty + rf * math.sin(a), tx + (rb - LOUNGE_BOOTH_BACK) *
                              math.cos(a), ty + (rb - LOUNGE_BOOTH_BACK) * math.sin(a), stroke=INK, stroke_width=0.4))
        out.append(v.circle(tx, ty, LOUNGE_BOOTH_TABLE_R, fill="#3d3a37", stroke=INK, stroke_width=0.8))
        reg_sector("lower", "bar lounge booth", bench)
        reg_sector("lower", "bar lounge booth table", top)
        d = LOUNGE_BOOTH_TABLE_R + CLEAR_AISLE / 2
        target("lower", "bar lounge booth (in its opening)",
               [(tx + d * math.cos(math.radians(od)), ty + d * math.sin(math.radians(od)))])
    for (tx, ty) in HWA_OPEN_TABLES:            # grill tables on the open floor
        out += table(v, "lower", "HWA open-floor table", tx, ty, sides=(True, True), seats=4)

    # the UMBRA bookcase door's surroundings on the HWA side: rug, display framing it, reading nook, waiting bench
    out.append(v.rect(*NOOK_RUG, fill="#8a6a4a", opacity="0.35", stroke=BRASS, stroke_width=0.5))
    for r, name, fill in zip(NOOK_DISPLAYS, ("nook glass case", "nook plant group"), (GLASS, PLANT)):
        out.append(v.rect(*r, fill=fill, stroke=INK, stroke_width=0.6))
        reg("lower", name, *r)
    nx, ny_ = NOOK_READING
    co, ch = CLUB_CHAIR_OFF, CLUB_CHAIR_HALF
    for s_ in (-1, 1):                          # the two armchairs, facing the side table
        out.append(v.rect(nx - ch, ny_ + s_ * co - ch, nx + ch, ny_ + s_ * co + ch, fill=WALNUT, stroke=INK,
                          stroke_width=0.6))
    out.append(v.circle(nx, ny_, CLUB_TABLE_HALF, fill="#3d3a37", stroke=BRASS, stroke_width=0.6))
    reg("lower", "nook reading chairs", nx - ch, ny_ - co - ch, nx + ch, ny_ + co + ch)
    target("lower", "nook reading chairs", [(nx - ch - CLEAR_AISLE / 2, ny_)])   # beside the table, between them
    out.append(v.rect(*NOOK_BENCH, fill=WALNUT, stroke=INK, stroke_width=0.6))
    reg("lower", "nook bench", *NOOK_BENCH)
    target("lower", "nook bench", [(NOOK_BENCH[0] - CLEAR_AISLE / 2, (NOOK_BENCH[1] + NOOK_BENCH[3]) / 2)])

    # brief 21: the column wraps (benches walnut with a brass front, their back pads charcoal; ledges brass), each
    # registered solid on its column with a target half an aisle off the middle of its front; the art panels
    # (brass ticks on the column faces, overhead: not registered); the tea alcove (raised, its sobans and cushions
    # blocking, a target between the sobans and one before each); the art screen (registered, no target)
    def wrap_target(name, x, y, deg, off):
        a = math.radians(deg)
        target("lower", name, [(x + off * math.cos(a), y + off * math.sin(a))])
    for sec in COL_BENCH_ARCS:
        cx_, cy_, r0, r1, a0, a1 = sec
        out.append(v.poly(sector_outline(sec), fill=WALNUT, stroke=INK, stroke_width=0.5))
        out.append(v.poly(sector_outline((cx_, cy_, r0, r0 + COL_BENCH_BACK, a0, a1)), fill="#3d3a37", stroke="none"))
        front = sector_outline((cx_, cy_, r1, r1, a0, a1))
        front = front[:len(front) // 2]             # the outer arc (a polygon would close it with a chord)
        out += [v.line(*front[k], *front[k + 1], stroke=BRASS, stroke_width=0.8) for k in range(len(front) - 1)]
        reg_sector("lower", "column wrap bench", sec, kind="solid")
        wrap_target("column wrap bench", cx_, cy_, (a0 + a1) / 2, r1 + CLEAR_AISLE / 2)
    for sec in COL_LEDGE_ARCS:
        cx_, cy_, r0, r1, a0, a1 = sec
        out.append(v.poly(sector_outline(sec), fill=BRASS, opacity="0.75", stroke=INK, stroke_width=0.4))
        reg_sector("lower", "column wrap ledge", sec, kind="solid")
        wrap_target("column wrap ledge", cx_, cy_, (a0 + a1) / 2, r1 + CLEAR_AISLE / 2)
    for (x0, y0, x1, y1, f) in COL_CROSS_BENCHES:
        out.append(v.rect(x0, y0, x1, y1, fill=WALNUT, stroke=INK, stroke_width=0.5))
        reg("lower", "column wrap bench", x0, y0, x1, y1, kind="solid")
        front = {90: (x0, y1, x1, y1), 270: (x0, y0, x1, y0), 0: (x1, y0, x1, y1), 180: (x0, y0, x0, y1)}[f]
        out.append(v.line(*front, stroke=BRASS, stroke_width=0.8))
    for r in COL_CROSS_CORNERS:                 # an inside corner is narrower than an aisle between its two legs: its
        out.append(v.rect(*r, fill=WALNUT, stroke=BRASS, stroke_width=0.5))   # target is at its mouth, the
        reg("lower", "column wrap corner table", *r, kind="solid")             # cross's square's corner
        sx, sy = math.copysign(1, r[0] - CROSS[0]), math.copysign(1, r[1] - CROSS[1])
        target("lower", "column wrap bench (an inside corner's mouth)", [(CROSS[0] + sx * _cs, CROSS[1] + sy * _cs)])
    for (x0, y0, x1, y1, f) in COL_CROSS_LEDGES:
        out.append(v.rect(x0, y0, x1, y1, fill=BRASS, opacity="0.75", stroke=INK, stroke_width=0.4))
        reg("lower", "column wrap ledge", x0, y0, x1, y1, kind="solid")
        wrap_target("column wrap ledge", (x0 + x1) / 2, (y0 + y1) / 2, f, (y1 - y0) / 2 + CLEAR_AISLE / 2)
    for (x, y, f) in COL_ART_PANELS:
        a = math.radians(f)
        out.append(v.line(x - 1.5 * math.sin(a), y + 1.5 * math.cos(a), x + 1.5 * math.sin(a),
                          y - 1.5 * math.cos(a), stroke=BRASS, stroke_width=2.2))
    out.append(v.rect(*TEA_ALCOVE, fill=OAK, fill_opacity="0.55", stroke=WALNUT, stroke_width=1.2))
    reg("lower", "tea alcove", *TEA_ALCOVE, kind="raised")
    fh = FLOOR_CUSHION / 2
    for (x, y, f) in TEA_CUSHIONS:              # each cushion with its target behind it, on the platform
        out.append(v.rect(x - fh, y - fh, x + fh, y + fh, fill=OAK_LT, stroke=INK, stroke_width=0.6))
        target("lower", "tea cushion", [(x + math.copysign(fh + CLEAR_AISLE / 2, x - _tm[0]), y)])
    out.append(v.rect(*TEA_SOBAN, fill=WALNUT, stroke=INK, stroke_width=0.8))
    cx_ = [x for (x, _, _) in TEA_CUSHIONS]
    reg("lower", "tea soban + floor cushions", min(cx_) - fh, TEA_SOBAN[1], max(cx_) + fh, TEA_SOBAN[3])
    out.append(v.rect(*ART_SCREEN, fill=OAK_LT, stroke=INK, stroke_width=0.6, stroke_dasharray="2 1"))
    reg("lower", "art screen", *ART_SCREEN)
    # the west nook at A2: ledges (solid, with targets, in wraps_report), the high-top (its top, as ECLIPSE's
    # standing tops, with a target at it), the reading chair and its side table (one footprint, a target before
    # the chair), the library shelving (targets off their faces), the panel (overhead)
    for sec in WEST_NOOK_LEDGES:
        cx_, cy_, r0, r1, a0, a1 = sec
        out.append(v.poly(sector_outline(sec), fill=BRASS, opacity="0.75", stroke=INK, stroke_width=0.4))
        reg_sector("lower", "column wrap ledge", sec, kind="solid")
        wrap_target("column wrap ledge", cx_, cy_, (a0 + a1) / 2, r1 + CLEAR_AISLE / 2)
    for (tx_, ty_) in WEST_NOOK_TABLES:
        out.append(v.circle(tx_, ty_, CLUB_HIGHTOP_R, fill=DARK_STONE, stroke=BRASS, stroke_width=0.6))
        reg("lower", "west nook high-top", *standing_box((tx_, ty_)))
        target("lower", "west nook high-top", [(round(tx_ - math.copysign(CLUB_HIGHTOP_R + CLEAR_AISLE / 2
                                                                         + HWA_PIECE_GAP, tx_ - COL_A2[0]), 2),
                                                ty_ + CLEAR_AISLE / 2)])   # its
                                            # standing room on A2's side, above the shelves' end
    ch = CLUB_CHAIR_HALF
    for (hx, hy, _), (sx_, sy_) in zip(WEST_NOOK_CHAIRS, WEST_NOOK_SIDES):
        out.append(v.rect(hx - ch, hy - ch, hx + ch, hy + ch, fill="#8a5a3a", stroke=INK, stroke_width=0.6))
        out.append(v.circle(sx_, sy_, WEST_NOOK_SIDE_R, fill="#3d3a37", stroke=BRASS, stroke_width=0.6))
        reg("lower", "west nook reading chair", hx - ch, hy - ch, hx + ch, hy + ch)
        reg_sector("lower", "west nook side table", (sx_, sy_, 0, WEST_NOOK_SIDE_R, 0, 360))   # round
        target("lower", "west nook reading chair", [(hx, hy - ch - CLEAR_AISLE / 2)])   # before it
    for (x0, y0, x1, y1, f) in WEST_NOOK_SHELVES:
        out.append(v.rect(x0, y0, x1, y1, fill=OAK, stroke=WALNUT, stroke_width=0.5))
        reg("lower", "west nook library shelving", x0, y0, x1, y1)
        target("lower", "west nook library shelving", [front_point((x0, y0, x1, y1), "N" if f == 90 else "S")])
    x, y, f = WEST_NOOK_PANEL
    out.append(v.line(x, y - 1.5, x, y + 1.5, stroke=BRASS, stroke_width=2.2))
    # A1's lounge pocket: each chair with a target on its open (west) side, the round low table, the lamp
    for (hx, hy, _) in A1_LOUNGE_CHAIRS:
        out.append(v.rect(hx - ch, hy - ch, hx + ch, hy + ch, fill="#8a5a3a", stroke=INK, stroke_width=0.6))
        reg("lower", "A1 lounge chair", hx - ch, hy - ch, hx + ch, hy + ch)
        target("lower", "A1 lounge chair", [(hx - ch - CLEAR_AISLE / 2, hy)])
    tx_, ty_ = A1_LOUNGE_TABLE
    out.append(v.circle(tx_, ty_, CLUB_TABLE_HALF, fill=WALNUT, stroke=BRASS, stroke_width=0.6))
    reg_sector("lower", "A1 lounge low table", (tx_, ty_, 0, CLUB_TABLE_HALF, 0, 360))
    out.append(v.rect(*A1_LOUNGE_LAMP, fill=BRASS, stroke=INK, stroke_width=0.4))
    reg("lower", "A1 lounge floor lamp", *A1_LOUNGE_LAMP)

    # HWA extras: lit cases, shelving, screens, planters, sideboards and folding screens (registered; each display
    # piece and sideboard with a target off its open face); the stair-foot inlay and the trench duct (not registered)
    for r, name, face, fill in ((AGING_CABINET, "aging cabinet", "S", EMBER), (SOJU_FRIDGE, "soju fridge", "S", GLASS),
                                (KIMCHI_FRIDGE, "kimchi fridge", "W", GLASS)):
        out.append(v.rect(*r, fill=fill, opacity="0.75", stroke=BRASS, stroke_width=0.6))
        reg("lower", name, *r)
        target("lower", name, [front_point(r, face)])
    for r, face in zip(HWA_SHELVES, ("N", "S", "E")):
        out.append(v.rect(*r, fill=OAK, stroke=WALNUT, stroke_width=0.5))
        reg("lower", "HWA shelving", *r)
        target("lower", "HWA shelving", [front_point(r, face)])
    for r in HWA_SCREENS:
        out.append(v.rect(*r, fill=WALNUT, stroke=OAK, stroke_width=0.4, stroke_dasharray="1.5 1"))
        reg("lower", "HWA screen", *r)
    for (x, y) in HWA_PLANTERS:
        h = HWA_PLANTER / 2
        out.append(v.rect(x - h, y - h, x + h, y + h, fill=WALNUT, stroke=INK, stroke_width=0.4))
        out.append(v.circle(x, y, HWA_PLANTER * 0.8, fill=PLANT, opacity="0.55"))
        reg("lower", "HWA planter", x - h, y - h, x + h, y + h)
    for r in ROOM_SIDEBOARDS:                   # on a north room's back wall (facing south) or a west room's (east)
        out.append(v.rect(*r, fill=WALNUT, stroke=BRASS, stroke_width=0.5))
        reg("lower", "room sideboard", *r)
        target("lower", "room sideboard", [front_point(r, "S" if r[0] > LOWER_WALL[1] else "E")])
    for r in BYEONGPUNG:
        out.append(v.rect(*r, fill=OAK_LT, stroke=WALNUT, stroke_width=0.5, stroke_dasharray="2 1"))
        reg("lower", "byeongpung", *r)
    out.append(v.rect(*HWA_INLAY, fill=BRASS, fill_opacity="0.15", stroke=BRASS, stroke_width=0.8))
    out.append(v.rect(*HWA_DUCT, fill="none", stroke=FAINT, stroke_width=0.8, stroke_dasharray="3 2"))
    for r in HWA_LOUVRES:
        out.append(v.rect(*r, fill=FAINT, opacity="0.35"))
    for (x, y) in HWA_DOWN_SEATING + HWA_DOWN_WALK:   # hidden ceiling downlights (not registered: overhead)
        out.append(v.circle(x, y, 1.6, fill=LIGHT, opacity="0.35"))
        out.append(v.circle(x, y, 0.6, fill=LIGHT, stroke=BRASS, stroke_width=0.4))
    # --- 5c3: room downlights ---
    for (x, y) in ROOM_DOWNLIGHTS:              # one per private room, drawn as the HWA downlights
        out.append(v.circle(x, y, 1.6, fill=LIGHT, opacity="0.35"))
        out.append(v.circle(x, y, 0.6, fill=LIGHT, stroke=BRASS, stroke_width=0.4))
    # --- end 5c3 ---
    for r in ROOM_COAT_RACKS:                  # inside each room's screen, by its walk-in gap
        out.append(v.rect(*r, fill=WALNUT, stroke=BRASS, stroke_width=0.5))
        out.append(v.circle((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, ROOM_COAT_RACK / 4, fill=BRASS))
        reg("lower", "room coat rack", *r)
    for (x, y) in HWA_CEILING_SERVICES:         # sprinklers, detectors, speakers, diffusers (overhead)
        out.append(v.circle(x, y, 0.5, fill="none", stroke=FAINT, stroke_width=0.4))
    for (x, y, face) in HWA_EXIT_SIGNS:         # hung from the ceiling at the ways out (overhead)
        h = 1.5
        w, d = (h, 0.4) if face in (FACE_N, FACE_S) else (0.4, h)
        out.append(v.rect(x - w, y - d, x + w, y + d, fill="#3a9a5a", stroke=INK, stroke_width=0.4))

    out += stair_plan(v, "lower")
    out += core(v, spawn=False, svc_door="north")
    # staff route: service lift (north door) -> west lane -> along the landing -> bar door
    staff = " L".join(f"{v.X(x):.1f},{v.Y(y):.1f}" for (x, y) in STAFF_ROUTE + ((sum(BAR_DOOR) / 2, BAR_GLASS[3]),))
    out.append(f'<path d="M{staff}" fill="none" stroke="{EMBER}" stroke-width="1.4" stroke-dasharray="5 4"/>')
    target("lower", "staff route (west lane)", [STAFF_ROUTE[len(STAFF_ROUTE) // 2]])
    target("lower", "walk-under lane (west flight)", [WALK_UNDER_LANE[1]], CLEAR_PRIMARY)
    out += columns(v)

    L = lambda *a, **k: out.append(v.text(*a, **k))
    L(AXIS_X, 34, "BAR", size=11, weight=700, spacing=3)
    L(AXIS_X, 30.5, "glass-enclosed", size=7, fill=GLASS, weight=700, spacing=0.8)
    L(AXIS_X, 13.8, "back-lit back-bar", size=7, fill=WALNUT, spacing=0.5)
    L(84, 194.5, "COMMUNAL GRILL COUNTER", size=8.5, weight=700, spacing=1.5)
    L(74, 230, "PRIVATE ROOMS · walnut · glowing sliding screens", size=7.5, weight=700, spacing=0.8)
    L(114, 96, "BAR LOUNGE", size=8.5, weight=700, spacing=1.5)
    L(40, 128, "staff route", size=7, fill=EMBER, rotate=-90, spacing=0.5)
    L(AXIS_X, (SHAFT[1] + SHAFT[3]) / 2, "LIGHT SHAFT BASE", size=7, fill="#7a4e12", weight=700, spacing=0.5,
      rotate=-90, halo=False)
    L(195, 197, "ECLIPSE", size=11, weight=700, fill=CLUB_INK, spacing=3, halo=False)
    L(195, 192.5, "night club · top ⅔ · dimly lit", size=7, fill="#b9a98f", spacing=0.4, halo=False)
    L(195, 172, "DANCE FLOOR", size=9, weight=700, fill=CLUB_INK, spacing=2, halo=False)
    L(195, 167.5, "sunken · 2 steps down", size=7, fill="#e9dcc4", spacing=0.4, halo=False)
    L(231.5, 176, "DJ", size=8, weight=700, fill=CLUB_INK, spacing=1.5, halo=False)
    L(INT_X + 21, 209, "SERVICE BAR", size=6.5, weight=700, fill=CLUB_INK, spacing=1, rotate=-90, halo=False)
    L(189, 114, "VIP · raised ledge", size=7, weight=700, fill=CLUB_INK, spacing=1, halo=False)
    L(156, CLUB_AXIS_Y, "ENTRY", size=7, weight=700, fill=CLUB_INK, spacing=1.5, halo=False)
    L(156, CLUB_AXIS_Y + 11, "coat check", size=6, fill="#b9a98f", spacing=0.3, halo=False)
    L(158, CLUB_AXIS_Y - 9.5, "security", size=6, fill="#b9a98f", spacing=0.3, halo=False)
    L(INT_X - 3.5, CLUB_AXIS_Y, "FLUSH DOOR", size=6.5, weight=700, fill=INK, rotate=-90, spacing=1, halo=False)
    L(195, 163.5, f"−{PIT_DEPTH} · two 1-stud risers", size=6.5, fill="#b9a98f", spacing=0.3, halo=False)
    L(189, 101, f"+{VIP_RISE} · one 1-stud riser at the gap", size=6, fill="#b9a98f", spacing=0.3, halo=False)
    # section mark A-A
    out.append(v.line(-6, sec_y, PLATE + 4, sec_y, stroke=INK, stroke_width=1.2, stroke_dasharray="14 4 2 4"))
    for x in (-6, PLATE + 4):
        out.append(f'<path d="M{v.X(x):.1f},{v.Y(sec_y):.1f} L{v.X(x):.1f},{v.Y(sec_y + 7):.1f}" '
                   f'stroke="{INK}" stroke-width="1.6" marker-end="url(#arr)"/>')
        L(x, sec_y - 4, "A", size=11, weight=800, halo=False)
    L((s0 + s1) / 2, PARTITION_Y + 6, "hidden door", size=6, weight=700, fill=CLUB_INK, spacing=0.5, halo=False)
    L(INT_X + 4.5, sum(UMBRA_DOOR) / 2, "hidden door", size=6, weight=700, fill=CLUB_INK, spacing=0.5,
      rotate=-90, halo=False)
    L(UMBRA_SPINE[1] - CLEAR_PRIMARY / 2, 70, "UMBRA", size=10, weight=700, fill=CLUB_INK, spacing=3, halo=False)
    L(UMBRA_SPINE[1] - CLEAR_PRIMARY / 2, 66.5, "speakeasy", size=7, fill="#b9a98f", spacing=0.4, halo=False)
    return out


# ---------------------------------------------------------------- 03 section A-A
def avatar(v, x, z, sc_fill=INK):
    h = AVATAR_H
    return [v.circle(x, z + h - 0.65, 0.65, fill=sc_fill),
            v.rect(x - 0.8, z + 2.6, x + 0.8, z + h - 1.4, fill=sc_fill),
            v.rect(x - 0.7, z, x - 0.1, z + 2.6, fill=sc_fill),
            v.rect(x + 0.1, z, x + 0.7, z + 2.6, fill=sc_fill)]


def section(v, sec_y):
    out = []
    W = PLATE
    # tower above / below hint
    for z in (Z_DECK_TOP + 4, Z_DECK_TOP + 8):
        out.append(v.line(-4, z, W + 4, z, stroke=FAINT, stroke_width=1))
    for z in (Z_DECK_BOT - 4, Z_DECK_BOT - 8):
        out.append(v.line(-4, z, W + 4, z, stroke=FAINT, stroke_width=1))
    out.append(v.text(W / 2, Z_DECK_TOP + 6, "TOWER FLOORS ABOVE", size=9, fill=FAINT, spacing=2))
    out.append(v.text(W / 2, Z_DECK_BOT - 6, "TOWER FLOORS BELOW", size=9, fill=FAINT, spacing=2))

    # elevation beyond the cut: core face and the grid-2 columns
    out.append(v.rect(CORE[0], Z_LOWER, CORE[2], Z_SOFFIT, fill="#ddd6ca", stroke=FAINT, stroke_width=1))
    out.append(v.rect(AXIS_X - 6, Z_MAIN, AXIS_X + 6, Z_MAIN + 10, fill=DARK_STONE))
    for x in (COL_INSET, PLATE // 2, PLATE - COL_INSET):
        if x == PLATE // 2:
            continue
        out.append(v.rect(x - COL_R, Z_LOWER, x + COL_R, Z_SOFFIT, fill="url(#conc_lt)", stroke=FAINT,
                          stroke_width=1))

    cx = CROSS[0]
    out.append(v.rect(cx - CROSS_SPAN / 2, Z_LOWER, cx + CROSS_SPAN / 2, Z_SOFFIT, fill="url(#conc_lt)",
                      stroke=FAINT, stroke_width=1))
    out.append(v.rect(cx - CROSS_ARM / 2, Z_LOWER, cx + CROSS_ARM / 2, Z_SOFFIT, fill="none", stroke=FAINT,
                      stroke_width=1))

    # lower floor, mechanical
    out.append(v.rect(5, Z_LOWER, INT_X, Z_LOWER_CEIL, fill="#cbc1b2", fill_opacity="0.55"))
    # speakeasy at the cut; the club/speakeasy partition closes the view north, the back-bar is cut
    out.append(v.rect(INT_X, Z_LOWER, W - 5, Z_LOWER_CEIL, fill=SPEAKEASY))
    out.append(v.rect(168, Z_LOWER, 208, Z_LOWER + 9, fill=LIGHT, opacity="0.5"))
    out.append(v.rect(SPEAK_DOOR[0], Z_LOWER, SPEAK_DOOR[1], Z_LOWER + 10, fill="none", stroke=WALNUT,
                      stroke_width=1.2))
    out.append(v.rect(3, Z_LOWER, 5, Z_LOWER_CEIL, fill=POCHE))
    out.append(v.rect(W - 5, Z_LOWER, W - 3, Z_LOWER_CEIL, fill=POCHE))
    out.append(v.rect(INT_X, Z_LOWER, INT_X + 2, Z_LOWER_CEIL, fill=POCHE))
    out.append(v.rect(36, Z_LOWER, 37, Z_LOWER_CEIL, fill=POCHE))

    # mega-decks
    out.append(v.rect(0, Z_DECK_BOT, W, Z_LOWER, fill="url(#deck)", stroke=POCHE, stroke_width=1.5))
    out.append(v.rect(0, Z_SOFFIT, W, Z_DECK_TOP, fill="url(#deck)", stroke=POCHE, stroke_width=1.5))
    for z in ((Z_DECK_BOT + Z_LOWER) / 2, (Z_SOFFIT + Z_DECK_TOP) / 2):
        out.append(v.line(-0.6, z, -0.6, z, stroke=BRASS, stroke_width=2))
    # floor slab between floors, interrupted by the stair void
    out.append(v.rect(0, Z_LOWER_CEIL, VOID[0], Z_MAIN, fill=POCHE))
    out.append(v.rect(VOID[2], Z_LOWER_CEIL, W, Z_MAIN, fill=POCHE))

    # light shaft
    out.append(v.rect(*[SHAFT[0], Z_LOWER, SHAFT[2], Z_SOFFIT], fill=LIGHT, filter="url(#glow)", opacity="0.75"))
    out.append(v.rect(SHAFT[0], Z_LOWER, SHAFT[2], Z_SOFFIT, fill="url(#shaft_v)", stroke="#e0a948", stroke_width=1))

    # stair: west flight cut at its height on sec_y, east flight likewise
    (w0, w1), (e0, e1) = FLIGHT_W
    run = VOID[3] - LANDING_Y
    z_land = Z_LANDING
    zw = z_land + (sec_y - LANDING_Y) / run * (Z_MAIN - z_land)
    ze = z_land - (sec_y - LANDING_Y) / run * (z_land - Z_LOWER)
    out.append(v.rect(w0, zw, w1, Z_MAIN, fill="none", stroke=FAINT, stroke_width=1))
    for z in range(int(zw) + 1, Z_MAIN):
        out.append(v.line(w0, z, w1, z, stroke=FAINT, stroke_width=0.7))
    out.append(v.rect(w0, zw - LANDING_SLAB, w1, zw, fill=POCHE))
    out.append(v.rect(e0, Z_LOWER, e1, ze, fill="none", stroke=FAINT, stroke_width=1))
    for z in range(int(Z_LOWER) + 1, int(ze) + 1):
        out.append(v.line(e0, z, e1, z, stroke=FAINT, stroke_width=0.7))
    out.append(v.rect(e0, ze - LANDING_SLAB, e1, ze, fill=POCHE))
    for x in (VOID[0], VOID[2]):
        out.append(v.line(x, Z_MAIN, x, Z_MAIN + BALUSTRADE_H, stroke=GLASS, stroke_width=2))

    # water channels cut
    for (a, _, c, _) in CHANNELS:
        out.append(v.rect(a, Z_MAIN - CHANNEL_DROP, c, Z_MAIN, fill=PAPER))
        out.append(v.line(a, Z_MAIN - CHANNEL_DROP, c, Z_MAIN - CHANNEL_DROP, stroke=WATER_EDGE, stroke_width=1.6))

    # façade glass + fins, portal glass, soffit slats
    for x, nx in ((GLASS_IN, -1), (PLATE - GLASS_IN, 1)):
        out.append(v.line(x, Z_MAIN, x, Z_SOFFIT, stroke=GLASS, stroke_width=2.4))
        for z in range(Z_LOWER, Z_SOFFIT, 4):
            out.append(v.line(x + nx * 0.4, z, x + nx * 2.8, z + 1.2, stroke="#7d756b", stroke_width=1.4))
    for x in (INT_X, PORTAL_X1):
        out.append(v.line(x, Z_MAIN, x, Z_SOFFIT, stroke=GLASS, stroke_width=2.4))
    for x in range(INT_X + SLAT_PITCH, PORTAL_X1, SLAT_PITCH):
        out.append(v.line(x, Z_SOFFIT - SLAT_DEPTH, x, Z_SOFFIT, stroke=OAK, stroke_width=1.4))
    for x in list(range(4, INT_X, 2)) + list(range(PORTAL_X1 + 2, PLATE - 2, 2)):
        pass

    # rafts + hoods + tables
    hz0, hz1 = HOOD_Z
    top_half = SEAT_PITCH * 3 / 2
    for (a, b, xs) in ((SOUTH_RAFT[0], SOUTH_RAFT[2], SOUTH_TABLE_X), (WING_RAFT[0], WING_RAFT[2], (WING_TABLE_X,))):
        out.append(v.rect(a, Z_RAFT, b, Z_RAFT + RAFT_T, fill=OAK, stroke=WALNUT, stroke_width=0.8))
        for x in xs:
            out.append(v.line(x, Z_MAIN + hz1, x, Z_RAFT, stroke=INK, stroke_width=1))
            out.append(v.rect(x - HOOD_R, Z_MAIN + hz0, x + HOOD_R, Z_MAIN + hz1, fill=BLACK))
            out.append(v.rect(x - HOOD_R, Z_MAIN + hz0, x + HOOD_R, Z_MAIN + hz0 + HOOD_RING_T, fill=BRASS))
            out.append(v.rect(x - top_half, Z_MAIN + TABLE_TOP_Z, x + top_half, Z_MAIN + TABLE_TOP_Z + TABLE_TOP_T,
                              fill="#3d3a37"))
            out.append(v.rect(x - PEDESTAL_W / 2, Z_MAIN, x + PEDESTAL_W / 2, Z_MAIN + TABLE_TOP_Z, fill="#3d3a37"))
    # lounge sofa, portal planting + cabana, lower floor furniture
    for (a, b) in LOUNGE_SOFA_X:
        out.append(v.rect(a, Z_MAIN, b, Z_MAIN + LOUNGE_SOFA_H, fill="#efe7d8", stroke=INK, stroke_width=0.8))
    out.append(v.rect(LOUNGE_TABLE_X[0], Z_MAIN, LOUNGE_TABLE_X[1], Z_MAIN + LOUNGE_TABLE_H, fill=OAK))
    out.append(v.rect(LAWN_RECT[0], Z_MAIN, LAWN_RECT[2], Z_MAIN + LAWN_RISE, fill=LAWN))
    ch = CABANA / 2
    out.append(v.rect(CABANA_X - ch, Z_MAIN, CABANA_X + ch, Z_MAIN + CABANA, fill="none", stroke=OAK, stroke_width=1.8))
    out.append(v.rect(CABANA_X - ch, Z_MAIN + CABANA - CABANA_BAND, CABANA_X + ch, Z_MAIN + CABANA, fill=OAK))
    for tx in (108, 130):                                   # bar-lounge groups cut at y = 76
        out.append(v.rect(tx - 3, Z_LOWER, tx + 3, Z_LOWER + 1.4, fill="#3d3a37"))
        for dx in (-5.5, 5.5):
            out.append(v.rect(tx + dx - 1.3, Z_LOWER, tx + dx + 1.3, Z_LOWER + 1.8, fill=WALNUT))
    pmid = (PLANTER_X[0] + PLANTER_X[1]) / 2
    out.append(v.rect(PLANTER_X[0], Z_MAIN, PLANTER_X[1], Z_MAIN + PLANTER_H, fill=PLANT))
    out.append(v.line(pmid, Z_MAIN + PLANTER_H, pmid, Z_MAIN + 13, stroke="#5a4a3a", stroke_width=1.4))
    out.append(v.circle(pmid, Z_MAIN + 16, 4.5, fill="#86a465", stroke="#4f6b3b", stroke_width=0.8))
    td = TABLE_DEPTH / 2
    out.append(v.rect(TERRACE_X - td, Z_MAIN + TABLE_TOP_Z, TERRACE_X + td, Z_MAIN + TABLE_TOP_Z + TABLE_TOP_T,
                      fill="#3d3a37"))
    out.append(v.rect(TERRACE_X - td, Z_MAIN + VENT_Z, TERRACE_X + td, Z_MAIN + VENT_Z + VENT_T, fill=BLACK))
    out.append(v.rect(137, Z_LOWER, 141, Z_LOWER + 4.5, fill=WALNUT))
    out.append(v.rect(14, Z_LOWER + 3, 26, Z_LOWER + 3.8, fill="#3d3a37"))

    for x, z in ((26, Z_MAIN), (127, Z_MAIN), (150, Z_MAIN), (212, Z_MAIN), (112, Z_LOWER), (102, Z_LOWER)):
        out += avatar(v, x, z)


    # labels + levels
    L = lambda *a, **k: out.append(v.text(*a, **k))
    L(30, Z_MAIN + 34, "MAIN FLOOR", size=10, weight=700, spacing=2)
    L(30, Z_MAIN + 30.5, "48 clear · one volume", size=8, fill=FAINT, spacing=0.5)
    L(172, Z_MAIN + 34, "WIND PORTAL", size=10, weight=700, spacing=2)
    L(172, Z_MAIN + 30.5, "open air", size=8, fill=FAINT, spacing=0.5)
    L(220, Z_MAIN + 34, "EAST WING", size=9, weight=700, spacing=1.5)
    L(118, Z_LOWER + 11, "LOWER FLOOR · 16", size=9, weight=700, spacing=1.5)
    L(188, Z_LOWER + 12.5, "UMBRA · SPEAKEASY", size=9, weight=700, fill=CLUB_INK, spacing=2, halo=False)
    L(188, Z_LOWER + 10.5 - 0.5, "ECLIPSE beyond the wall", size=7, fill="#b9a98f", spacing=0.4, halo=False)
    L(W / 2, (Z_SOFFIT + Z_DECK_TOP) / 2, "MEGA-DECK · structural junction · 12 deep", size=9, weight=700,
      fill="#f3efe7", spacing=1.5, halo=False)
    L(W / 2, (Z_DECK_BOT + Z_LOWER) / 2, "MEGA-DECK · 12 deep", size=9, weight=700, fill="#f3efe7",
      spacing=1.5, halo=False)
    L(AXIS_X, Z_MAIN + 30, "LIGHT SHAFT", size=8, weight=700, rotate=-90, fill="#7a4e12", halo=False)
    L(122, Z_RAFT + 3, f"oak raft +{Z_RAFT} · hoods", size=7.5, fill=WALNUT, spacing=0.5)

    levels = ((Z_DECK_TOP, "+80  deck top"), (Z_SOFFIT, "+68  soffit"), (Z_RAFT, "+44  rafts"),
              (Z_MAIN, "+20  main FFL"), (Z_LOWER_CEIL, "+16  lower ceiling"), (Z_LOWER, "±0  lower FFL"),
              (Z_DECK_BOT, "−12  deck bottom"))
    for z, t in levels:
        out.append(v.line(W + 2, z, W + 8, z, stroke=INK, stroke_width=1))
        out.append(v.poly([(W + 4, z), (W + 3, z + 1.2), (W + 5, z + 1.2)], fill=INK))
        L(W + 9, z, t, size=9, anchor="start", weight=600, spacing=0.3)
    return out


# ---------------------------------------------------------------- legend, notes, sheet
def legend(x, y):
    out = []
    items = [
        ("col", "Mega-column Ø16 · raw board-formed"),
        ("cross", "Cruciform centre column · arms 16"),
        ("poche", "Core walls / cut structure"),
        ("glass", "Glass + kinetic fins"),
        ("raft", f"Oak raft overhead (+{Z_RAFT})"),
        ("grill", "Grill table · 6 seats · hood (pendant)"),
        ("vent", "Terrace grill · horizontal vent"),
        ("water", "Water channel + stone cubes"),
        ("light", "Light shaft (+0 → +68)"),
        ("lawn", "Lawn / planting"),
        ("brass", "Brass accent"),
        ("club", "ECLIPSE night club / UMBRA speakeasy · dim"),
    ]
    out.append(stext(x, y, "LEGEND", 13, weight=700, spacing=3))
    for i, (k, t) in enumerate(items):
        cx = x + (i // 6) * 330
        cy = y + 30 + (i % 6) * 30
        sw = {
            "col": f'<circle cx="{cx + 14}" cy="{cy - 4}" r="11" fill="url(#conc)" stroke="{POCHE}" stroke-width="2"/>',
            "cross": f'<path d="M{cx + 9},{cy - 16} h10 v8 h8 v10 h-8 v8 h-10 v-8 h-8 v-10 h8 z" fill="url(#conc)" stroke="{POCHE}" stroke-width="2"/>',
            "poche": f'<rect x="{cx}" y="{cy - 14}" width="28" height="18" fill="{POCHE}"/>',
            "glass": f'<line x1="{cx}" y1="{cy - 5}" x2="{cx + 28}" y2="{cy - 5}" stroke="{GLASS}" stroke-width="3"/>'
                     + "".join(f'<line x1="{cx + d}" y1="{cy - 5}" x2="{cx + d - 4}" y2="{cy + 3}" stroke="#7d756b" stroke-width="2"/>' for d in (4, 14, 24)),
            "raft": f'<rect x="{cx}" y="{cy - 14}" width="28" height="18" fill="{OAK}" fill-opacity="0.1" stroke="{OAK}" stroke-width="2" stroke-dasharray="6 3"/>',
            "grill": f'<rect x="{cx}" y="{cy - 12}" width="28" height="15" fill="#3d3a37"/><circle cx="{cx + 14}" cy="{cy - 4.5}" r="7" fill="none" stroke="{BLACK}" stroke-width="3"/><circle cx="{cx + 14}" cy="{cy - 4.5}" r="7" fill="none" stroke="{BRASS}" stroke-width="1"/><circle cx="{cx + 14}" cy="{cy - 4.5}" r="3.5" fill="{EMBER}"/>',
            "vent": f'<rect x="{cx + 6}" y="{cy - 16}" width="16" height="24" fill="#3d3a37"/><rect x="{cx + 12.5}" y="{cy - 14}" width="3" height="20" fill="{BLACK}"/>',
            "water": f'<rect x="{cx}" y="{cy - 12}" width="28" height="14" fill="{WATER}" stroke="{WATER_EDGE}"/><rect x="{cx + 10}" y="{cy - 10}" width="8" height="10" fill="{BLACK}"/>',
            "light": f'<rect x="{cx}" y="{cy - 14}" width="28" height="18" fill="{LIGHT}" stroke="#e0a948"/>',
            "lawn": f'<rect x="{cx}" y="{cy - 14}" width="28" height="18" fill="url(#lawn)" stroke="{PLANT}"/>',
            "brass": f'<line x1="{cx}" y1="{cy - 5}" x2="{cx + 28}" y2="{cy - 5}" stroke="{BRASS}" stroke-width="4"/>',
            "club": f'<rect x="{cx}" y="{cy - 14}" width="28" height="18" fill="{CLUB}"/><rect x="{cx + 4}" y="{cy - 10}" width="8" height="8" fill="{LIGHT}" opacity="0.3"/><rect x="{cx + 16}" y="{cy - 4}" width="8" height="6" fill="{LIGHT}" opacity="0.3"/>',
            "mech": f'<rect x="{cx}" y="{cy - 14}" width="28" height="18" fill="url(#mech)" stroke="{FAINT}"/>',
        }[k]
        out.append(sw)
        out.append(stext(cx + 40, cy, t, 12.5, weight=500, spacing=0.3))
    return out


def notes(x, y):
    lines = [
        ("STRUCTURE", f"8 ring mega-columns Ø16 at grid A/B/C × 1/2/3, inset 20 · cruciform centre column at B2 (arms {CROSS_ARM}, span {CROSS_SPAN})"),
        ("", "12-deep mega-decks above and below"),
        ("", "Core 48 × 48 (lifts, fire stair, service lift) · no other columns in the plate"),
        ("HEIGHTS", f"Datum = lower floor ±0 · main floor +{Z_MAIN} (48 clear) · rafts +{Z_RAFT} · soffit +{Z_SOFFIT} · pit −{PIT_DEPTH} · VIP +{VIP_RISE} (1-stud risers)"),
        ("DOORS", "10 high · 14 sliding (portal, wing) · 12 double (core, bar) · 8 (club, service) · 6 (hidden)"),
        ("ARRIVAL", "Spawn lift lobby → hall → monolithic stair on the axis → split water channels → DJ, back to the façade"),
        ("DINING", "Main-floor grill tables seat 6 (12 × 6 stone top, one grill + hood) · lower private rooms seat 4"),
        ("AXIS", "Entrance axis on the core centreline, between grid A and B, so the view runs clear of grid-B columns"),
        ("PORTAL", f"Open-air passage {PORTAL_X1 - INT_X} wide · 14-wide sliding openings in from the hall and on into the wing · open ends: glass balustrade, the updraft past it"),
        ("LOWER", "Glass bar south of the stair (walk under the landing) · communal grill · private rooms (4) · club: 2-stage door → sunken dance pit, DJ at the façade wall (top ⅔) · UMBRA speakeasy (bottom ⅓): hidden doors from the bar lounge and from ECLIPSE"),
        ("CLEARANCE", f"Primary routes ≥ {CLEAR_PRIMARY} · aisles ≥ {CLEAR_AISLE} · furniture and room walls ≥ {CLEAR_COLUMN} from every column · every seat/door reachable (flood-fill)"),
        ("UNITS", f"Studs · avatar-adjusted scale (avatar ≈ {AVATAR_H}) · 4-stud planning grid"),
    ]
    out = [stext(x, y, "KEY DIMENSIONS & DECISIONS", 13, weight=700, spacing=3)]
    for i, (k, t) in enumerate(lines):
        yy = y + 30 + i * 21
        out.append(stext(x, yy, k, 11.5, weight=700, fill=BRASS, spacing=1.5))
        out.append(stext(x + 92, yy, t, 12.5, weight=500, spacing=0.2))
    return out


def north_scale(x, y, sc):
    out = [f'<g transform="translate({x},{y})">',
           '<circle cx="0" cy="0" r="30" fill="none" stroke="#25221f" stroke-width="1.5"/>',
           f'<path d="M0,-26 L9,10 L0,4 L-9,10 z" fill="{INK}"/>',
           stext(0, -38, "N", 16, anchor="middle", weight=800).replace("<text", "<text"),
           '</g>']
    sx, sy = x + 70, y + 8
    for i in range(4):
        out.append(f'<rect x="{sx + i * 10 * sc:.1f}" y="{sy}" width="{10 * sc:.1f}" height="8" '
                   f'fill="{INK if i % 2 == 0 else PAPER}" stroke="{INK}" stroke-width="1"/>')
    for i in range(5):
        out.append(stext(sx + i * 10 * sc, sy + 26, str(i * 10), 11, anchor="middle", weight=600))
    out.append(stext(sx + 40 * sc + 14, sy + 8, "studs (plan 01)", 11, weight=600))
    return out


def build():
    W, H = 2520, 1860
    v1 = View(ox=150, oy=290, sc=4.5)
    v2 = View(ox=1450, oy=250, sc=2.75)
    v3 = View(ox=1450, oy=1000, sc=3.4, top=92)
    body = [f'<rect width="{W}" height="{H}" fill="{PAPER}"/>']
    body.append(f'<rect x="30" y="30" width="{W - 60}" height="{H - 60}" fill="none" stroke="{INK}" stroke-width="2"/>')
    body.append(f'<line x1="30" y1="130" x2="{W - 30}" y2="130" stroke="{INK}" stroke-width="1.2"/>')
    body.append(stext(70, 92, "DALBIT", 38, weight=700, spacing=6))
    body.append(stext(500, 92, "SKY JUNCTION · ~600 m · SEOUL MEGATALL, 2100", 20, weight=500, spacing=3,
                      fill="#5a544d"))
    body.append(stext(W - 70, 78, "STRUCTURAL & SPATIAL PLAN · DESIGN DRAFT C3", 15, anchor="end", weight=700,
                      spacing=2))
    body.append(stext(W - 70, 102, "Quiet future · built-in materials only · studs", 13, anchor="end",
                      fill="#5a544d", spacing=1))

    mp, sec_y = main_plan(v1)
    body += mp
    body.append(stext(150, 1430, "01", 26, weight=700, fill=BRASS))
    body.append(stext(195, 1430, "MAIN FLOOR PLAN  ·  HWA  ·  +20", 18, weight=700, spacing=3))
    body += north_scale(1020, 1424, v1.sc)

    body += lower_plan(v2, sec_y)
    body.append(stext(1450, 940, "02", 22, weight=700, fill=BRASS))
    body.append(stext(1490, 940, "LOWER FLOOR PLAN  ·  HWA · UMBRA · ECLIPSE  ·  ±0", 16, weight=700, spacing=3))

    body += section(v3, sec_y)
    body.append(stext(1450, 1430, "03", 22, weight=700, fill=BRASS))
    body.append(stext(1490, 1430, "SECTION A–A  ·  looking north", 16, weight=700, spacing=3))

    body.append(f'<line x1="30" y1="1480" x2="{W - 30}" y2="1480" stroke="{INK}" stroke-width="1.2"/>')
    body += legend(70, 1525)
    body += notes(800, 1525)

    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">'
           + DEFS + "\n".join(body) + "</svg>")
    return svg, W, H


def rect_gap(a, b):
    dx = max(0, b[0] - a[2], a[0] - b[2])
    dy = max(0, b[1] - a[3], a[1] - b[3])
    return math.hypot(dx, dy)


WALK_STEP = 0.5                             # walkability point grid: every integer and half-stud line, so
                                            # an even-width passage on the 4-stud grid has a point on its axis


def walk_obstacles(level):
    """Everything that blocks walking on a level: rects (x0, y0, x1, y1) and circles (x, y, r)."""
    far = 2 * PLATE
    if level == "main":
        g, p = GLASS_IN, BALUSTRADE_INSET
        rects = [(-far, -far, g, far), (PLATE - g, -far, far, far),
                 (-far, -far, INT_X, g), (INT_X, -far, PORTAL_X1, p), (PORTAL_X1, -far, far, g),
                 (-far, PLATE - g, INT_X, far), (INT_X, PLATE - p, PORTAL_X1, far), (PORTAL_X1, PLATE - g, far, far)]
    else:
        w = LOWER_WALL[1]                   # the solid perimeter wall west of INT_X; east of it UMBRA and ECLIPSE
                                            # run to their tinted glass, registered as solid (TINTED_GLASS)
        rects = [(-far, -far, w, far), (-far, -far, INT_X, w), (-far, PLATE - w, INT_X, far)]
    a, b = CROSS_ARM / 2, CROSS_SPAN / 2
    cx, cy = CROSS
    rects += [(cx - a, cy - b, cx + a, cy + b), (cx - b, cy - a, cx + b, cy + a)]
    rects += [(x0, y0, x1, y1) for (lv, name, kind, x0, y0, x1, y1) in OBST
              if lv == level and kind not in ("room", "raised")]   # a raised floor is one riser: walked onto
    circles = [(x, y, COL_R) for (x, y) in COLS]
    if level == "lower":
        circles += [(x, y, CLUB_COL_RING_R) for (x, y) in CLUB_COL_RINGS]   # the drink-ledge rings, solid
    sectors = [sec for (lv, name, kind, sec) in SECTORS if lv == level and kind not in ("room", "raised")]
    return rects, circles, sectors


def walk_report():
    """Flood-fill each floor from its arrival point over a WALK_STEP point grid. A point is walkable at a
    width when its exact (Euclidean) distance to every obstacle is at least half that width, so a 5.0
    gap fails at 6. Every registered target must be reached at its required width."""
    starts = {"main": ARRIVAL_MAIN, "lower": ARRIVAL_LOWER}
    n = int(PLATE / WALK_STEP)
    reach_max = max(t[3] for t in TARGETS) / 2
    bucket = 8
    bad_total = 0
    for level, start in starts.items():
        rects, circles, sectors = walk_obstacles(level)
        grid = {}
        for k, (x0, y0, x1, y1) in enumerate(rects):
            for i in range(max(0, int((x0 - reach_max) // bucket)), min(PLATE // bucket, int((x1 + reach_max) // bucket)) + 1):
                for j in range(max(0, int((y0 - reach_max) // bucket)), min(PLATE // bucket, int((y1 + reach_max) // bucket)) + 1):
                    grid.setdefault((i, j), ([], [], []))[0].append((x0, y0, x1, y1))
        for (x, y, r) in circles:
            for i in range(int((x - r - reach_max) // bucket), int((x + r + reach_max) // bucket) + 1):
                for j in range(int((y - r - reach_max) // bucket), int((y + r + reach_max) // bucket) + 1):
                    grid.setdefault((i, j), ([], [], []))[1].append((x, y, r))
        for sec in sectors:
            x, y, r = sec[0], sec[1], sec[3]
            for i in range(int((x - r - reach_max) // bucket), int((x + r + reach_max) // bucket) + 1):
                for j in range(int((y - r - reach_max) // bucket), int((y + r + reach_max) // bucket) + 1):
                    grid.setdefault((i, j), ([], [], []))[2].append(sec)
        cache = {}

        def clearance(i, j):
            if (i, j) in cache:
                return cache[(i, j)]
            x, y = i * WALK_STEP, j * WALK_STEP
            rs, cs, ss = grid.get((int(x // bucket), int(y // bucket)), ((), (), ()))
            c = reach_max
            for (x0, y0, x1, y1) in rs:
                dx, dy = max(x0 - x, 0, x - x1), max(y0 - y, 0, y - y1)
                c = min(c, math.hypot(dx, dy))
            for (cx_, cy_, r) in cs:
                c = min(c, max(0.0, math.hypot(x - cx_, y - cy_) - r))
            for sec in ss:
                c = min(c, sector_dist(x, y, sec))
            cache[(i, j)] = c
            return c

        def snap(pt):
            return round(pt[0] / WALK_STEP), round(pt[1] / WALK_STEP)

        def flood(width):
            need = width / 2 - 1e-6
            s0 = snap(start)
            seen = {s0} if clearance(*s0) >= need else set()
            stack = list(seen)
            while stack:
                i, j = stack.pop()
                for ii, jj in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                    if 0 <= ii <= n and 0 <= jj <= n and (ii, jj) not in seen and clearance(ii, jj) >= need:
                        seen.add((ii, jj))
                        stack.append((ii, jj))
            return seen

        mine = [t for t in TARGETS if t[0] == level]
        reach = {w: flood(w) for w in {t[3] for t in mine}}
        def reached(pt, width):
            # any of the grid points around pt
            i, j = pt[0] / WALK_STEP, pt[1] / WALK_STEP
            return any((ii, jj) in reach[width] for ii in {math.floor(i), math.ceil(i)}
                       for jj in {math.floor(j), math.ceil(j)})

        bad = [t for t in mine if not any(reached(pt, t[3]) for pt in t[2])]
        bad_total += len(bad)
        print(f"walkability {level}: {len(mine)} targets from {start}, {len(bad)} unreachable")
        for (_, name, pts, width) in bad:
            print(f"  UNREACHABLE at width {width}: {name} {pts}")
    return bad_total


def clearance_report():
    names = {x: "ABC"[i] for i, x in enumerate(RING)}
    rows = {y: str(i + 1) for i, y in enumerate(RING)}
    a, b = CROSS_ARM / 2, CROSS_SPAN / 2
    cx, cy = CROSS
    arms = [(cx - a, cy - b, cx + a, cy + b), (cx - b, cy - a, cx + b, cy + a)]
    sr = STAND_TOP / 2 + STAND_REACH
    gaps = []
    for (level, name, kind, x0, y0, x1, y1) in OBST:
        if kind == "solid":
            continue                      # walls, glass and water are not subject to the furniture rule
        r = (x0, y0, x1, y1)
        for (px, py) in COLS:
            inside = x0 <= px - COL_R and px + COL_R <= x1 and y0 <= py - COL_R and py + COL_R <= y1
            if kind == "room" and inside:
                g = min(px - COL_R - x0, x1 - px - COL_R, py - COL_R - y0, y1 - py - COL_R)
            else:
                g = math.hypot(max(0, x0 - px, px - x1), max(0, y0 - py, py - y1)) - COL_R
            gaps.append((g, level, name, f"column {names[px]}{rows[py]}"))
        g = min(rect_gap(r, arm) for arm in arms)
        gaps.append((g, level, name, "centre column B2"))
    for (level, name, kind, sec) in SECTORS:   # round footprints, measured as their real shape
        if kind == "solid":
            continue                      # as the solid rects: not subject to the furniture rule
        for (px, py) in COLS:
            gaps.append((sector_dist(px, py, sec) - COL_R, level, name, f"column {names[px]}{rows[py]}"))
        gaps.append((min(sector_rect_gap(sec, arm) for arm in arms), level, name, "centre column B2"))
    stools = (SERVICE_BAR[0], SERVICE_BAR[1], SERVICE_FRONT + BAR_STOOL_SET + STOOL_HALF, SERVICE_BAR[3])   # the
                                            # service bar and its stools, as registered
    pit_boxes = [ledge_box(*seg, pit_ledge_face(seg)) for seg in PIT_LEDGES]
    wall_boxes = [ledge_box(*l) for l in CLUB_WALL_LEDGES]
    tops = [hightop_box(t) for t in CLUB_HIGHTOPS] + [standing_box(t) for t in CLUB_STANDING_TOPS]
    cocktails = [(x - CLUB_COCKTAIL_R, y - CLUB_COCKTAIL_R, x + CLUB_COCKTAIL_R, y + CLUB_COCKTAIL_R)
                 for run in CLUB_BANQUETTE_TABLES for (x, y) in run]
    sofas = [s_[:4] for s_ in CLUB_SOFAS]
    gap_x = (CLUB_SOFA_GROUPS[0][0] + CLUB_SOFA_GROUPS[1][0]) / 2
    rings = []                              # furniture to ECLIPSE's column drink rings, for the people standing there
    for (level, name, kind, x0, y0, x1, y1) in OBST:
        if level == "lower" and kind == "item":
            for (px, py) in CLUB_COL_RINGS:
                g = math.hypot(max(0, x0 - px, px - x1), max(0, y0 - py, py - y1)) - CLUB_COL_RING_R
                rings.append((g, name, f"ring {names[px]}{rows[py]}"))
    for (level, name, kind, sec) in SECTORS:
        if level == "lower" and kind == "item":
            for (px, py) in CLUB_COL_RINGS:
                rings.append((sector_dist(px, py, sec) - CLUB_COL_RING_R, name, f"ring {names[px]}{rows[py]}"))
    west_cubes = max(c[2] for c in channel_cubes(CHANNELS[0]))      # inner (hall-facing) cube faces
    east_cubes = min(c[0] for c in channel_cubes(CHANNELS[1]))
    walk = [
        ("core ↔ centre column", CROSS[0] - b - CORE[2], CLEAR_PRIMARY),
        ("west channel cubes ↔ stair void", VOID[0] - west_cubes, CLEAR_PRIMARY),
        ("stair void ↔ east channel cubes", east_cubes - VOID[2], CLEAR_PRIMARY),
        ("core door ↔ stair void (landing)", CORE[1] - VOID[3], CLEAR_PRIMARY),
        ("kitchen ↔ core (service lift)", CORE[0] - KITCHEN[2], CLEAR_AISLE),
        ("west channel cubes ↔ standing tables", STAND_X[0] - sr - west_cubes, CLEAR_PRIMARY),
        ("standing tables ↔ east channel cubes", east_cubes - STAND_X[1] - sr, CLEAR_PRIMARY),
        ("standing tables (axis lane)", STAND_X[1] - STAND_X[0] - 2 * sr, CLEAR_PRIMARY),
        ("standing tables ↔ stair void", VOID[1] - max(STAND_Y) - sr, CLEAR_PRIMARY),
        ("kitchen west aisle", KITCHEN_ISLAND[0] - KITCHEN_WEST[2], CLEAR_AISLE),
        ("kitchen east aisle", KITCHEN[2] - ROOM_WALL - KITCHEN_ISLAND[2], CLEAR_AISLE),
        ("kitchen: butcher display ↔ island", KITCHEN_ISLAND[1] - BUTCHER[3], CLEAR_AISLE),
        ("kitchen: island ↔ pass", KITCHEN_PASS[1] - KITCHEN_ISLAND[3], CLEAR_AISLE),
        ("centre column ↔ portal glass", INT_X - (CROSS[0] + b), CLEAR_AISLE),
        ("glass bar ↔ west private rooms", BAR_GLASS[0] - WEST_ROOM_X, CLEAR_AISLE),
        ("stair void ↔ bar glass (walkway)", VOID[1] - BAR_GLASS[3], CLEAR_PRIMARY),
        ("bar door ↔ bar stools (inside)", BAR_GLASS[3] - 27.1, CLEAR_PRIMARY),
        ("club inner door ↔ dance pit", DANCE[0] - VESTIBULE[2], CLEAR_PRIMARY),
        ("dance floor ↔ DJ booth", DJ_CLUB[0] - DANCE[2], CLEAR_AISLE),
        ("VIP rail ↔ dance pit", DANCE[1] - VIP_RAIL_Y - VIP_RAIL_T, CLEAR_AISLE),
        ("service bar stools ↔ dance pit", DANCE[0] - stools[2], CLEAR_PRIMARY),
        ("club inner door ↔ pit ledges", min(rect_gap(VESTIBULE, b) for b in pit_boxes), CLEAR_PRIMARY),
        ("service bar stools ↔ pit ledges", min(rect_gap(stools, b) for b in pit_boxes), CLEAR_PRIMARY),
        ("service bar stools ↔ high-tops", min(rect_gap(stools, b) for b in tops), CLEAR_PRIMARY),
        ("high-tops ↔ pit ledges", min(rect_gap(a, b) for a in tops for b in pit_boxes), CLEAR_AISLE),
        ("high-tops ↔ wall ledges", min(rect_gap(a, b) for a in tops for b in wall_boxes), CLEAR_AISLE),
        ("banquette tables ↔ high-tops", min(rect_gap(a, b) for a in cocktails for b in tops), CLEAR_AISLE),
        ("standing tops apart", min(rect_gap(a, b) for a in tops[-len(CLUB_STANDING_TOPS):]
                                    for b in tops[-len(CLUB_STANDING_TOPS):] if a != b), CLEAR_AISLE),
        ("high-tops ↔ sunken lounge sofas", min(rect_gap(a, b) for a in tops for b in sofas), CLEAR_AISLE),
        ("sunken lounge: step opening", min(rect_gap(a, b) for a in sofas for b in sofas
                                            if a[0] < gap_x < b[0]), CLEAR_AISLE),
        ("service bar end ↔ sunken lounge", min(rect_gap(stools, b) for b in sofas), CLEAR_AISLE),
        ("alcove table ↔ service bar", min(rect_gap(a, stools) for a in cocktails), CLEAR_AISLE),
        ("VIP rail stools ↔ booths", VIP_RAIL_STOOL_Y - STOOL_HALF - (VIP_BOOTH_Y + BOOTH), CLEAR_AISLE),
        ("host stand ↔ VIP gap (opening left)", VIP_HOST_STAND[0] - VIP_GAP[0], CLEAR_AISLE),
        ("VIP dance inlay ↔ booths", CLUB_VIP_DANCE[1] - (VIP_BOOTH_Y + BOOTH), CLEAR_AISLE),
        ("VIP dance inlay ↔ rail stools", VIP_RAIL_STOOL_Y - STOOL_HALF - CLUB_VIP_DANCE[3], CLEAR_AISLE),
        ("VIP rail (west) ↔ dance inlay (way to the restroom door)", CLUB_VIP_DANCE[0] - VIP_LEDGE[0],
         CLEAR_AISLE),
        ("VIP dance inlay ↔ VIP rail (east)", VIP_LEDGE[2] - CLUB_VIP_DANCE[2], CLEAR_AISLE),
    ]
    bad = [gp for gp in gaps if gp[0] < CLEAR_COLUMN - 1e-6]
    print(f"column clearance (min {CLEAR_COLUMN}): {len(gaps)} pairs checked, {len(bad)} below minimum")
    for g, level, name, col in sorted(gaps)[:6]:
        print(f"  tightest  {g:5.1f}  {level:5}  {name} ↔ {col}")
    for g, level, name, col in bad:
        print(f"  VIOLATION {g:5.1f}  {level:5}  {name} ↔ {col}")
    bad_rings = [r for r in rings if r[0] < CLEAR_AISLE - 1e-6]
    print(f"column drink rings (min {CLEAR_AISLE}): {len(rings)} pairs checked, {len(bad_rings)} below minimum")
    for g, name, ring in sorted(rings)[:3]:
        print(f"  tightest  {g:5.1f}  lower  {name} ↔ {ring}")
    for g, name, ring in bad_rings:
        print(f"  VIOLATION {g:5.1f}  lower  {name} ↔ {ring}")
    for label, g, need in walk:
        print(f"  {'ok ' if g >= need else 'LOW'} {g:5.1f} (need {need:2})  {label}")


corona_clear = 2                            # in plan, the corona's line stays at least this far from every halo
                                            # cable and line-array point: past an array's cable pair and ceiling
                                            # plates and a halo cable's ceiling cup, so nothing on the ceiling
                                            # meets the ring (a check margin only: not exported, Build never reads it)


def oval_gap(o, x, y, samples=3600):
    """Plan distance from (x, y) to oval o's line, sampled every tenth of a degree."""
    return min(math.dist((x, y), halo_point(o, 360 * i / samples)) for i in range(samples))


def corona_report():
    """The corona clears every halo cable and line-array point in plan by corona_clear."""
    pts = [(f"outer halo cable {d:g}", halo_point(HALO_OUTER, d)) for d in HALO_OUTER_CABLES]
    pts += [(f"inner halo cable {d:g}", halo_point(HALO_INNER, d)) for d in HALO_INNER_CABLES]
    pts += [(f"line array {i + 1}", q) for i, q in enumerate(CLUB_ARRAYS)]
    gaps = sorted((oval_gap(CORONA, *q), name) for name, q in pts)
    bad = [g for g in gaps if g[0] < corona_clear - 1e-6]
    print(f"corona clearance (min {corona_clear}): {len(gaps)} rig points checked, {len(bad)} below minimum")
    for g, name in gaps[:3]:
        print(f"  tightest  {g:5.2f}  {name}")
    for g, name in bad:
        print(f"  VIOLATION {g:5.2f}  {name}")


def umbra_spine_report():
    """UMBRA's spine (UMBRA_SPINE, binding at CLEAR_PRIMARY): the least clear width, at every WALK_STEP from the
    parked bar-lounge bookcase leaf to a door's width short of the partition (the speak door's swing), between the
    west wall or the pieces against it and the nearest registered piece east of them."""
    w = INT_X + INT_WALL
    lo, hi = UMBRA_DOOR_LEAF[3], PARTITION_Y - (SPEAK_DOOR[1] - SPEAK_DOOR[0])
    boxes = [(x0, y0, x1, y1, name) for (lv, name, kind, x0, y0, x1, y1) in OBST
             if lv == "lower" and x0 >= w - 1e-6 and y0 < hi and y1 > lo]
    worst = None
    for k in range(int((hi - lo) / WALK_STEP) + 1):
        y = lo + k * WALK_STEP
        here = [b for b in boxes if b[1] < y < b[3]]
        wall = [b for b in here if b[0] <= w + 1e-6]
        left = max([w] + [b[2] for b in wall])
        east = [b for b in here if b[0] > left]
        right = min(east, key=lambda b: b[0]) if east else None
        gap = (right[0] if right else PLATE - GLASS_IN) - left
        if worst is None or gap < worst[0]:
            worst = (gap, y, max(wall, key=lambda b: b[2])[4] if wall else "west wall",
                     right[4] if right else "glass")
    gap, y, a, b = worst
    print(f"UMBRA spine (min {CLEAR_PRIMARY}): {'ok ' if gap >= CLEAR_PRIMARY - 1e-6 else 'LOW'} {gap:5.2f} at y {y}"
          f" ({a} ↔ {b})")
    return 0 if gap >= CLEAR_PRIMARY - 1e-6 else 1


def overhead_report():
    """HWA lower's overhead pieces (exit signs, ceiling services, room downlights) clear every downlight, hood rod and
    the duct by HWA_CEILING_CLEAR in plan; the services and room downlights also clear the walls and columns (the
    services are placed so)."""
    gaps = []
    for (x, y, _) in HWA_EXIT_SIGNS:
        gaps.append((overhead_gap(x, y, tuple(HWA_DOWN_SEATING) + tuple(HWA_DOWN_WALK) + HWA_HOOD_RODS +
                                  ROOM_DOWNLIGHTS, [HWA_DUCT], []), f"exit sign ({x:g}, {y:g})"))
    for (x, y) in HWA_CEILING_SERVICES:
        gaps.append((overhead_gap(x, y, _overhead, *_walls), f"ceiling service ({x:g}, {y:g})"))
    # --- 5c3: room downlights ---
    # each room downlight clears every hood rod, every other overhead piece, the walls and the columns
    for (x, y) in ROOM_DOWNLIGHTS:
        gaps.append((overhead_gap(x, y, tuple(q for q in _overhead if q != (x, y)), *_walls),
                     f"room downlight ({x:g}, {y:g})"))
    # --- end 5c3 ---
    gaps.sort()
    bad = [g for g in gaps if g[0] < HWA_CEILING_CLEAR - 1e-6]
    print(f"HWA overhead clearance (min {HWA_CEILING_CLEAR:g}): {len(gaps)} pieces checked, {len(bad)} below minimum")
    for g, name in gaps[:3]:
        print(f"  tightest  {g:5.2f}  {name}")
    for g, name in bad:
        print(f"  VIOLATION {g:5.2f}  {name}")
    return len(bad)




# --- 5c3: restrooms ---
# One restroom pair per floor (brief 08 section 2 item 9) in floor space outside the core: the lifts stay lifts.
# Each pair is a stone block of two rooms with doors on a route; the lift lobby's floor pieces (catalogue J2) are
# drawn and checked too. Main floor: the block takes the south-west lounge's north group, against the west glass;
# the lounge keeps its south group and the tree. Lower floor: the pair takes the west private room 5c2 leaves
# unfurnished (WEST_RESTROOM_ROOM), doors on its front.

RR_DOOR = CLEAR_AISLE                       # restroom door width: an aisle's width, so each room is reached at it
RR_STALL_D = 5                              # stall depth: a WC and an inward-swinging door with an R15 standing
                                            # inside (AVATAR_H tall, about 2 across)
RR_STALL_W = 4.5                            # stall width at least (a stall door of 3 plus its jambs)
RR_STALLS_MAX = 3                           # stalls per room at most
RR_VANITY_D = 2                             # stone vanity counter off its wall: a basin's depth
RR_BASIN_PITCH = 3                          # one stone basin per 3 of vanity
RR_WALL = ROOM_WALL                         # the restroom block's walls
LOBBY_BENCH_D = 1.6                         # lift lobby bench depth off the side wall: a seat and a thin back
LOBBY_CONSOLE_D = 1.5                       # lift lobby console table depth off the back wall
LOBBY_PLANTER = 2                           # lift lobby planter, square
LOBBY_VITRINE_D = 2                         # the main lobby's vitrine (6c-design decision 27): its depth off the east
                                            # wall in the north-east corner, as deep as the planter square it takes
                                            # the place of, so no face comes nearer the riders' spots

_RR_COL_N = RING[1] - COL_R - CLEAR_COLUMN  # a block's north face: CLEAR_COLUMN south of column A2
RR_BLOCK_MAIN = (GLASS_IN, LOUNGE_TREE[1] + LOUNGE_PLINTH / 2 + CLEAR_AISLE, LOUNGE_SOFA_X[1][1], _RR_COL_N)
                                            # against the west glass, an aisle north of the tree's plinth, as wide as
                                            # the lounge (its east face keeps the lane along the water), to A2's 6
LOUNGE_Y = LOUNGE_Y[:1]                     # the lounge keeps its south group
RR_LOWER_ROOM = WEST_ROOMS[WEST_RESTROOM_ROOM]   # (y0, y1): the west room 5c2 leaves unfurnished for the pair
RR_BLOCK_LOWER = (LOWER_WALL[1], RR_LOWER_ROOM[0], WEST_ROOM_X, RR_LOWER_ROOM[1])   # the west room's whole footprint


def _rr_rooms(level):
    """The pair on a level: [(name, interior rect, door (a0, a1) along y in the east wall)]. The block is split
    north-south into two rooms; each door is on the block's east face at the shared wall's side, on whole studs
    (the walk grid has a point on a 6-wide door's axis)."""
    x0, y0, x1, y1 = RR_BLOCK_MAIN if level == "main" else RR_BLOCK_LOWER
    t = RR_WALL
    ym = (y0 + y1) / 2
    ix0 = x0 + (t if level == "main" else 0)   # the lower block's west wall is the perimeter wall
    s = (ix0, y0 + t, x1 - t, ym - t / 2)
    n = (ix0, ym + t / 2, x1 - t, y1 - t)
    sa, na = math.floor(s[3] - RR_DOOR), math.ceil(n[1])
    return [("restroom S", s, (sa, sa + RR_DOOR)), ("restroom N", n, (na, na + RR_DOOR))]
def _rr_fit(room, door):
    """(stalls [rect], vanity rect, aisle target, aisle width): stalls along the west wall facing east, the aisle
    in front of them, the vanity on the east wall beside the door with the backlit mirror over it."""
    x0, y0, x1, y1 = room
    n = min(RR_STALLS_MAX, int((y1 - y0) // RR_STALL_W))
    sw = (y1 - y0) / n
    stalls = [(x0, y0 + i * sw, x0 + RR_STALL_D, y0 + (i + 1) * sw) for i in range(n)]
    if door[0] - y0 > y1 - door[1]:         # the door at the room's north end: the vanity south of it
        vanity = (x1 - RR_VANITY_D, y0, x1, door[0])
    else:
        vanity = (x1 - RR_VANITY_D, door[1], x1, y1)
    aisle = (x0 + RR_STALL_D + CLEAR_AISLE / 2, (y0 + y1) / 2)
    return stalls, vanity, aisle, vanity[0] - (x0 + RR_STALL_D)


def _lobby_pieces(level):
    """The lift lobby's floor pieces on a level: (name, rect, approach face or None)."""
    lx0, ly0, lx1, ly1 = LOBBY
    west, _ = lift_shafts()
    jamb = (LIFT_SIZE - LIFT_DOOR) / 2
    a0, a1 = west[-2][3] - jamb, west[-1][1] + jamb        # the bank's last pier (between its middle and north
                                                           # doors), clear of the call panel on its first
    mid, bl = (a0 + a1) / 2, (a1 - a0) - 1                 # half a stud of wall either side
    out = [("lobby bench", (lx0, mid - bl / 2, lx0 + LOBBY_BENCH_D, mid + bl / 2), "E"),
           ("lobby bench", (lx1 - LOBBY_BENCH_D, mid - bl / 2, lx1, mid + bl / 2), "W")]
    fw = FIRE_DOOR_MAIN[1] - FIRE_DOOR_MAIN[0]
    c0, c1 = (lx0 + 1, FIRE_DOOR_MAIN[0] - 1) if level == "main" else (AXIS_X - fw / 2, AXIS_X + fw / 2)
    out.append(("lobby console", (c0, ly1 - LOBBY_CONSOLE_D, c1, ly1), "S"))
    p = LOBBY_PLANTER
    if level == "main":
        # the vitrine in the north-east corner: on the east wall from the north door's pier (half a stud of wall
        # past its jamb, as the benches) to the back wall, at the far end from the call panels and off the axis
        out.append(("lobby vitrine", (lx1 - LOBBY_VITRINE_D, west[-1][1] + jamb + LIFT_DOOR + 0.5, lx1, ly1), None))
    else:
        out.append(("lobby planter", (lx1 - p, ly1 - p, lx1, ly1), None))
        out.append(("lobby planter", (lx0, ly1 - p, lx0 + p, ly1), None))
    return out


def _lobby_vitrine_spot(r):
    """Where a shopper stands at the lobby vitrine (r): an aisle's half off its open face and off the back wall."""
    return (r[0] - CLEAR_AISLE / 2, LOBBY[3] - CLEAR_AISLE / 2)


def _rr_register(level):
    x0, y0, x1, y1 = RR_BLOCK_MAIN if level == "main" else RR_BLOCK_LOWER
    t = RR_WALL
    rooms = _rr_rooms(level)
    ym = (y0 + y1) / 2
    if level == "main":
        reg(level, "restroom wall", x0, y0, x0 + t, y1, kind="solid")
    for r in ((x0, y0, x1, y0 + t), (x0, ym - t / 2, x1, ym + t / 2), (x0, y1 - t, x1, y1)):
        reg(level, "restroom wall", *r, kind="solid")
    wall_with_openings(level, x1 - t, y0, x1, y1, [d for (_, _, d) in rooms], horizontal=False)
    for (name, room, door) in rooms:
        stalls, vanity, aisle, _ = _rr_fit(room, door)
        reg(level, name + " stalls", stalls[0][0], stalls[0][1], stalls[-1][2], stalls[-1][3])
        reg(level, name + " vanity", *vanity)
        target(level, name + " (aisle)", [aisle])
        target(level, name + " (vanity)", [front_point(vanity, "W")])
    if level == "main":                     # the lane along the water stays a primary route beside the block
        target(level, "lounge lane (restroom block)", [((x1 + CHANNEL_CUBES[0][0]) / 2, min(ym, CHANNELS[0][3]))],
               CLEAR_PRIMARY)
    for (name, r, f) in _lobby_pieces(level):
        reg(level, name, *r)
        if f:
            target(level, name, [front_point(r, f)])
        if name == "lobby vitrine":
            target(level, name, [_lobby_vitrine_spot(r)])


def _rr_draw(v, level):
    out = []
    x0, y0, x1, y1 = RR_BLOCK_MAIN if level == "main" else RR_BLOCK_LOWER
    lw = max(0.5, v.sc * 0.14)
    out.append(v.rect(x0, y0, x1, y1, fill=POCHE))
    for (name, room, door) in _rr_rooms(level):
        out.append(v.rect(*room, fill="#e6e1d8"))
        out.append(v.rect(x1 - RR_WALL - 0.2, door[0], x1 + 0.2, door[1], fill="#e6e1d8"))
        out.append(v.line(x1, door[0], x1, door[1], stroke=WALNUT, stroke_width=lw * 3))
        stalls, vanity, aisle, _ = _rr_fit(room, door)
        for (sx0, sy0, sx1, sy1) in stalls:
            out.append(v.rect(sx0, sy0, sx1, sy1, fill="#d3cbbd", stroke=INK, stroke_width=0.6))
            out.append(v.circle((sx0 + sx1) / 2 - 0.6, (sy0 + sy1) / 2, 0.9, fill=PAPER, stroke=INK, stroke_width=0.5))
            out.append(v.line(sx1, (sy0 + sy1) / 2 - 1.5, sx1, (sy0 + sy1) / 2 + 1.5, stroke=WALNUT,
                              stroke_width=lw * 3))
        out.append(v.rect(*vanity, fill=DARK_STONE, stroke=INK, stroke_width=0.6))
        vx0, vy0, vx1, vy1 = vanity
        nb = max(1, int((vy1 - vy0) // RR_BASIN_PITCH))
        for i in range(nb):
            out.append(v.circle((vx0 + vx1) / 2, vy0 + (i + 0.5) * (vy1 - vy0) / nb, 0.6, fill="#cfc8bc"))
        out.append(v.line(vx1, vy0, vx1, vy1, stroke=LIGHT, stroke_width=lw * 4))   # the backlit mirror
        out.append(v.text(aisle[0] + 1, aisle[1], "WC", size=max(6, v.sc * 1.6), fill=INK, weight=700, halo=False))
    for (name, r, f) in _lobby_pieces(level):
        fill = {"lobby bench": WALNUT, "lobby console": DARK_STONE, "lobby planter": PLANT, "lobby vitrine": LIGHT}[name]
        out.append(v.rect(*r, fill=fill, stroke=BRASS, stroke_width=0.5))
    return out


_main_plan_orig, _lower_plan_orig, _clearance_orig = main_plan, lower_plan, clearance_report


def main_plan(v):
    out, sec_y = _main_plan_orig(v)
    _rr_register("main")
    return out + _rr_draw(v, "main"), sec_y


def lower_plan(v, sec_y):
    out = _lower_plan_orig(v, sec_y)
    _rr_register("lower")
    return out + _rr_draw(v, "lower")


def clearance_report():
    _clearance_orig()
    print("restrooms:")
    for level in ("main", "lower"):
        b = RR_BLOCK_MAIN if level == "main" else RR_BLOCK_LOWER
        print(f"  {level:5s} block x {b[0]}-{b[2]}, y {b[1]}-{b[3]} ({b[2] - b[0]:.1f} x {b[3] - b[1]:.1f})")
        for (name, room, door) in _rr_rooms(level):
            stalls, vanity, aisle, a = _rr_fit(room, door)
            rx0, ry0, rx1, ry1 = room
            st = "  ".join(f"{s[2] - s[0]:.2f}x{s[3] - s[1]:.2f}" for s in stalls)
            vl = vanity[3] - vanity[1]
            print(f"  {'ok ' if a >= CLEAR_AISLE - 1e-6 else 'LOW'} {level:5s} {name}: room {rx1 - rx0:.2f} x "
                  f"{ry1 - ry0:.2f}, aisle {a:.2f} (need {CLEAR_AISLE}), door {door[1] - door[0]:.0f} at y "
                  f"{door[0]}-{door[1]}, {len(stalls)} stalls {st}, vanity {vl:.1f} long "
                  f"({max(1, int(vl // RR_BASIN_PITCH))} basins)")
    b = RR_BLOCK_MAIN
    cubes = CHANNEL_CUBES[0][0]
    rows = [("main", "restroom block ↔ west channel cubes (lane)", cubes - b[2], CLEAR_PRIMARY),
            ("main", "restroom block ↔ column A2", RING[1] - COL_R - b[3], CLEAR_COLUMN),
            ("main", "restroom block ↔ nearest lounge piece",
             b[1] - (LOUNGE_TREE[1] + LOUNGE_PLINTH / 2), CLEAR_AISLE)]
    for (lv, n, gap, need) in rows:
        print(f"  {'ok ' if gap >= need - 1e-6 else 'LOW'} {lv:5s} {gap:5.2f} (need {need:2d})  {n}")
    for level in ("main", "lower"):
        ps = _lobby_pieces(level)
        benches = [r for (n, r, f) in ps if n == "lobby bench"]
        gap = benches[1][0] - benches[0][2]
        print(f"  {'ok ' if gap >= CLEAR_PRIMARY - 1e-6 else 'LOW'} {level:5s} {gap:5.2f} (need {CLEAR_PRIMARY})  "
              f"lift lobby between the benches")
    _vitrine_report()


def _vitrine_report():
    """The main lobby's vitrine: off the north door's jamb, out of the core door's span (the middle walking line),
    its prompt (the open face's middle) at least a call prompt's reach (Kit.Lifts.CallDistance) from both banks'
    call panels (Kit.Lifts.CallPanel: on each lift wall between its first two doors), so the lift call keeps its key."""
    import re
    from pathlib import Path
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "studio" / "gates"))
    from kit_source import kit_text
    kit = kit_text()
    reach = float(re.search(r"^\tCallDistance = (-?[\d.]+),", kit, re.M).group(1))
    r = [r for (n, r, f) in _lobby_pieces("main") if n == "lobby vitrine"][0]
    west, _ = lift_shafts()
    jamb = (LIFT_SIZE - LIFT_DOOR) / 2
    panel_y = (west[0][3] - jamb + west[1][1] + jamb) / 2
    prompt = (r[0], (r[1] + r[3]) / 2)
    calls = [math.dist(prompt, (x, panel_y)) for x in (LOBBY[0], LOBBY[2])]
    rows = [(r[1] - (west[-1][1] + jamb + LIFT_DOOR), 0, "lobby vitrine off the north lift door's jamb"),
            (r[0] - CORE_DOOR[1], 0, "lobby vitrine east of the core door's span (the middle walking line)"),
            (min(calls), reach, f"lobby vitrine's prompt {prompt} to the nearest call panel (y {panel_y})")]
    print(f"  lobby vitrine (main): x {r[0]}-{r[2]}, y {r[1]}-{r[3]} ({r[2] - r[0]:.1f} x {r[3] - r[1]:.1f}), "
          f"shopper's spot {_lobby_vitrine_spot(r)}")
    for (gap, need, n) in rows:
        print(f"  {'ok ' if gap >= need - 1e-6 and gap > 0 else 'LOW'} main  {gap:5.2f} (need {need:g})  {n}")


# --- end 5c3 ---


def wraps_report():
    """Brief 21: every lower piece of furniture (rects and round footprints, kind item) to each column wrap's bench
    or ledge, at least CLEAR_AISLE (the people sitting and standing there), as ECLIPSE's drink rings; and the
    tea alcove's and the art screen's lanes."""
    rects = [(name, (x0, y0, x1, y1)) for (lv, name, kind, x0, y0, x1, y1) in OBST if lv == "lower" and kind == "item"]
    secs = [(name, sec) for (lv, name, kind, sec) in SECTORS if lv == "lower" and kind == "item"]
    wraps = [(f"{name} {x0:g},{y0:g}", ("rect", (x0, y0, x1, y1))) for (lv, name, kind, x0, y0, x1, y1) in OBST
             if lv == "lower" and name.startswith("column wrap")]
    wraps += [(f"{name} {sec[0]:g},{sec[1]:g} {sec[4]:g}-{sec[5]:g}", ("sector", sec))
              for (lv, name, kind, sec) in SECTORS if lv == "lower" and name.startswith("column wrap")]
    gaps = []
    for (wn, (shape, w)) in wraps:
        for (n, r) in rects:
            g = sector_rect_gap(w, r) if shape == "sector" else rect_gap(w, r)
            gaps.append((g, n, wn))
        for (n, s) in secs:
            pts = sector_outline(w, 0.25) if shape == "sector" else \
                [(x, y) for x in (w[0], w[2]) for y in (w[1], w[3])]
            g = min(sector_dist(x, y, s) for (x, y) in pts)
            if shape == "rect":                 # the round footprint's outline against the rect, too
                g = min(g, sector_rect_gap(s, w))
            gaps.append((g, n, wn))
    bad = [x for x in gaps if x[0] < CLEAR_AISLE - 1e-6]
    print(f"column wraps (min {CLEAR_AISLE}): {len(gaps)} pairs checked, {len(bad)} below minimum")
    for g, n, wn in sorted(gaps)[:4]:
        print(f"  tightest  {g:5.2f}  {n} ↔ {wn}")
    for g, n, wn in bad:
        print(f"  VIOLATION {g:5.2f}  {n} ↔ {wn}")
    rows = [("walk-under lane (west flight) ↔ tea alcove", TEA_ALCOVE[0] - FLIGHT_W[0][0], CLEAR_PRIMARY),
            ("tea alcove ↔ bar glass (walkway)", TEA_ALCOVE[1] - BAR_GLASS[3], CLEAR_PRIMARY),
            ("tea cushions ↔ the alcove's sides (room behind them)",
             min(x for (x, _, _) in TEA_CUSHIONS) - FLOOR_CUSHION / 2 - TEA_ALCOVE[0], CLEAR_AISLE),
            ("east flight's foot ↔ art screen", ART_SCREEN[1] - VOID[3], CLEAR_PRIMARY),
            ("core door ↔ art screen", ART_SCREEN[0] - CORE_DOOR[1], 0),
            ("art screen ↔ core's east face (the corridor to B2)", CORE[2] - ART_SCREEN[2], 0),
            ("A1 lounge chairs ↔ bar glass (room off the glass)",
             BAR_GLASS[0] - max(x for (x, _, _) in A1_LOUNGE_CHAIRS) - CLUB_CHAIR_HALF, WEST_NOOK_FLOAT),
            ("A1 lounge south chair ↔ south wall",
             min(y for (_, y, _) in A1_LOUNGE_CHAIRS) - CLUB_CHAIR_HALF - LOWER_WALL[1], CLEAR_AISLE / 2)]
    for label, g, need in rows:
        print(f"  {'ok ' if g >= need - 1e-6 else 'LOW'} {g:5.2f} (need {need:2})  {label}")


def door_plates_report():
    """Each booked room's door plate (brief 29 item 3, _plate_spot): DOOR_PLATE_GAP clear of the gap's jamb (on a
    screen run) and of its run's or stub's ends, its span clear of the room's coat rack, and the clear way in front
    of it to the nearest lower footprint on the corridor side: a primary route."""
    print(f"door plates ({DOOR_PLATE_W:.2f} wide, gap {DOOR_PLATE_GAP} to the jamb and the run's end):")
    obst = [(n, (x0, y0, x1, y1)) for (lv, n, k, x0, y0, x1, y1) in OBST
            if lv == "lower" and k in ("item", "solid") and n != "door plate"]
    rows = [(f"north room {i + 1}", spots, plates, 0, lambda r: r[3] <= NORTH_ROOM_Y)
            for i, (spots, plates) in enumerate(zip(_DOOR_SPOTS_NORTH, NORTH_DOOR_PLATES)) if plates] + \
           [(f"west room {k + 1}", spots, plates, 1, lambda r: r[0] >= WEST_ROOM_X)
            for k, (spots, plates) in enumerate(zip(_DOOR_SPOTS_WEST, WEST_DOOR_PLATES)) if plates]
    for (room, spots, plates, ax, front) in rows:
        for (a0, a1, (s0, s1), side, kind, j), pl in zip(spots, plates):
            jamb = min(abs(a0 - j), abs(a1 - j))
            end = min(a0 - s0, s1 - a1) if kind == "stub" else max(a0 - s0, s1 - a1)   # a stub's nearer end, a
                                            # screen run's far end (its other end is the jamb)
            rack = [r for r in ROOM_COAT_RACKS if not front(r) and r[ax] < a1 and a0 < r[ax + 2] and
                    abs((r[ax] + r[ax + 2]) / 2 - (a0 + a1) / 2) < CLEAR_PRIMARY]   # a rack whose span overlaps
            ahead = min(rect_gap(pl[:4], r) for (_, r) in obst if front(r))
            ok = jamb >= DOOR_PLATE_GAP - 1e-6 and end >= DOOR_PLATE_GAP - 1e-6 and not rack and \
                ahead >= CLEAR_PRIMARY - 1e-6
            where = "screen run" if kind == "screen" else "wall stub"
            print(f"  {'ok ' if ok else 'LOW'} {room}: plate {a0:.2f}-{a1:.2f} on the {where} {s0:.1f}-{s1:.1f} "
                  f"({'below' if side < 0 else 'above'} the gap), jamb {jamb:.2f}, end {end:.2f}, "
                  f"coat rack {'OVERLAPS' if rack else 'clear'}, way in front {ahead:.2f} (need {CLEAR_PRIMARY})")


if __name__ == "__main__":
    svg, W, H = build()
    Path(sys.argv[1]).write_text(svg, encoding="utf-8")
    print(f"{W}x{H}")
    clearance_report()
    # --- 5c3: extras ---
    extras_report()
    # --- end 5c3 ---
    corona_report()
    umbra_spine_report()
    overhead_report()
    wraps_report()
    door_plates_report()
    walk_report()
