# Brief 91 items 25 and 27–32 • Operations and crossing checks

Start a fresh Play in the director-assigned place (TestPlace3 for item 32). Use PlayKitGo for arrival, then ordinary player input.
DataCentreDoors publishes motion from player position. DataCentreDoorClient
moves the visible hardware. Leave player position, door attributes and
hardware under game control throughout the walk.

On the server open PlayKit and stage the client. Check PlayKit.log()
on the server and PlayKitClient.log() on the client at startup and again
on arrival and at the crossings. On a game script error or stack trace,
stop, confirm Edit and report the trace with items NOT RUN. Use the
PlayKit sky controls for dry, steady light before captures. Save originals
locally under docs/91-captures/.

## Focused approach check for item 32

1. From 152 NARAE walk over the bridge and through both Operations
   portals at normal speed. Inside the room, walk parallel to the doors
   clear of their thresholds and pockets. Neither should open for a pass.
   Pause in the SouthPortal threshold and check it stays open.
2. Turn west on the transverse walk. Wait clear for S01 to shut, then
   sprint east through its single leaf. Check the opening clears the
   player by arrival. Return to the stair landing.
3. Walk down the east stair. Pause on the flight once S03 starts opening,
   wait for it to settle, then continue through the single leaf. Check it
   stays open for the pause and closes after exit.

For the two Operations portals, S01 and S03, record where movement starts,
clearance at arrival, any early opening or visible snap and whether the
doors hold and close. Use the live evidence instructions below. The longer
five-crossing check is a separate reference.

## Five crossings

1. Stage at **152 NARAE** using PlayKitGo.list() and PlayKitGo.go("152")
   on the server. Wait for the landing to stream in. Go south over the
   angled bridge, through Operations and across the stair landing. Turn
   west on the transverse walk. **S01** may open on this southbound
   approach. With the stair empty, **S03** should stay shut.
2. Read both destinations at S01. Walk east and west, then sprint east
   from the west end. Check the single leaf retracts south, holds while
   occupied and closes at the north jamb. Turn back during closing and
   check reversal. Inspect both pocket faces and guard returns.
3. At the east end take the short link north, then turn east to the first
   northbound walk. Cross **E01** and return. At both walk gates check
   open grating across the threshold, flush guide shoes at the jambs
   and no solid bar across the floor. Retrace the link and cross S01 west.
4. Turn north to the stair landing. Pause on the stair axis until S01
   shuts. Walk east down both flights. S01 must stay shut while nobody
   approaches it. Watch S03 **start opening before you reach the
   middle rest**. Its single leaf retracts north. Pause in the opening
   to check hold. Walk a few studs beyond the foot before stopping.
   After the hold, run back uphill as S03 closes. Check it
   reverses before shutting. Step back clear and wait for closure.
   With the stair empty, walk north toward the shuttle apron and back
   without turning uphill. S03 should stay shut.
5. Continue east to the wide aisle between rack ends. Turn north through
   **E02** beside D14. Read the overhead and left pocket signs from
   the south, then the high sign clear of the rack on return. Check
   overhead clearance. At both E01 and E02 check paired opening, hold
   in the doorway and meeting at the centre once clear.
6. From E02 go south to the cross aisle at V −17.46 m (world X,Z
   1452.3,−125.9). Turn west through **S02** into 03. Walk clear, then
   approach along the north–south aisle and turn directly east through
   S02 into 04. Check the pair clears the turn and closes after exit.
   Retrace the aisle east, turn south, then west to the stair foot.
7. Start up the lower flight, pause on the slope, then sprint uphill.
   Watch S03 **start opening before you reach the rest from below**.
   Check 04 on descent and 03 on ascent. Finish on the upper landing.
   Check both directions for clearance past the handrails, newel and
   header without stopping for a leaf. Confirm closure once clear.

At both levels stand clear and inspect the closed doors. Check
the leaves fill the opening, walls reach the floor and returns meet the
structure. Report any visible gap or walk-around route beside the stair,
behind a pocket or at an accessible wall end. Check only reachable
areas. If visible, the lower passenger lift face should be a finished
wall without signs or call buttons.

## Live evidence

At each test door, confirm the player reaches the far side and the visible
leaf clears the path. After streaming, read only the matching client model
under Workspace.Dalbit.Building.DataCentre in Rooms.Operations.Suspension
or Partitions. Use DoorMotion and
workspace:GetServerTimeNow() to correlate the signed arrival with movement
(positive opening, negative closing). Observe Left and both pulley pivots
during travel, plus Right on the three pairs. Compare each leaf with its
portal-relative OpenPose and DoorTravel. S01 and S03 have
SingleLeaf true. Server geometry stays parked open. For both Operations doors and the sampled crossings, note player position
relative to the portal at first movement and the visible gap on arrival.
For each S03 pass,
record the player's position at first visible movement and at the near
edge of the rest. Mark a missed onset unobserved.

Report PASS, FAIL or NOT RUN for S01 in both directions, running approach,
reversal, S03 descent, re-entry and uphill sprint, landing isolation,
containment, E01, E02 and the S02 turn. Include drive and leaf evidence,
representative captures and any unreadable signs, clipping, missing
streams or unobserved motion.
Recheck logs, close PlayKit, stop Play and confirm Edit.

## Navigation reference for alternate approaches

Use these points only as approach guides. Moving toward a door can trigger
it before the guide. Walk well clear and stop to see it shut before a new
approach. For the reversal, turn back while it is still closing.

North follows +V and east follows +U. E02 and W02 include the lower
door offset and share the same sign positions. S03 runs from the upper
landing to the east apron. On the centreline the rest starts at
1386.5,−167.8 on descent and 1389.4,−162.5 on ascent. Its door is at
1388.3,−164.5. Reverse the points on return. Read the first destination
going forward and the second going back.

| Gate | Level | Forward | World X,Z from → to | Hall forward / back |
| --- | --- | --- | --- | --- |
| S03 | East stair | Down east | 1376.8,−185.2 → 1400.5,−142.5 | 04 / 03 |
| S01 | Walk by stair | East | 1359.7,−187.4 → 1376.9,−156.6 | 04 / 03 |
| E03 | Walk outer east | North | 1521.5,−84.8 → 1552.3,−102.0 | 02 / 04 |
| E01 | Walk inner east | North | 1477.5,−163.9 → 1508.3,−181.1 | 02 / 04 |
| N03 | Walk inner north | East | 1503.4,−267.3 → 1520.6,−236.5 | 02 / 01 |
| N01 | Walk north | East | 1538.4,−286.8 → 1555.6,−256.0 | 02 / 01 |
| W03 | Walk outer west | North | 1367.9,−361.0 → 1398.8,−378.2 | 01 / 03 |
| W01 | Walk inner west | North | 1411.9,−281.9 → 1442.7,−299.1 | 01 / 03 |
| E02 | Racks east | North | 1488.1,−145.8 → 1519.0,−163.0 | 02 / 04 |
| W02 | Racks west | North | 1402.1,−300.5 → 1433.0,−317.7 | 01 / 03 |
| N02 | Racks north | East | 1510.3,−271.2 → 1527.5,−240.3 | 02 / 01 |
| S02 | Racks south | East | 1403.6,−213.4 → 1420.7,−182.6 | 04 / 03 |
