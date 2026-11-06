--!strict
-- A venue's wash colour on the show's scenes (brief 41 item 20, the architecture family of docs/detail-notes/show-
-- control/eclipse-room.md), for RaveRig (the bus's only writer): each frame it turns the room composer's wash sample
-- (Show/RoomShow's output.wash, ArchFields.wash) into the bus's wash field, which ClubRig shows in place of its own
-- phrase logic (RaveBus's header). Pure Luau, no Roblox API and no Kit: the caller passes the venue's Show values, its
-- warn and its bus; everything mutable is the handle's, so two venues run side by side.
--   RoomWash.new(deps, bus) -> Handle
--     deps.show the venue's Show values (its Families' Wash switch read), deps.floor the venue's Show.Arch.floor, the
--     row intensity that shows the ambient wash in full (one not positive and finite is warned once and leaves the
--     ambient mix unscaled), deps.warn the output for its warnings; bus the venue's bus (RaveBuses.of its id), whose
--     wash field (bus.wash, colour roles from bus.ROLE) it alone writes, and no other
--   RoomWash.write(h, frame, calm)
--     this frame's bus.wash from the venue session's frame (VenueShow.Frame, stepped this frame): the handle's one Wash
--     record, refilled, from the room's own wash (ROLE.Wash) to the sample's role as the bus's (RoomRoles.of) by the
--     sample's mix (the row's intensity, ArchFields'); an ambient sample's mix is rescaled to min(mix / floor, 1), so the
--     quiet scenes' wash at the floor is the full blue, and every other role's is as sampled. nil (ClubRig's own wash)
--     with deps.show.Families.Wash not true (off or absent), on a bus with no ROLE (warned once, with the switch on),
--     while calm (the level is Normal, reduce motion included), with no room row (frame.row nil: BASELINE, a scene with
--     no row, a gap), with no room (frame.room nil: no track, or its RoomShow not compiled) and while the room has no
--     wash (frame.room.hasWash false)
--   RoomWash.off(h): bus.wash nil, so nothing carries over a hand-off
-- Allocation per frame: none. Test: studio/club/tests/show/room_strobewash.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomWash. Mirror of studio/club/client/RoomWash.luau.
local ClubWarn = require("./ClubWarn")
local RaveBuses = require("./RaveBuses")
local RoomRoles = require("./RoomRoles")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local VenueShow = require("./VenueShow")

type Wash = RaveBuses.Wash

local MODULE = "RoomWash"
-- the ambient colour role, typed as the role union
local AMBIENT: RoomTypes.ColourRole = RoomNames.ColourRole.Ambient

-- the venue's Show switches RoomWash reads (Kit passes the venue's whole Show.Families table)
export type Switches = { Wash: boolean? }
export type Deps = { show: { Families: Switches }, floor: number, warn: (message: string) -> () }
-- the bus's wash field and its colour roles (RaveBus.Bus's); ROLE nil: a bus with no roles, so the wash keeps its own
export type WashBus = { wash: Wash?, ROLE: RaveBuses.Roles? }

-- floor nil: the deps' floor was bad, so the ambient mix stays unscaled
export type Handle = { deps: Deps, bus: WashBus, floor: number?, out: Wash, warnOnce: ClubWarn.Warner }

local RoomWash = {}

function RoomWash.new(deps: Deps, bus: WashBus): Handle
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local floor = deps.floor
	local good = type(floor) == "number" and floor > 0 and floor < math.huge
	if not good then
		warnOnce("the Show's Arch floor isn't a positive number; the ambient wash stays unscaled", tostring(floor))
	end
	return {
		deps = deps,
		bus = bus,
		floor = if good then floor else nil,
		out = { from = "", to = "", mix = 0 },
		warnOnce = warnOnce,
	}
end

function RoomWash.write(h: Handle, frame: VenueShow.Frame, calm: boolean)
	local roles, room = h.bus.ROLE, frame.room
	local on = h.deps.show.Families.Wash == true
	if on and roles == nil then
		h.warnOnce("the bus carries no colour roles (RaveBus without its ROLE); the wash keeps its own")
	end
	if roles == nil or not on or calm or frame.row == nil or room == nil or not room.hasWash then
		RoomWash.off(h)
		return
	end
	local out, sample = h.out, room.wash
	out.from = roles.Wash
	out.to = RoomRoles.of(roles, sample.role)
	local floor = h.floor
	out.mix = if sample.role == AMBIENT and floor ~= nil then math.min(sample.mix / floor, 1) else sample.mix
	h.bus.wash = out
end

function RoomWash.off(h: Handle)
	h.bus.wash = nil
end

return table.freeze(RoomWash)
