--!strict
-- A moving lift's glide on each client (a part of LiftClient, over LiftWorld; brief 82). Each car state whose Kind is
-- Config's Moving (Kit.Lifts.Kind.Moving) is watched; while it rides with GlideFrom and GlideTo (the server's, from
-- RideStart to RideEnd), each step places its car model (Workspace.<Config's Folder>.<the state's name>) at
-- GlideFrom:Lerp(GlideTo, Glide.at(t - RideT0, RideDuration, GlideSoft)) by PivotTo, and gives its parts the glide's
-- velocity (the travel times Glide.speed), so a rider standing in it rides with it. The server leaves the car at its
-- start floor until RideEnd, then sets it at GlideTo; as the ride ends here the car is set at its last GlideTo and its
-- parts stilled. Client-side CFrames and velocities only, so nothing replicates. The car's leaves (LiftDoors: its Cab's
-- CFrame times LiftShut) are parts of the model, so they move with it.
--
--   LiftGlide.new(world) -> Gliding   gliding.step(t): each PreSimulation (LiftClient), the moving cars at server time
--       t. A car model not found as its ride starts is warned once per car and skipped for that ride
-- State: the moving cars' states, and each gliding car's model, parts and last GlideTo, held in the Gliding it was made
--   for and written only here. The car states' watch is the session's (world.own).
-- Types: Gliding.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftGlide. Mirror of studio/lifts/client/LiftGlide.luau in the project
-- folder.
local N = require("./LiftNames")
local Glide = require("./Glide")
local LiftWorld = require("./LiftWorld")

local ATTR, CONFIG = N.Attr, N.Config

local LiftGlide = {}

export type Gliding = { step: (t: number) -> () }
type World = LiftWorld.World
-- a gliding car: its model, the parts given the glide's velocity, and where its ride ends
type Ride = { model: Model, parts: { BasePart }, to: CFrame }
-- the watched cars and their rides
type Cars = { states: { Instance }, rides: { [Instance]: Ride }, warned: { [string]: boolean } }

-- the car model of state s as its ride starts, with its parts, or nil (warned once per car)
local function begin(w: World, cars: Cars, s: Instance, to: CFrame): Ride?
	local folder = workspace:FindFirstChild(w.cfg(CONFIG.Folder))
	local found = if folder ~= nil then folder:FindFirstChild(s.Name) else nil
	if found == nil or not found:IsA(N.Class.Model) then
		if not cars.warned[s.Name] then
			cars.warned[s.Name] = true
			warn("LiftGlide: no car model for " .. s.Name .. "; it does not glide here")
		end
		return nil
	end
	local model = found :: Model
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA(N.Class.BasePart) then
			table.insert(parts, d :: BasePart)
		end
	end
	return { model = model, parts = parts, to = to }
end

-- the car's parts given velocity v
local function move(ride: Ride, v: Vector3)
	for _, part in ride.parts do
		part.AssemblyLinearVelocity = v
	end
end

-- car state s at server time t: placed along its glide while it rides, set at its ride's end and stilled as it stops
local function stepCar(w: World, cars: Cars, s: Instance, t: number)
	local from, to = w.attr(s, ATTR.GlideFrom), w.attr(s, ATTR.GlideTo)
	local t0, d, soft = w.attr(s, ATTR.RideT0), w.attr(s, ATTR.RideDuration), w.attr(s, ATTR.GlideSoft)
	local ride = cars.rides[s]
	if w.attr(s, ATTR.Riding) == true and from ~= nil and to ~= nil and t0 ~= nil and d ~= nil and soft ~= nil then
		local gliding = if ride ~= nil then ride else begin(w, cars, s, to)
		if gliding == nil then
			return
		end
		cars.rides[s] = gliding
		gliding.to = to
		gliding.model:PivotTo((from :: CFrame):Lerp(to, Glide.at(t - t0, d, soft)))
		move(gliding, ((to :: CFrame).Position - (from :: CFrame).Position) * Glide.speed(t - t0, d, soft))
	elseif ride ~= nil then
		cars.rides[s] = nil
		if ride.model.Parent ~= nil then
			ride.model:PivotTo(ride.to)
		end
		move(ride, Vector3.zero)
	end
end

function LiftGlide.new(w: World): Gliding
	local moving = w.cfg(CONFIG.Moving)
	local cars: Cars = { states = {}, rides = {}, warned = {} }
	local function track(s: Instance)
		if w.attr(s, ATTR.Kind) == moving and table.find(cars.states, s) == nil then
			table.insert(cars.states, s)
		end
	end
	for _, s in w.cars:GetChildren() do
		track(s)
	end
	w.own(w.cars.ChildAdded:Connect(track))
	return {
		step = function(t: number)
			for _, s in cars.states do
				stepCar(w, cars, s, t)
			end
		end,
	}
end

return table.freeze(LiftGlide)
