--!strict
-- A venue's room families on the bus (brief 41 item 20, answer 27; docs/detail-notes/show-control/eclipse-room.md),
-- for the rig session on either venue, ECLIPSE or the stadium (RigSession, RoomBus.write's one caller): the strobes, the wash, the LED walls, glass and leak, and
-- the VIP inlay, each from the venue session's frame through its own writer (RoomStrobe, RoomWash, RoomLed, RoomVip),
-- one call a frame for all four. Pure Luau, no Roblox API and no Kit: the caller passes the venue's Show values, its
-- fixtures and its bus; every value is the handle's, none at module level, so two venues run side by side.
--   RoomBus.new(deps, bus) -> Handle
--     the four writers over bus (RaveBuses.of the venue's id): deps.show the venue's Show values (its Families'
--     Strobes, Wash, LedWalls, Glass, Leak and Vip switches and its Arch's floor, read once here), deps.fixtures the venue's LED groups and inlay (its Room
--     builder's fixtures, EclipseRoom.fixtures for ECLIPSE, SeoulRoom.fixtures for the stadium; nil with no Room builder or no show session: RoomLed then
--     has no groups and RoomVip no inlay, each warning once for a switch that is on), deps.warn the writers' output
--   RoomBus.calm(level, lease) -> boolean
--     whether the four stay ClubRig's own: at the Normal level (reduce motion included, RaveLevel) or under the staff's
--     Off lease (RaveNames.LEASE.OFF), where the bus stays active but the Off cue's darkness wins over the bus's levels
--   RoomBus.write(h, frame, level, lease)
--     this frame's bus.strobe, bus.wash, bus.led and bus.vip from frame (a VenueShow.Frame, stepped this frame) under
--     calm(level, lease), each by its writer's rules (nil on BASELINE, with no room row, no room or its switch off);
--     all four nil with no frame (frame nil: the venue runs no show session)
--   RoomBus.off(h): all four nil, so nothing carries over a hand-off
-- Allocation per frame: none. Test: studio/club/tests/show/room_bus.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomBus. Mirror of studio/club/client/RoomBus.luau.
local RaveBuses = require("./RaveBuses")
local RaveNames = require("./RaveNames")
local RoomLed = require("./RoomLed")
local RoomStrobe = require("./RoomStrobe")
local RoomVip = require("./RoomVip")
local RoomWash = require("./RoomWash")
local VenueShow = require("./VenueShow")

-- the venue's Show switches the four writers read (Kit passes the venue's whole Show; a switch nil is off)
export type Switches = {
	Strobes: boolean?,
	Wash: boolean?,
	LedWalls: boolean?,
	Glass: boolean?,
	Leak: boolean?,
	Vip: boolean?,
}
export type ShowInput = { Families: Switches, Arch: { floor: number } }
-- a venue's lit bars, read by the rig that binds them (StadiumStrips): the LED fixture key they show and each bar
-- model's sample in it, by the model's name
export type Bars = { key: string, samples: { [string]: number } }
-- a venue's LED groups, inlay and lit bars (a Room builder's fixtures: EclipseRoom's and SeoulRoom's); an inlay or bars
-- nil is a venue with none
export type Fixtures = { led: RoomLed.Groups, vip: RoomVip.Fixture?, bars: Bars? }
export type Deps = { show: ShowInput, fixtures: Fixtures?, warn: (message: string) -> () }

export type Handle = {
	strobe: RoomStrobe.Handle,
	wash: RoomWash.Handle,
	led: RoomLed.Handle,
	vip: RoomVip.Handle,
}

-- the groups of a venue with no fixtures: none, shared and never written
local NO_GROUPS: RoomLed.Groups = table.freeze({
	LedWalls = table.freeze({}),
	Glass = table.freeze({}),
	Leak = table.freeze({}),
})

local RoomBus = {}

function RoomBus.new(deps: Deps, bus: RaveBuses.Bus): Handle
	-- each writer's own switches, read once from the venue's (Kit's, frozen)
	local on, fixtures, warn = deps.show.Families, deps.fixtures, deps.warn
	return {
		strobe = RoomStrobe.new({ show = { Families = { Strobes = on.Strobes } } }, bus),
		wash = RoomWash.new(
			{ show = { Families = { Wash = on.Wash } }, floor = deps.show.Arch.floor, warn = warn },
			bus
		),
		led = RoomLed.new({
			show = { Families = { LedWalls = on.LedWalls, Glass = on.Glass, Leak = on.Leak } },
			groups = if fixtures ~= nil then fixtures.led else NO_GROUPS,
			warn = warn,
		}, bus),
		vip = RoomVip.new({
			show = { Families = { Vip = on.Vip } },
			vip = if fixtures ~= nil then fixtures.vip else nil,
			warn = warn,
		}, bus),
	}
end

function RoomBus.calm(level: string, lease: string?): boolean
	return level == RaveNames.NORMAL or lease == RaveNames.LEASE.OFF
end

function RoomBus.write(h: Handle, frame: VenueShow.Frame?, level: string, lease: string?)
	if frame == nil then
		RoomBus.off(h)
		return
	end
	local calm = RoomBus.calm(level, lease)
	RoomStrobe.write(h.strobe, frame, calm)
	RoomWash.write(h.wash, frame, calm)
	RoomLed.write(h.led, frame, calm)
	RoomVip.write(h.vip, frame, calm)
end

function RoomBus.off(h: Handle)
	RoomStrobe.off(h.strobe)
	RoomWash.off(h.wash)
	RoomLed.off(h.led)
	RoomVip.off(h.vip)
end

return table.freeze(RoomBus)
