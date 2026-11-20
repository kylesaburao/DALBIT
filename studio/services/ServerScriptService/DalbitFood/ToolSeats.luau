--!strict
-- ToolSeats: the seated tools' lifetimes on the server (brief 74 item 35; docs/detail-notes/74/two-tools-contract.md
-- section 1): pure Luau on a world of functions, no Roblox API, so the offline tests drive it on stand-in worlds. Each
-- player's seat state is SeatToolRules'; this applies its steps. ToolActs makes one and hands out its calls.
--   seat(char, key?): the character sat at the table `key` (a Sat, with whether that table has a grill) or, with nil,
--   left every seat (a Stood). The tools the step takes go (world.takeSeat); the ones it gives are made in the owner's
--   Backpack (world.makeSeat), the CHOPSTICKS in the owner's cosmetic (the last flair). What the owner still holds is
--   read from the Tools themselves (world.toolAlive), so a Tool that went with an old character is given again at the
--   next seat. An NPC (no owner) has none; a Tool that can't be made is warned and the rest still given.
--   flair(owner, flairId?): the owner's equipped CHOPSTICKS cosmetic (Setting.equip forwards it; nil: the house pair):
--   kept for the next CHOPSTICKS made, and the CHOPSTICKS held now dressed again at once (world.dressSeat). A nil for an
--   owner with no record (a leaving player's) makes none.
--   forget(owner): a leaving player's seat Tools go, and their record.
--   toolOf(owner, gear) -> Tool?: the owner's seat Tool of that ToolNames.GEAR value, while it exists.
--   flairOf(owner) -> string?: the owner's CHOPSTICKS cosmetic as last forwarded (nil: the house pair).
--   equip(char, tool) -> boolean / unequip(char, tool) -> boolean: a seat Tool out or put away (the Tool's Equipped and
--   Unequipped, through ToolActs): its held model welded at the hand with the hold pose (world.gripSeatTool), or let go
--   (world.letGoSeatTool); false for a Tool that is not a seat Tool (ToolActs then treats it as a carried one).
--   isSeat(char, tool) -> boolean: the Tool is one of the character's owner's seat Tools.
--   out(char) -> Tool?: the owner's seat Tool out on the character (world.toolOut), nil for none.
--
--   ToolSeats.new(world, hasGrill) -> Seats   hasGrill(key): whether that table has a grill (SCISSORS go only there)
-- Types: World, Seats.
-- ModuleScript at ServerScriptService.DalbitFood.ToolSeats. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolSeats.luau.
local SeatToolRules = require("./SeatToolRules")
local ToolNames = require("../../ReplicatedStorage/DalbitFood/ToolNames")

type Gear = SeatToolRules.Gear

export type World = {
	ownerOf: (char: any) -> any?,
	-- a seat Tool made in the owner's Backpack (nil, warned by the world, when it can't be)
	makeSeat: (owner: any, gear: Gear, flairId: string?) -> any?,
	-- the CHOPSTICKS Tool's held model built again in that cosmetic (the house pair for nil)
	dressSeat: (tool: any, flairId: string?) -> boolean,
	takeSeat: (tool: any) -> (),
	-- the seat Tool's held model welded at the hand with the hold pose, or let go (the pose ends when no Tool is out)
	gripSeatTool: (char: any, tool: any) -> boolean,
	letGoSeatTool: (char: any, tool: any) -> (),
	toolAlive: (tool: any) -> boolean,
	-- the Tool exists and is out on the character (equipped)
	toolOut: (char: any, tool: any) -> boolean,
	warn: (message: string) -> (),
}

export type Seats = {
	seat: (char: any, key: string?) -> (),
	flair: (owner: any, flairId: string?) -> (),
	forget: (owner: any) -> (),
	toolOf: (owner: any, gear: Gear) -> any?,
	flairOf: (owner: any) -> string?,
	equip: (char: any, tool: any) -> boolean,
	unequip: (char: any, tool: any) -> boolean,
	isSeat: (char: any, tool: any) -> boolean,
	out: (char: any) -> any?,
}

type Record = { state: SeatToolRules.State, tools: { [string]: any }, flair: string? } -- tools by Gear

local ToolSeats = {}

local EVENT = SeatToolRules.EVENT
-- the seat gear, typed once (a frozen table's fields read back as plain strings), CHOPSTICKS first
local CHOPSTICKS: Gear, SCISSORS: Gear = ToolNames.GEAR.Chopsticks :: Gear, ToolNames.GEAR.Scissors :: Gear
local ALL: { Gear } = { CHOPSTICKS, SCISSORS }

function ToolSeats.new(world: World, hasGrill: (key: string) -> boolean): Seats
	local records: { [any]: Record } = {}

	local function recordOf(owner: any): Record
		local rec = records[owner]
		if rec == nil then
			rec = { state = SeatToolRules.away(), tools = {}, flair = nil }
			records[owner] = rec
		end
		return rec
	end

	-- the seat Tools the owner still holds, dropping any that went
	local function held(rec: Record): { Gear }
		local have: { Gear } = {}
		for _, gear in ALL do
			local tool = rec.tools[gear]
			if tool ~= nil and world.toolAlive(tool) then
				table.insert(have, gear)
			else
				rec.tools[gear] = nil
			end
		end
		return have
	end

	local function seat(char: any, key: string?)
		local owner = world.ownerOf(char)
		if owner == nil then
			return
		end
		local rec = recordOf(owner)
		local event: SeatToolRules.Event = if key ~= nil
			then { kind = EVENT.Sat, key = key, grill = hasGrill(key) }
			else { kind = EVENT.Stood }
		local step = SeatToolRules.step(rec.state, event, held(rec))
		rec.state = step.state
		for _, gear in step.take do
			local tool = rec.tools[gear]
			rec.tools[gear] = nil
			if tool ~= nil then
				world.takeSeat(tool)
			end
		end
		for _, gear in step.give do
			local tool = world.makeSeat(owner, gear :: Gear, if gear == CHOPSTICKS then rec.flair else nil)
			if tool == nil then
				world.warn("ToolSeats: no " .. gear .. " Tool could be made: the seat goes without it")
			end
			rec.tools[gear] = tool
		end
	end

	local function flair(owner: any, flairId: string?)
		if flairId == nil and records[owner] == nil then
			return -- nothing to clear (Setting.equip's nil as a player leaves): no record is made for it
		end
		local rec = recordOf(owner)
		rec.flair = flairId
		local tool = rec.tools[CHOPSTICKS]
		if tool ~= nil and world.toolAlive(tool) and not world.dressSeat(tool, flairId) then
			world.warn("ToolSeats: the CHOPSTICKS could not be dressed again: they keep their look")
		end
	end

	local function forget(owner: any)
		local rec = records[owner]
		records[owner] = nil
		if rec == nil then
			return
		end
		for _, tool in rec.tools do
			if world.toolAlive(tool) then
				world.takeSeat(tool)
			end
		end
	end

	local function toolOf(owner: any, gear: Gear): any?
		local rec = records[owner]
		local tool = if rec ~= nil then rec.tools[gear] else nil
		return if tool ~= nil and world.toolAlive(tool) then tool else nil
	end

	-- whether the Tool is one of the owner's seat Tools
	local function isSeat(char: any, tool: any): boolean
		local owner = world.ownerOf(char)
		local rec = if owner ~= nil then records[owner] else nil
		if rec == nil then
			return false
		end
		for _, t in rec.tools do
			if t == tool then
				return true
			end
		end
		return false
	end

	local function equip(char: any, tool: any): boolean
		if not isSeat(char, tool) then
			return false
		end
		if not world.gripSeatTool(char, tool) then
			world.warn("ToolSeats: a seat Tool's model could not be gripped: nothing shows in hand")
		end
		return true
	end

	local function unequip(char: any, tool: any): boolean
		if not isSeat(char, tool) then
			return false
		end
		world.letGoSeatTool(char, tool)
		return true
	end

	local function out(char: any): any?
		local owner = world.ownerOf(char)
		local rec = if owner ~= nil then records[owner] else nil
		if rec == nil then
			return nil
		end
		for _, gear in ALL do
			local tool = rec.tools[gear]
			if tool ~= nil and world.toolAlive(tool) and world.toolOut(char, tool) then
				return tool
			end
		end
		return nil
	end

	local function flairOf(owner: any): string?
		local rec = records[owner]
		return if rec ~= nil then rec.flair else nil
	end

	return {
		seat = seat,
		flair = flair,
		forget = forget,
		toolOf = toolOf,
		flairOf = flairOf,
		equip = equip,
		unequip = unequip,
		isSeat = isSeat,
		out = out,
	}
end

return table.freeze(ToolSeats)
