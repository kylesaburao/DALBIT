--!strict
-- The walkers in rain at the street (brief 34; design note items 11 and 12), the runtime over StreetRain: the rain at
-- the street is the rain up top (ReplicatedStorage.DalbitSky.RainLevel on SkySync's shower, the one formula every
-- reader uses). While its level is at or over StreetLifeConfig.Rain.WetFrom, a walker that carries an umbrella
-- (StreetRain.carries) holds one (StreetProps.umbrella) and plays UmbrellaWalk while it moves; the rest play
-- HandOverHeadWalk while they move and walk at StreetLifeConfig.Rain.Hurry times the plan's pace. Both walks play over
-- the body's own walk (Action priority, not NpcBody's action, so the legs keep NpcBody's stride); an empty id leaves
-- the plain walk, the umbrella still shown (its pole then up beside the arm). When the rain stops the umbrellas go
-- and the walks stop. With the clients playing the NPCs' animation (NpcAnimSlots.enabled) the walk is a looped record
-- on the body's Over slot, published while the walker moves and stopped when it stands or the rain ends, and the
-- server loads no track for it; with the switch off the walk is a track on the body's Animator, as always.
--
--   StreetUmbrellas.new()          -- the rain's state for the Streets script, which owns it:
--     :sync(now)                   -- read the rain level at server time now (once each pass)
--     :apply(npc, pick, carries)   -- bring one body to the rain: its umbrella (canopy pick) and its walk, by whether
--                                  -- it carries one and whether it moves (its root's flat speed over Kit.Npc's
--                                  -- MovingSpeed)
--     :pace(base, carries)         -- the walking speed for a walker's next piece (StreetRain.pace)
-- State: the object owns the rain flag and one record per body it has dressed (a removed body's is dropped at the next
-- sync), and the warnings it has given; nothing else reads or writes them.
-- Mirror of studio/streets/StreetUmbrellas.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local C = require("./StreetLifeConfig")
local StreetRain = require("./StreetRain")
local StreetProps = require("./StreetProps")
local StreetGuests = require("./StreetGuests")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type RainLevelApi = typeof(require(ReplicatedStorage.DalbitSky.RainLevel))
type NpcAnimSlotsApi = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimSlots))
type NpcAnimNamesApi = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimNames))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcBody = require(DalbitNpcs:WaitForChild(N.Module.NpcBody)) :: NpcBodyApi
local NpcAnimSlots = require(DalbitNpcs:WaitForChild(N.Module.NpcAnimSlots)) :: NpcAnimSlotsApi
local NpcAnimNames = require(DalbitNpcs:WaitForChild(N.Module.NpcAnimNames)) :: NpcAnimNamesApi

type Npc = StreetGuests.Guest
-- a dressed body: its rain walk (a track, nil with no upload or when the Over slot carries it) and its umbrella (nil
-- for one that hurries); id is the walk's animation id, slotted whether the Over slot plays it
type Dressed = { id: number, slotted: boolean, track: AnimationTrack?, prop: Model? }

local StreetUmbrellas = {}
StreetUmbrellas.__index = StreetUmbrellas

export type Umbrellas = typeof(setmetatable(
	{} :: {
		wet: boolean,
		dressed: { [Npc]: Dressed },
		warned: { [string]: boolean },
		rainLevel: RainLevelApi?,
		looked: boolean,
	},
	StreetUmbrellas
))

local function warnOnce(self: Umbrellas, reason: string, message: string)
	if self.warned[reason] ~= true then
		self.warned[reason] = true
		warn("StreetUmbrellas: " .. message)
	end
end

function StreetUmbrellas.new(): Umbrellas
	local self = setmetatable({
		wet = false,
		dressed = {} :: { [Npc]: Dressed },
		warned = {} :: { [string]: boolean },
		rainLevel = nil :: RainLevelApi?,
		looked = false,
	}, StreetUmbrellas)
	local missing = StreetRain.missing({
		UmbrellaWalk = C.Anim.UmbrellaWalk,
		HandOverHeadWalk = C.Anim.HandOverHeadWalk,
	})
	if #missing > 0 then
		warn(
			"StreetUmbrellas: no animation uploaded yet for "
				.. table.concat(missing, ", ")
				.. "; the rain shows without it"
		)
	end
	return self
end

-- the sky's rain formula (ReplicatedStorage.DalbitSky.RainLevel), found once the sky has it; nil while absent (dry)
local function rainLevel(self: Umbrellas): RainLevelApi?
	if not self.looked then
		local sky = ReplicatedStorage:FindFirstChild(N.Module.Sky)
		local module = if sky ~= nil then sky:FindFirstChild(N.Module.RainLevel) else nil
		if module ~= nil and module:IsA(N.Class.ModuleScript) then
			self.looked = true
			local ok, m = pcall(require, module)
			if ok then
				self.rainLevel = m :: RainLevelApi
			else
				warn("StreetUmbrellas: the sky's rain level failed to load, so the street stays dry: " .. tostring(m))
			end
		end
	end
	return self.rainLevel
end

function StreetUmbrellas.sync(self: Umbrellas, now: number)
	local level = rainLevel(self)
	local sync = ReplicatedStorage:FindFirstChild(N.Inst.SkySync)
	self.wet = level ~= nil and sync ~= nil and StreetRain.wet(level(sync, now), C.Rain.WetFrom)
	-- a removed body's record goes
	for npc in self.dressed do
		if npc.model.Parent == nil then
			self.dressed[npc] = nil
		end
	end
end

-- whether the body's Over slot holds this walk (a house guest handed over may carry a Life overlay there, which is not
-- the umbrella's to stop)
local function overIsMine(npc: Npc, d: Dressed): boolean
	local body = NpcAnimSlots.forModel(npc.model)
	local rec = if body ~= nil then NpcAnimSlots.record(body, NpcAnimNames.Slot.Over) else nil
	return rec ~= nil and rec.id == d.id and rec.looped
end

local function undress(self: Umbrellas, npc: Npc, d: Dressed)
	local track = d.track
	if track ~= nil then
		track:Stop()
	end
	if d.slotted then
		local body = NpcAnimSlots.forModel(npc.model)
		if body ~= nil and overIsMine(npc, d) then
			NpcAnimSlots.stop(body, NpcAnimNames.Slot.Over, Kit.Npc.Fade)
		end
	end
	local prop = d.prop
	if prop ~= nil then
		prop:Destroy()
	end
	self.dressed[npc] = nil
end

local function dress(self: Umbrellas, npc: Npc, pick: number, carries: boolean): Dressed
	local id = if carries then C.Anim.UmbrellaWalk else C.Anim.HandOverHeadWalk
	local slotted = NpcAnimSlots.enabled() and NpcAnimSlots.forModel(npc.model) ~= nil
	local track: AnimationTrack? = if slotted
		then nil
		else NpcBody.loadTrack(npc.animator, id, Enum.AnimationPriority.Action, true)
	local d: Dressed = { id = id, slotted = slotted, track = track }
	if carries then
		local prop, why = StreetProps.umbrella(npc.model, pick, if slotted then id ~= 0 else track ~= nil)
		if prop == nil then
			warnOnce(self, "Umbrella", "a walker has no umbrella: " .. tostring(why))
		end
		d.prop = prop
	end
	self.dressed[npc] = d
	return d
end

function StreetUmbrellas.apply(self: Umbrellas, npc: Npc, pick: number, carries: boolean)
	local d = self.dressed[npc]
	if not self.wet then
		if d ~= nil then
			undress(self, npc, d)
		end
		return
	end
	if d == nil then
		d = dress(self, npc, pick, carries)
	end
	local track = d.track
	local body = if d.slotted then NpcAnimSlots.forModel(npc.model) else nil
	if track == nil and (body == nil or d.id == 0) then
		return
	end
	local v = npc.root.AssemblyLinearVelocity
	local moving = Vector3.new(v.X, 0, v.Z).Magnitude > Kit.Npc.MovingSpeed
	if body ~= nil then
		local over = NpcAnimNames.Slot.Over
		local mine = overIsMine(npc, d)
		if moving and not mine then
			NpcAnimSlots.play(body, over, {
				id = d.id,
				clock = NpcAnimNames.Clock.Server,
				start = workspace:GetServerTimeNow(),
				rate = 1,
				looped = true,
				priority = NpcAnimNames.Priority.Action,
				fade = Kit.Npc.Fade,
			})
		elseif not moving and mine then
			NpcAnimSlots.stop(body, over, Kit.Npc.Fade)
		end
	elseif track ~= nil then
		if moving and not track.IsPlaying then
			track:Play(Kit.Npc.Fade)
		elseif not moving and track.IsPlaying then
			track:Stop(Kit.Npc.Fade)
		end
	end
end

function StreetUmbrellas.pace(self: Umbrellas, base: number, carries: boolean): number
	return StreetRain.pace(base, self.wet, carries, C.Rain.Hurry)
end

return StreetUmbrellas
