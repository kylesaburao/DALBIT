--!strict
-- The lift doors and held strips on each client (a part of LiftClient, over LiftWorld's tagged parts; Lifts' header has
-- the attributes).
-- Doors. Every leaf and seam strip tagged LeafTag slides LiftSlide times the fraction its car's doors are open: a
-- landing's (with LiftFloor) only while its car stands at that floor, from the CFrame it was first seen at (the server
-- never moves it); a car's from its Cab's CFrame times LiftShut, and one with LiftServes (the service car's gates: the
-- floors whose landing door its wall meets, comma-separated) only while the car stands at one of those floors.
-- LiftSlide is any world offset: the passenger leaves slide sideways, the service lift's leaves and gates rise. Linear
-- in time, as the dispatch reckons a reopening door. Client-side CFrames only, so nothing replicates; a leaf streamed
-- out and in again is a fresh, shut copy and is picked up by its tag.
-- Held strips. Every member tagged HeldTag (round each landing door and each car's) pulses from HeldOff to HeldLit and
-- back every HeldPulse seconds (LiftRead.pulse, on the shared clock, so every strip of a car throbs together) while its
-- car's HeldAttribute is set: in the car, and at a landing (LiftFloor) only while the car stands at that floor; else it
-- stays HeldOff. Client-side colour only, so nothing replicates.
--
--   LiftDoors.new(world) -> Doors   doors.step(t) -> unresolved: the leaves at server time t; doors.held(t) ->
--       unresolved: the held strips; each part set only when it changes. Only a part whose car is awake (world.wake) is
--       read; unresolved counts the parts that could not be drawn yet (a car leaf whose Cab has not streamed in, a
--       part whose car state is missing), which keep every car awake until they can
-- Types: Doors.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftDoors. Mirror of studio/lifts/client/LiftDoors.luau in the project
-- folder.
local N = require("./LiftNames")
local LiftRead = require("./LiftRead")
local LiftWorld = require("./LiftWorld")

local ATTR, CONFIG = N.Attr, N.Config

local LiftDoors = {}

export type Doors = { step: (t: number) -> number, held: (t: number) -> number }

-- each car state's value this frame, read once however many parts it moves: the doors' open fraction, or whether they
-- are held
type Frame = { [Instance]: number }
type Flags = { [Instance]: boolean }

-- car state s's door fraction at time t, read once a frame
local function fracOf(w: LiftWorld.World, fracs: Frame, s: Instance, t: number): number
	local f = fracs[s]
	if f == nil then
		f = w.doorFrac(s, t)
		fracs[s] = f
	end
	return f
end

-- the held strips of the awake cars at time t: each pulses while its car is held (and, at a landing, stands there),
-- else HeldOff; the number of strips whose car state is missing
local function heldStep(
	w: LiftWorld.World,
	held: string,
	flags: Flags,
	t: number,
	period: number,
	off: Color3,
	lit: Color3
): number
	table.clear(flags)
	local glow = off:Lerp(lit, LiftRead.pulse(t, period))
	local unresolved = 0
	for strip in w.strips do
		local s = w.carOf(strip)
		if s == nil then
			unresolved += 1
		elseif w.wake.awake(s) then
			local on = flags[s]
			if on == nil then
				on = w.attr(s, held) == true
				flags[s] = on
			end
			local floor = w.attr(strip, ATTR.LiftFloor)
			if on and floor ~= nil and not w.standsAt(s, floor) then
				on = false
			end
			local colour = if on then glow else off
			if strip.Color ~= colour then
				strip.Color = colour
			end
		end
	end
	return unresolved
end

-- where a car's leaf stands shut (its Cab's CFrame times LiftShut), how far it is open at time t (only at one of its
-- LiftServes floors, when it has them) and whether its Cab is there to stand it by
local function carLeaf(
	w: LiftWorld.World,
	fracs: Frame,
	leaf: BasePart,
	first: CFrame,
	s: Instance,
	t: number
): (CFrame, number, boolean)
	local parent = leaf.Parent
	local cab = if parent ~= nil and parent:IsA(N.Class.Model) then (parent :: Model).PrimaryPart else nil
	local offset = w.attr(leaf, ATTR.LiftShut)
	local shut = if cab ~= nil and offset ~= nil then cab.CFrame * offset else first
	local serves = w.attr(leaf, ATTR.LiftServes)
	if serves == nil or (not w.attr(s, ATTR.Riding) and w.listed(serves, w.attr(s, ATTR.Floor))) then
		return shut, fracOf(w, fracs, s, t), cab ~= nil
	end
	return shut, 0, cab ~= nil
end

-- the leaves of the awake cars at time t; the number of leaves that could not be drawn yet
local function doorStep(w: LiftWorld.World, fracs: Frame, t: number): number
	table.clear(fracs)
	local unresolved = 0
	for leaf, first in w.leaves do
		local s = w.carOf(leaf)
		if s == nil then
			unresolved += 1
		elseif w.wake.awake(s) then
			local slide = w.attr(leaf, ATTR.LiftSlide)
			if slide ~= nil then
				local floor = w.attr(leaf, ATTR.LiftFloor)
				local shut, f = first, 0
				if floor ~= nil then
					if w.standsAt(s, floor) then
						f = fracOf(w, fracs, s, t)
					end
				else
					local placed: boolean
					shut, f, placed = carLeaf(w, fracs, leaf, first, s, t)
					if not placed then
						unresolved += 1
					end
				end
				local goal = shut + slide * f
				if leaf.CFrame ~= goal then
					leaf.CFrame = goal
				end
			end
		end
	end
	return unresolved
end

function LiftDoors.new(w: LiftWorld.World): Doors
	local held, period = w.cfg(CONFIG.HeldAttribute), w.cfg(CONFIG.HeldPulse)
	local off: Color3, lit: Color3 = w.cfg(CONFIG.HeldOff), w.cfg(CONFIG.HeldLit)
	local fracs: Frame, flags: Flags = {}, {}
	return {
		step = function(t: number): number
			return doorStep(w, fracs, t)
		end,
		held = function(t: number): number
			return heldStep(w, held, flags, t, period, off, lit)
		end,
	}
end

return table.freeze(LiftDoors)
