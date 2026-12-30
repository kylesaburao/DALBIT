# NARAE work routines

[Brief 91, item 40](../prompts/91-data-centre.md) covers atmospheric work.
The human routines branch is `narae91-routines`, based on the staff idle
and physics changes at `14ec7fcac`. The robot builder owns the separate
inspector implementation and its mechanical clearance checks.

## Human staff

- `studio/npc/DataCentreVisits.luau` gives each worker a separate draw
  history. A visit links several observations, sometimes with a full-body
  gesture. Recent visits stay out of circulation across reshuffles.
- `DataCentreStaffRounds` chooses different stopping points along the
  original straight routes. The supervisor compares wall displays and
  occasionally pivots towards the command table from the centre line
  between the dispatch monitors. The technician follows cabinet seams,
  checks latches and reaches towards the rack. The facilities inspector
  traces the cooling installation and refers to the tablet.
- `DataCentreStaff.server` publishes timed poses. The opt-in branch of
  `client/NpcAnimBody` samples `client/DataCentreWorkIdle` on the server
  clock, including after streaming in during an observation. Walks and
  work clips take priority.

## Verification scope

The offline tests cover the schedule, routes and joint cues. During a
[staff check](../detail-notes/91-staff-play.md), distinguish a glance at
another panel from a continuous idle sweep. Check that the feet remain
planted through a turn, the tablet follows the arm and the work posture
releases for walking. The director coordinates live checks and delivery.
