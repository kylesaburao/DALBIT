--!strict
-- A venue's strobes on the show's scenes (brief 41 item 20, the architecture family of docs/detail-notes/show-control/
-- eclipse-room.md), for RaveRig (the bus's only writer): each frame it turns the room composer's strobe strength
-- (Show/RoomShow's output.strobe, ArchFields.strobe: already past the room's flash guard) into the bus's strobe field,
-- which ClubRig shows in place of its own strobe drops (RaveBus's header). Pure Luau, no Roblox API and no Kit: the
-- caller passes the venue's Show values and its bus; everything mutable is the handle's, so two venues run side by
-- side.
--   RoomStrobe.new(deps, bus) -> Handle
--     deps.show the venue's Show values (its Families' Strobes switch read); bus the venue's bus (RaveBuses.of its id),
--     whose strobe field (bus.strobe) it alone writes, and no other
--   RoomStrobe.write(h, frame, calm)
--     this frame's bus.strobe from the venue session's frame (VenueShow.Frame, stepped this frame): true while
--     frame.room.strobe > 0, false between the strobes' flashes. nil (ClubRig's own strobes) with
--     deps.show.Families.Strobes not true (off or absent), while calm (the level is Normal, reduce motion included),
--     with no room row (frame.row nil: BASELINE, a scene with no row, a gap), with no room (frame.room nil: no track,
--     or its RoomShow not compiled) and while the room's architecture has no intent (frame.room.hasArch false)
--   RoomStrobe.off(h): bus.strobe nil, so nothing carries over a hand-off
-- Allocation per frame: none. Test: studio/club/tests/show/room_strobewash.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomStrobe. Mirror of studio/club/client/RoomStrobe.luau.
local VenueShow = require("./VenueShow")

-- the venue's Show switches RoomStrobe reads (Kit passes the venue's whole Show.Families table)
export type Switches = { Strobes: boolean? }
export type Deps = { show: { Families: Switches } }
-- the bus's strobe field (RaveBus.Bus's)
export type StrobeBus = { strobe: boolean? }

export type Handle = { deps: Deps, bus: StrobeBus }

local RoomStrobe = {}

function RoomStrobe.new(deps: Deps, bus: StrobeBus): Handle
	return { deps = deps, bus = bus }
end

function RoomStrobe.write(h: Handle, frame: VenueShow.Frame, calm: boolean)
	local room = frame.room
	if h.deps.show.Families.Strobes ~= true or calm or frame.row == nil or room == nil or not room.hasArch then
		RoomStrobe.off(h)
		return
	end
	h.bus.strobe = room.strobe > 0
end

function RoomStrobe.off(h: Handle)
	h.bus.strobe = nil
end

return table.freeze(RoomStrobe)
