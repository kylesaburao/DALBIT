--!strict
-- ClubFront: the seam between ECLIPSE's crowd and the front roles' jobs (DalbitWork's FrontJobs, brief 61 item 44), as
-- StaffBus is the npc house's. One ModuleScript of function slots; DalbitWork fills arrive and leaving, the club fills
-- beatOf. A slot nobody filled is nil and the club runs exactly as it does without a player on a front chip. The club owns
-- its bodies: a stop only says where an arrival waits and for how long, and the club walks it there and holds it,
-- bounded by wait. ModuleScript at ServerScriptService.DalbitClub.ClubFront.
--
--   ClubFront.arrive(npc) -> { Stop }   the stops an arriving club guest makes before its spot, in order: each a place to
--                                       stand (a world point), wait() (true while the guest holds there; it turns false
--                                       by itself, so no stop is forever) and finish(), called once when the hold is over
--   ClubFront.leaving(npc)              a guest starts its way out of the club
--   ClubFront.visit(make) -> boolean    the club fills it: a guest comes in only to visit a front post (the front roles' floor of
--                                       one guest every so often, even at a Low crowd), making the stops make(npc) gives, then
--                                       leaves by the lift front as an arrival does; false when no guest could be brought
--   ClubFront.beatOf(key) -> Beat?      a track's phrase starts (song seconds) and tempo, nil for a track with no beat data
-- Types: Stop, Beat.
local ClubFront = {}

export type Stop = { at: Vector3, wait: () -> boolean, finish: () -> () }
export type Beat = { phrases: { number }, bpm: number }

ClubFront.arrive = nil :: ((npc: any) -> { Stop })?
ClubFront.leaving = nil :: ((npc: any) -> ())?
ClubFront.visit = nil :: ((make: (npc: any) -> { Stop }) -> boolean)?
ClubFront.beatOf = nil :: ((key: string) -> Beat?)?

return ClubFront
