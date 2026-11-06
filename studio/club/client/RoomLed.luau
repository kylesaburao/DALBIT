--!strict
-- A venue's LED walls, glass lines and door leak on the show's scenes (brief 41 item 20, family 2 of
-- docs/detail-notes/show-control/eclipse-room.md), for RaveRig (the bus's only writer): each frame it turns the room
-- composer's architecture frames (Show/RoomShow's output.arch, evaluated by the venue's session) into the bus's led field
-- (RaveBus.led), which ClubRig shows in place of its own LED patterns. Pure Luau, no Roblox API and no Kit: the caller
-- passes the venue's Show values, its fixtures (its Room builder's map, EclipseRoom.fixtures for ECLIPSE) and its bus;
-- every value is the handle's, none at module level, so two venues run side by side.
--   RoomLed.new(deps, bus) -> Handle
--     deps.show.Families' LedWalls, Glass and Leak switches pick the groups (a group whose switch isn't true is never
--     written, so ClubRig keeps its own for it); deps.groups the venue's fixtures by switch, each a Fixture: the domain
--     id whose levels it shows, its key in bus.led (the bus's LED names), and its columns and rows. Each fixture's list
--     (cols * rows levels) is allocated here, once. A switch on with no fixture for it is warned once
--   RoomLed.write(h, frame, calm)
--     this frame's bus.led from frame (a VenueShow.Frame): for each fixture of a group switched on, its domain's levels
--     (one sample per column, in the fixture's column order) expanded over every row, entry (row - 1) * cols + col, so
--     an LED wall's panel at Col c, Row r shows sample c; the north glass is one row of a column per line (entry i is
--     line Order i), the door leak one column of one row (entry 1). bus.led is one reused table holding only the keys
--     filled this frame; nil (every group ClubRig's own) with no group switched on, under calm (the level Normal,
--     reduce motion included), with no room (frame.room nil: no show), with no row (frame.row nil: BASELINE, a scene
--     with no row, a gap) and while frame.room.hasArch is false. A fixture whose domain isn't in the frame, or whose
--     domain's sample count isn't its columns, is left out of the table (ClubRig's own for it), warned once.
--     The caller calls off(h) under the staff's Off lease, or passes calm true there: ClubRig shows the bus's levels in
--     place of its Off darkness, so a frame written under Off keeps the walls, glass and leak lit.
--     The domains' accentShares have no bus field (the bus's led is a level, never a colour): write leaves them unread
--   RoomLed.levelsOf(arch, domainId) -> { number }?
--     the levels of the architecture frame with that domain id in a RoomShow output's arch list, nil when none has it
--   RoomLed.sharesOf(arch, domainId) -> { number }?
--     that frame's accent shares (StadiumStrips' tint reads them), nil when none has it
--   RoomLed.isActive(h) -> boolean   whether the last write set bus.led
--   RoomLed.off(h): bus.led nil, so nothing carries over a hand-off
-- Allocation per frame: none. Test: studio/club/tests/show/room_led.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RoomLed. Mirror of studio/club/client/RoomLed.luau.
local RoomTypes = require("./Show/RoomTypes")
local ClubWarn = require("./ClubWarn")
local VenueShow = require("./VenueShow")

type ArchFrame = RoomTypes.ArchFrame

local MODULE = "RoomLed"

-- one LED run the bus carries: the domain whose levels it shows, its key in bus.led, its columns (the domain's samples,
-- in order) and its rows (each column's sample shown on every row)
export type Fixture = { domainId: string, key: string, cols: number, rows: number }
-- a venue's LED fixtures by the Show.Families switch that turns them on
export type Groups = { LedWalls: { Fixture }, Glass: { Fixture }, Leak: { Fixture } }
-- the venue's Show values RoomLed reads (a switch nil is off)
export type ShowInput = { Families: { LedWalls: boolean?, Glass: boolean?, Leak: boolean? } }
export type Deps = { show: ShowInput, groups: Groups, warn: (message: string) -> () }
-- the bus's led field (RaveBus.led)
export type LedBus = { led: { [string]: { number } }? }

-- one fixture switched on and its list
type Slot = { fixture: Fixture, list: { number } }

export type Handle = {
	deps: Deps,
	bus: LedBus,
	slots: { Slot },
	out: { [string]: { number } },
	active: boolean,
	warnOnce: ClubWarn.Warner,
}

local RoomLed = {}

-- the group's fixtures as slots, each list allocated at its size; a switch on with no fixture warned once
local function addSlots(slots: { Slot }, on: boolean?, fixtures: { Fixture }, warnOnce: ClubWarn.Warner, what: string)
	if on ~= true then
		return
	end
	if #fixtures == 0 then
		warnOnce("a switch is on but the venue has no fixture for it; ClubRig keeps its own", what)
	end
	for _, f in fixtures do
		table.insert(slots, { fixture = f, list = table.create(f.cols * f.rows, 0) })
	end
end

function RoomLed.new(deps: Deps, bus: LedBus): Handle
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local on, groups = deps.show.Families, deps.groups
	local slots: { Slot } = {}
	addSlots(slots, on.LedWalls, groups.LedWalls, warnOnce, "the LED walls")
	addSlots(slots, on.Glass, groups.Glass, warnOnce, "the glass lines")
	addSlots(slots, on.Leak, groups.Leak, warnOnce, "the door leak")
	return { deps = deps, bus = bus, slots = slots, out = {}, active = false, warnOnce = warnOnce }
end

function RoomLed.levelsOf(arch: { ArchFrame }, domainId: string): { number }?
	for _, a in arch do
		if a.domainId == domainId then
			return a.levels
		end
	end
	return nil
end

function RoomLed.sharesOf(arch: { ArchFrame }, domainId: string): { number }?
	for _, a in arch do
		if a.domainId == domainId then
			return a.accentShares
		end
	end
	return nil
end

-- fills the slot's list from the frame's arch; false (warned once) when its domain is missing or the wrong size
local function fill(h: Handle, slot: Slot, arch: { ArchFrame }): boolean
	local f = slot.fixture
	local levels = RoomLed.levelsOf(arch, f.domainId)
	if levels == nil then
		h.warnOnce("the frame has no domain for an LED fixture; ClubRig keeps its own", f.domainId)
		return false
	elseif #levels ~= f.cols then
		h.warnOnce("an LED domain's samples aren't its fixture's columns; ClubRig keeps its own", f.domainId)
		return false
	end
	local list, cols = slot.list, f.cols
	for row = 1, f.rows do
		local base = (row - 1) * cols
		for col = 1, cols do
			list[base + col] = levels[col]
		end
	end
	return true
end

function RoomLed.write(h: Handle, frame: VenueShow.Frame, calm: boolean)
	local room = frame.room
	if #h.slots == 0 or calm or frame.row == nil or room == nil or not room.hasArch then
		RoomLed.off(h)
		return
	end
	local out, any = h.out, false
	for _, slot in h.slots do
		local key = slot.fixture.key
		if fill(h, slot, room.arch) then
			out[key], any = slot.list, true
		else
			out[key] = nil
		end
	end
	h.active = any
	h.bus.led = if any then out else nil
end

function RoomLed.isActive(h: Handle): boolean
	return h.active
end

function RoomLed.off(h: Handle)
	h.bus.led = nil
	h.active = false
end

return table.freeze(RoomLed)
