--!strict
-- A moving lift's glide on each client (a part of LiftClient, over LiftWorld; brief 82; docs/ops/rules.md "A moving
-- object moves as one unit"). Each car state whose Kind is Config's Moving (Kit.Lifts.Kind.Moving) is watched; while it
-- rides with GlideFrom and GlideTo (the server's: its car model's pivot at the ride's start and end, from RideStart to
-- RideEnd), each step sets the car's Cab (Workspace.<Config's Folder>.<the state's name>'s PrimaryPart) where the
-- model's pivot is GlideFrom:Lerp(GlideTo, Glide.at(t - RideT0, RideDuration, GlideSoft)), and the Cab's
-- AssemblyLinearVelocity to the glide's (the travel times Glide.speed), so a rider standing in it rides with it. It
-- moves the Cab alone: the car is one assembly, every part but the Cab and its leaves welded to the Cab (the server's
-- LiftBanks), and its leaves, their own assemblies, LiftDoors sets from the Cab's CFrame later in the same frame
-- (LiftClient steps the glide first). The server leaves the car at its start floor until RideEnd, then sets it at
-- GlideTo; as the ride ends here the Cab is set at its last GlideTo and stilled. Client-side only, so nothing
-- replicates.
--
--   LiftGlide.new(world) -> Gliding   gliding.step(t): each frame (LiftClient's RenderStepped, before the doors), the
--       moving cars at server time t. A car model (or its Cab) not found as its ride starts is warned once per car and
--       skipped for that ride
-- State: the moving cars' states, and each gliding car's Cab, the Cab's place in the model's pivot frame and last
--   GlideTo, held in the Gliding it was made for and written only here. The car states' watch is the session's
--   (world.own).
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
-- a gliding car: its Cab (the assembly's root), the Cab's place in the model's pivot frame and where its ride ends (a
-- model pivot)
type Ride = { cab: BasePart, offset: CFrame, to: CFrame }
-- the watched cars and their rides
type Cars = { states: { Instance }, rides: { [Instance]: Ride }, warned: { [string]: boolean } }

-- warns once per car that it does not glide here
local function skip(cars: Cars, name: string, why: string)
	if not cars.warned[name] then
		cars.warned[name] = true
		warn("LiftGlide: " .. why .. " for " .. name .. "; it does not glide here")
	end
end

-- the car of state s as its ride starts: its Cab and the Cab's offset from the model's pivot; or nil
local function begin(w: World, cars: Cars, s: Instance, to: CFrame): Ride?
	local folder = workspace:FindFirstChild(w.cfg(CONFIG.Folder))
	local found = if folder ~= nil then folder:FindFirstChild(s.Name) else nil
	if found == nil or not found:IsA(N.Class.Model) then
		skip(cars, s.Name, "no car model")
		return nil
	end
	local model = found :: Model
	local cab = model.PrimaryPart
	if cab == nil then
		skip(cars, s.Name, "no Cab")
		return nil
	end
	return { cab = cab, offset = model:GetPivot():ToObjectSpace(cab.CFrame), to = to }
end

-- the car's Cab (its assembly with it) at the model pivot `pivot`, moving at v
local function place(ride: Ride, pivot: CFrame, v: Vector3)
	ride.cab.CFrame = pivot * ride.offset
	ride.cab.AssemblyLinearVelocity = v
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
		local v = ((to :: CFrame).Position - (from :: CFrame).Position) * Glide.speed(t - t0, d, soft)
		place(gliding, (from :: CFrame):Lerp(to, Glide.at(t - t0, d, soft)), v)
	elseif ride ~= nil then
		cars.rides[s] = nil
		if ride.cab.Parent ~= nil then
			place(ride, ride.to, Vector3.zero)
		end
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
