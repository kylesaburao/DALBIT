# Brief 91 items 27–28 • TestPlace2 crossing check

Start a fresh Play. Use PlayKitGo for arrival, then ordinary player input.
DataCentreDoors publishes motion from player position. DataCentreDoorClient
moves the visible hardware. Leave player position, door attributes and
hardware under game control throughout the walk.

On the server open PlayKit and stage the client. Check PlayKit.log()
on the server and PlayKitClient.log() on the client at startup and again
on arrival and at the crossings. On a game script error or stack trace,
stop, confirm Edit and report the trace with items NOT RUN. Use the
PlayKit sky controls for dry, steady light before captures. Save originals
locally under docs/91-captures/.

## Three crossings

1. Stage at **152 NARAE** using the named landing in PlayKitGo.list()
   and PlayKitGo.go("152") on the server. Confirm the landing and wait
   for it to stream in. Leave the lobby south over the angled bridge.
   Walk between the Operations seats to the stair landing. Continue to
   the transverse walk and turn west to start clear of **S01**. The
   door may open early as you approach from Operations. This approach
   is separate from the stair check.
2. Read the destination on each approach. Cross S01 east and west, then
   sprint east from the west end of the transverse walk. The single
   full-width leaf must retract south, hold while occupied and close
   against the north jamb when clear. Step back toward the door during
   closing and observe reversal.
   Check the guard returns and both faces of the south pocket.
3. At the east end turn north onto the short link, then east to the first
   northbound walk. Follow it through **E01**, stop in the opening, walk
   clear and return south. Verify both leaves part, hold and meet centrally
   after departure. At both walk crossings check open grating right
   through the threshold, with flush guide shoes at the jambs and no
   solid bar across the floor. Retrace the link to S01.
4. Cross west and turn north to the stair landing. Pause on the stair
   centreline until S01 closes. Then walk straight east along the stair
   axis past the north jamb and descend both flights. With nobody
   crossing, S01 should stay shut during this eastward walk.
   Check the full stair width, handrail, newel and overhead clearance.
5. At the foot continue east to the wide aisle between rack ends.
   Turn north through **E02** beside D14. Read the destination overhead
   and on the left pocket panel from the south. Returning from the north,
   read the high sign above the opening, clear of the rack. Check paired
   opening, occupied hold, closure, overhead services and clear passage.
   Finish on the south side.

## Live evidence

At each test door, confirm the player reaches the far side and the visible
leaf clears the path. After streaming, read only the matching client model
under Workspace.Dalbit.Building.DataCentre.Partitions. Use DoorMotion and
workspace:GetServerTimeNow() to correlate the signed arrival with movement
(positive opening, negative closing). Observe Left and both pulley pivots
during travel, plus Right on the two pairs. Compare each leaf with its
portal-relative OpenPose and DoorTravel. S01 alone has SingleLeaf true.
Server geometry stays parked open.

Report PASS, FAIL or NOT RUN for S01 in both directions, running approach,
reversal, stair isolation, E01 and E02. Include observations of the drive
and leaves, representative captures, and any unreadable sign, clipping,
missing stream or unobserved motion. Recheck logs, close PlayKit, stop
Play and confirm Edit.

## Navigation reference for alternate approaches

Use these points only as approach guides. Moving toward a door can trigger
it before the guide. Walk well clear and stop to see it shut before a new
approach. For the reversal, turn back while it is still closing.

North follows +V and east follows +U. World X,Z points in studs follow the
portal study's approach distance. The two rack crossings include the offset
of the lower doors. W02 uses the same sign positions as E02.
Reverse the points on return. Read the first hall number
going forward and the second going back.

| Gate | Level | Forward | World X,Z from → to | Hall forward / back |
| --- | --- | --- | --- | --- |
| S01 | Walk by stair | East | 1359.7,−187.4 → 1376.9,−156.6 | 04 / 03 |
| E03 | Walk outer east | North | 1521.5,−84.8 → 1552.3,−102.0 | 02 / 04 |
| E01 | Walk inner east | North | 1477.5,−163.9 → 1508.3,−181.1 | 02 / 04 |
| N01 | Walk north | East | 1538.4,−286.8 → 1555.6,−256.0 | 02 / 01 |
| W03 | Walk outer west | North | 1367.9,−361.0 → 1398.8,−378.2 | 01 / 03 |
| W01 | Walk inner west | North | 1411.9,−281.9 → 1442.7,−299.1 | 01 / 03 |
| E02 | Racks east | North | 1488.1,−145.8 → 1519.0,−163.0 | 02 / 04 |
| W02 | Racks west | North | 1402.1,−300.5 → 1433.0,−317.7 | 01 / 03 |
