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
--   LiftDoors.new(world) -> Doors   doors.step(t): the leaves at server time t; doors.held(t): the held strips; each
--       part set only when it changes
-- Types: Doors.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftDoors. Mirror of studio/lifts/client/LiftDoors.luau in the project
-- folder.
local N = require("./LiftNames")
local LiftRead = require("./LiftRead")
local LiftWorld = require("./LiftWorld")

local ATTR, CONFIG = N.Attr, N.Config

local LiftDoors = {}

export type Doors = { step: (t: number) -> (), held: (t: number) -> () }

-- the held strips at time t: each pulses while its car is held (and, at a landing, stands there), else HeldOff
local function heldStep(w: LiftWorld.World, t: number, held: string, period: number, off: Color3, lit: Color3)
	local glow = off:Lerp(lit, LiftRead.pulse(t, period))
	for strip in w.strips do
		local s = w.carOf(strip)
		local on = s ~= nil and w.attr(s, held) == true
		local floor = w.attr(strip, ATTR.LiftFloor)
		if on and floor ~= nil and not w.standsAt(s :: Instance, floor) then
			on = false
		end
		local colour = if on then glow else off
		if strip.Color ~= colour then
			strip.Color = colour
		end
	end
end

-- where a car's leaf stands shut (its Cab's CFrame times LiftShut) and how far it is open at time t (only at one of
-- its LiftServes floors, when it has them)
local function carLeaf(w: LiftWorld.World, leaf: BasePart, first: CFrame, s: Instance, t: number): (CFrame, number)
	local parent = leaf.Parent
	local cab = if parent ~= nil and parent:IsA(N.Class.Model) then (parent :: Model).PrimaryPart else nil
	local offset = w.attr(leaf, ATTR.LiftShut)
	local shut = if cab ~= nil and offset ~= nil then cab.CFrame * offset else first
	local serves = w.attr(leaf, ATTR.LiftServes)
	if serves == nil or (not w.attr(s, ATTR.Riding) and w.listed(serves, w.attr(s, ATTR.Floor))) then
		return shut, w.doorFrac(s, t)
	end
	return shut, 0
end

local function doorStep(w: LiftWorld.World, t: number)
	for leaf, first in w.leaves do
		local s = w.carOf(leaf)
		local slide = w.attr(leaf, ATTR.LiftSlide)
		if s ~= nil and slide ~= nil then
			local floor = w.attr(leaf, ATTR.LiftFloor)
			local shut, f = first, 0
			if floor ~= nil then
				if w.standsAt(s, floor) then
					f = w.doorFrac(s, t)
				end
			else
				shut, f = carLeaf(w, leaf, first, s, t)
			end
			local goal = shut + slide * f
			if leaf.CFrame ~= goal then
				leaf.CFrame = goal
			end
		end
	end
end

function LiftDoors.new(w: LiftWorld.World): Doors
	local held, period = w.cfg(CONFIG.HeldAttribute), w.cfg(CONFIG.HeldPulse)
	local off: Color3, lit: Color3 = w.cfg(CONFIG.HeldOff), w.cfg(CONFIG.HeldLit)
	return {
		step = function(t: number)
			doorStep(w, t)
		end,
		held = function(t: number)
			heldStep(w, t, held, period, off, lit)
		end,
	}
end

return table.freeze(LiftDoors)
