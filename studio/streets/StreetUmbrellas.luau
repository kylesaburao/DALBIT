--!strict
-- The walkers in rain at the street (brief 34; design note items 11 and 12), the runtime over StreetRain: the rain at
-- the street is the rain up top (ReplicatedStorage.DalbitSky.RainLevel on SkySync's shower, the one formula every
-- reader uses). While its level is at or over StreetLifeConfig.Rain.WetFrom, a walker that carries an umbrella
-- (StreetRain.carries) holds one (StreetProps.umbrella) and plays UmbrellaWalk while it moves; the rest play
-- HandOverHeadWalk while they move and walk at StreetLifeConfig.Rain.Hurry times the plan's pace. Both walks play over
-- the body's own walk (Action priority, not NpcBody's action, so the legs keep NpcBody's stride); an empty id leaves
-- the plain walk, the umbrella still shown (its pole then up beside the arm). When the rain stops the umbrellas go
-- and the walks stop.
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
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local NpcBody = require(ServerScriptService:WaitForChild(N.Module.Npcs):WaitForChild(N.Module.NpcBody)) :: NpcBodyApi

type Npc = StreetGuests.Guest
-- a dressed body: its rain walk (nil with no upload) and its umbrella (nil for one that hurries)
type Dressed = { track: AnimationTrack?, prop: Model? }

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

local function undress(self: Umbrellas, npc: Npc, d: Dressed)
	local track = d.track
	if track ~= nil then
		track:Stop()
	end
	local prop = d.prop
	if prop ~= nil then
		prop:Destroy()
	end
	self.dressed[npc] = nil
end

local function dress(self: Umbrellas, npc: Npc, pick: number, carries: boolean): Dressed
	local id = if carries then C.Anim.UmbrellaWalk else C.Anim.HandOverHeadWalk
	local track: AnimationTrack? = NpcBody.loadTrack(npc.animator, id, Enum.AnimationPriority.Action, true)
	local d: Dressed = { track = track }
	if carries then
		local prop, why = StreetProps.umbrella(npc.model, pick, track ~= nil)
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
	if track ~= nil then
		local v = npc.root.AssemblyLinearVelocity
		local moving = Vector3.new(v.X, 0, v.Z).Magnitude > Kit.Npc.MovingSpeed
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
