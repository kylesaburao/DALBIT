--!strict
-- Offline world for tests/skycar_pilot_glue.luau. Execute the recovery module
-- with deferred stands, a controllable clock and explicit server physics answers.
local SkyCarPath = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPath")
local SkyCarPilotNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilots = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")
local SkyCarTypes = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")
local SkyCarPilotPlace = require("../SkyCarPilotPlace")
type Vec = SkyCarTypes.Vec
local V = SkyCarVec
local SIDE = V.new(1, 0, 0)
local function new(
	Kit: any,
	recoverySrc: string,
	reg: SkyCarPilots.Registry,
	VIP: SkyCarPilots.Ctx,
	T0: number,
	n: number,
	HOME: SkyCarTypes.Pad,
	CAR_SIZE: Vec
)
	local C, F = Kit.SkyCar, Kit.SkyCar.Flight
	local id = assert(SkyCarPilots.carOf(reg, VIP.player))
	local function position(p: Vec)
		return vector.create(p.x, p.y, p.z)
	end
	local world: any = {
		floor = false,
		clear = true,
		headroom = true,
		low = false,
		casts = 0,
		stood = 0,
		done = 0,
		time = T0,
		pending = {},
		standing = {},
		warnings = {},
		pads = {},
	}
	local car: any = {
		id = id,
		owner = VIP.player,
		model = { Parent = true, SetAttribute = function() end },
		seats = {},
		occupants = {},
		restLook = SIDE,
		root = { Position = vector.create(0, F.HeightProbe + F.ExitDrop, 0), CFrame = {} },
	}
	local function sit(_: any, i: number, h: any, valid: () -> boolean)
		if valid() then
			car.seats[i].Occupant = h
			car.occupants[i] = h
			h.SeatPart = car.seats[i]
		end
	end
	for i = 1, C.Seats do
		car.seats[i] = {}
		if i <= n then
			local m: any = {
				Parent = true,
				IsA = function()
					return true
				end,
			}
			local h: any = { Parent = m, Health = 1, HipHeight = 0, RootPart = { Size = vector.zero } }
			m.FindFirstChildOfClass = function()
				return h
			end
			sit(car, i, h, function()
				return true
			end)
		end
	end
	local glue: any = {
		state = { reg = reg, cars = { [id] = car }, size = position(CAR_SIZE) },
		probe = {
			low = function()
				return world.low
			end,
			deep = function(p: any)
				world.casts += 1
				return if world.floor or (world.approach and p.Y == HOME.pos.y)
					then vector.create(p.X, world.deck or 0, p.Z)
					else nil
			end,
		},
		now = function()
			return world.time
		end,
	}
	local function fire(event: SkyCarPilots.PilotEvent, context: SkyCarPilots.Ctx)
		local effects, reason = SkyCarPilots.fire(reg, event, context, world.time)
		assert(reason == nil, reason)
		for _, effect in effects do
			if effect.kind == SkyCarPilots.Out.FlyOff then
				world.done += 1
			end
		end
	end
	glue.fire = fire
	local function place(m: any, cf: any, _keep: any, guard: any)
		local h = m:FindFirstChildOfClass()
		assert(guard.valid(), "unsafe free")
		for i, seat in car.seats do
			if seat.Occupant == h then
				seat.Occupant = nil
				car.occupants[i] = nil
			end
		end
		h.SeatPart = nil
		table.insert(world.pending, function()
			local valid = guard.valid()
			if valid then
				h.RootPart.Position = cf
				world.stood += 1
			end
			guard.done(valid)
		end)
	end
	local shared = "../../ReplicatedStorage/"
	local modules: { [string]: any } = {
		[shared .. "DalbitShared/Kit"] = Kit,
		[shared .. "DalbitShared/SayOnce"] = require("../../../ReplicatedStorage/DalbitShared/SayOnce"),
		[shared .. "DalbitSkyCar/SkyCarNames"] = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarNames"),
		[shared .. "DalbitSkyCar/SkyCarPilotNames"] = SkyCarPilotNames,
		[shared .. "DalbitSkyCar/SkyCarPilots"] = SkyCarPilots,
		[shared .. "DalbitSkyCar/SkyCarPath"] = SkyCarPath,
		[shared .. "DalbitSkyCar/SkyCarTypes"] = SkyCarTypes,
		[shared .. "DalbitSkyCar/SkyCarVec"] = V,
		["./SkyCarCabin"] = {
			vec = function(p: any)
				return V.new(p.X, p.Y, p.Z)
			end,
			standing = function()
				return world.standing
			end,
			EXIT_CLEAR = C.ExitGap / 2,
		},
		["./SkyCarPilotCars"] = {
			aboard = function()
				return table.clone(car.occupants)
			end,
			passengers = function()
				return #car.occupants
			end,
		},
		["./SkyCarCar"] = {
			restFrame = function()
				return {}
			end,
		},
		["./SkyCarPilotPlace"] = SkyCarPilotPlace,
		["./SkyCarPilotSeats"] = {
			sit = sit,
			prompts = function(_: any, on: boolean)
				world.prompts = on
			end,
		},
		["./SkyCarPilotFlights"] = {
			hold = function() end,
			heldFrame = function()
				return car.root.CFrame
			end,
			here = function()
				return SkyCarPilotPlace.spotPad(
					V.new(car.root.Position.X, car.root.Position.Y, car.root.Position.Z),
					car.restLook,
					C
				)
			end,
			recover = function(_: any, plan: any, now: number, vertical: boolean, clear: any)
				car.flight = { plan = plan, now = now, vertical = vertical, clear = clear }
			end,
		},
		["./SkyCarLanding"] = {
			vector = position,
			pads = function()
				return world.pads
			end,
			exits = function(_: any, _car: any, _frame: any, count: number): { { floor: Vec } }?
				if not (world.floor or world.approach) or not world.headroom then
					return nil
				end
				local exits = {}
				for i = 1, count do
					table.insert(exits, { floor = V.new(C.ExitGap * i, 0, 0) })
				end
				return exits
			end,
			valid = function()
				return world.floor and world.headroom
			end,
			clear = function(pathGlue: any, _car: any, path: { Vec }, heading: Vec?)
				assert(pathGlue == glue and #path >= 2, "missing sweep")
				return world.clear and (heading ~= nil or world.turnCeiling == nil or path[1].y < world.turnCeiling)
			end,
		},
		LiftBodies = {
			place = place,
			rootOf = function(m: any)
				return m:FindFirstChildOfClass()
			end,
		},
	}
	local env: { [string]: any } = {
		math = math,
		table = table,
		next = next,
		tostring = tostring,
		pcall = pcall,
		warn = function(message: string)
			table.insert(world.warnings, message)
		end,
		CFrame = {
			new = function(p: any)
				return p
			end,
		},
		Vector3 = { yAxis = vector.create(0, 1, 0) },
		game = {
			GetService = function()
				return {
					DalbitLifts = { LiftBodies = "LiftBodies" },
					GetPlayerFromCharacter = function()
						return nil
					end,
				}
			end,
		},
		require = function(name: string)
			return assert(modules[name], name)
		end,
	}
	local chunk = assert(loadstring(recoverySrc))
	setfenv(chunk, env)
	local recovery = chunk()
	world.car = car
	world.state = glue.state
	world.exit = function()
		return recovery.exit(glue, car, car.occupants[1])
	end
	world.disconnect = function()
		fire(SkyCarPilots.Event.OwnerLeft, { player = VIP.player })
		recovery.begin(car, true)
	end
	world.start = function(dismiss: boolean)
		if dismiss then
			fire(
				SkyCarPilots.Event.SendAway,
				{ player = VIP.player + 1, car = id, access = { staff = true, vip = false } }
			)
		else
			fire(SkyCarPilots.Event.PilotLeft, { player = VIP.player, car = id, riders = n, high = true })
		end
		recovery.begin(car, dismiss)
	end
	world.tick = function()
		world.time += 1
		recovery.tick(glue, car)
	end
	world.record = function()
		return SkyCarPilots.car(reg, id)
	end
	return world
end

return new
