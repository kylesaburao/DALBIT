--!strict
-- A venue's VIP dance inlay on the show's scenes (brief 41 item 20, family 2 of docs/detail-notes/show-control/
-- eclipse-room.md), for RaveRig (the bus's only writer): each frame it turns the room composer's architecture frame for
-- the inlay (Show/RoomShow's output.arch, evaluated by the venue's session) into the bus's vip field (RaveBus.vip),
-- which ClubRig shows through the inlay's own flash gate in place of its own glow. Pure Luau, no Roblox API and no Kit:
-- the caller passes the venue's Show values, its inlay fixture (its Room builder's map, EclipseRoom.fixtures for
-- ECLIPSE) and its bus; every value is the handle's, none at module level, so two venues run side by side.
--   RoomVip.new(deps, bus) -> Handle
--     deps.show.Families.Vip the switch (anything but true: never written, the inlay's own glow); deps.vip the venue's
--     inlay, a Fixture: the domain id whose levels it shows and its tile count (nil: the venue has none; warned once
--     with the switch on). The tiles' list is allocated here, once
--   RoomVip.write(h, frame, calm)
--     this frame's bus.vip from frame (a VenueShow.Frame): the inlay domain's levels, entry i tile i in the domain's
--     sample order (ECLIPSE: Plan.VIP_DANCE_TILES' columns then rows, the Build's creation order). bus.vip is one reused
--     list; nil (the inlay's own glow) with the switch off or no inlay, under calm (the level Normal, reduce motion
--     included), with no room (frame.room nil: no show), with no row (frame.row nil: BASELINE, a scene with no row, a
--     gap), while frame.room.hasArch is false, and when the frame has no inlay domain or its sample count isn't the
--     tile count (warned once).
--     The caller calls off(h) under the staff's Off lease, or passes calm true there: ClubRig shows the bus's levels in
--     place of the inlay's Off darkness, so a frame written under Off keeps the tiles lit.
--     The domain's accentShares have no bus field (the bus's vip is a level, never a colour), so they stay unread
--   RoomVip.isActive(h) -> boolean   whether the last write set bus.vip
--   RoomVip.off(h): bus.vip nil, so nothing carries over a hand-off
-- Allocation per frame: none. Test: studio/club/tests/show/room_vip.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomVip. Mirror of studio/club/client/RoomVip.luau.
local RoomTypes = require("./Show/RoomTypes")
local ClubWarn = require("./ClubWarn")
local RoomLed = require("./RoomLed")
local VenueShow = require("./VenueShow")

local MODULE = "RoomVip"

-- the inlay the bus carries: the domain whose levels it shows and its tile count (the domain's samples)
export type Fixture = { domainId: string, count: number }
-- the venue's Show values RoomVip reads (a switch nil is off)
export type ShowInput = { Families: { Vip: boolean? } }
export type Deps = { show: ShowInput, vip: Fixture?, warn: (message: string) -> () }
-- the bus's vip field (RaveBus.vip)
export type VipBus = { vip: { number }? }

export type Handle = {
	deps: Deps,
	bus: VipBus,
	fixture: Fixture?,
	list: { number },
	active: boolean,
	warnOnce: ClubWarn.Warner,
}

local RoomVip = {}

function RoomVip.new(deps: Deps, bus: VipBus): Handle
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local on, vip = deps.show.Families.Vip == true, deps.vip
	if on and vip == nil then
		warnOnce("the Vip switch is on but the venue has no inlay fixture; the inlay keeps its own glow")
	end
	local fixture = if on then vip else nil
	return {
		deps = deps,
		bus = bus,
		fixture = fixture,
		list = table.create(if fixture ~= nil then fixture.count else 0, 0),
		active = false,
		warnOnce = warnOnce,
	}
end

-- fills h.list from the frame's arch; false (warned once) when the inlay's domain is missing or the wrong size
local function fill(h: Handle, f: Fixture, arch: { RoomTypes.ArchFrame }): boolean
	local levels = RoomLed.levelsOf(arch, f.domainId)
	if levels == nil then
		h.warnOnce("the frame has no domain for the inlay; it keeps its own glow", f.domainId)
		return false
	elseif #levels ~= f.count then
		h.warnOnce("the inlay's domain samples aren't its tiles; it keeps its own glow", f.domainId)
		return false
	end
	local list = h.list
	for i = 1, f.count do
		list[i] = levels[i]
	end
	return true
end

function RoomVip.write(h: Handle, frame: VenueShow.Frame, calm: boolean)
	local room, f = frame.room, h.fixture
	if f == nil or calm or frame.row == nil or room == nil or not room.hasArch or not fill(h, f, room.arch) then
		RoomVip.off(h)
		return
	end
	h.active = true
	h.bus.vip = h.list
end

function RoomVip.isActive(h: Handle): boolean
	return h.active
end

function RoomVip.off(h: Handle)
	h.bus.vip = nil
	h.active = false
end

return table.freeze(RoomVip)
