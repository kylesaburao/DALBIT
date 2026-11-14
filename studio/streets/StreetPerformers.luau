--!strict
-- The street life's two posted NPCs (brief 34; design note items 14 to 16), the runtime over StreetActs. Each is a
-- shopkeeper to the Streets script (its look, spot and facing point, a body by the pedestrians' stream rule, anchored)
-- with its own work in place of the keepers' and a rule for when it may gain a body:
--   - the busker: on the moon pool's north stone strip (StreetLifeConfig.Busker.At, at the street's level), facing the
--     moon ring's centre (DistrictPlan PLACES.D.ring), with the guitar (StreetProps.guitar). It gains a body only while
--     it plays (StreetActs.plays: from dusk to late night on the sky's clock); while it plays GuitarStrum runs and its
--     root part's attribute Playing (StreetNames.Attr) is true. Its root part carries the tag StreetNames.Tag.Busker,
--     which b3's guitar sound finds. At late night it stops (Playing false, the strum off) and stands until the stream
--     lets it go. Passing walkers ask watch: one near the playing busker sometimes stops to watch it.
--   - the vendor: behind the counter of the market stall StreetLifeConfig.Vendor.Stall (DistrictPlan PLACES.market,
--     on the pit's level), its right hand over the griddle (StreetActs.griddle, StreetActs.stand), with the spatula and
--     the food on the griddle (StreetProps). About every Vendor.Gap seconds while a player is within Vendor.Near it
--     flips: GriddleFlip once (a Shot slot one-shot through NpcAnimSlots), the middle food piece tossed and turned over (TweenService) at the flick, the sizzle
--     (Vendor.SizzleId, none while 0) and one line in turn (Vendor.Lines) as a chat bubble through the staff's route
--     (ServerScriptService.DalbitNpcs.StaffSpeech, loaded on first need; no bubble, warned once, while it is absent).
-- Every animation id may be empty (0): the props still show, warned once at start.
--
--   StreetPerformers.new(deps)     -- the two, for the Streets script, which owns the object. deps: worldOf (a plan
--                                  -- { x, y, z } as a world point), nightLeft (Clubbers.nightLeft on the sky's clock)
--     .posts                       -- { Post }: the busker and the vendor, for the Streets script's keepers
--     :watch(at)                   -- for a walker standing at world point at: the busker's position and the seconds
--                                  -- to watch it for, or nil (it is not playing, too far, or the roll says walk on)
-- A Post: name, look, at and faces (plan { x, y, z }), work(npc, live) (runs on the body until live() is false) and
-- shown() (whether a body may be made now).
-- State: the object owns the busker's playing position (written by the busker's work), the loaded StaffSpeech, its
-- Random and the warnings it has given; nothing else reads or writes them.
-- Mirror of studio/streets/StreetPerformers.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local N = require("./StreetNames")
local C = require("./StreetLifeConfig")
local StreetActs = require("./StreetActs")
local StreetRain = require("./StreetRain")
local StreetProps = require("./StreetProps")
local StreetLooks = require("./StreetLooks")
local StreetStream = require("./StreetStream")
local StreetGuests = require("./StreetGuests")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
type NpcWalkApi = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))
type NpcAnimSlotsApi = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimSlots))
type NpcAnimNamesApi = typeof(require(ServerScriptService.DalbitNpcs.NpcAnimNames))
type StaffSpeechApi = typeof(require(ServerScriptService.DalbitNpcs.StaffSpeech))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local DalbitNpcs = ServerScriptService:WaitForChild(N.Module.Npcs)
local NpcBody = require(DalbitNpcs:WaitForChild(N.Module.NpcBody)) :: NpcBodyApi
local NpcWalk = require(DalbitNpcs:WaitForChild(N.Module.NpcWalk)) :: NpcWalkApi
local NpcAnimSlots = require(DalbitNpcs:WaitForChild(N.Module.NpcAnimSlots)) :: NpcAnimSlotsApi
local NpcAnimNames = require(DalbitNpcs:WaitForChild(N.Module.NpcAnimNames)) :: NpcAnimNamesApi

type Npc = StreetGuests.Guest
type Look = StreetLooks.Look
-- the slice of DistrictPlan this module reads
type Plan = {
	LEVELS: { street: number, sunken: number },
	PLACES: {
		D: { ring: { x: number, y: number }, tent: { post: number } },
		market: { stalls: { { number } }, faces: { string } },
	},
	GROUND: { D: { market: { counter_d: number, counter_h: number } } },
}
export type Post = {
	name: string,
	look: Look,
	at: { number },
	faces: { number },
	work: (npc: Npc, live: () -> boolean) -> (),
	shown: () -> boolean,
}
export type Deps = { worldOf: ({ number }) -> Vector3, nightLeft: () -> number? }

local DistrictPlan = require(ServerStorage:WaitForChild(N.Module.Context):WaitForChild(N.Module.DistrictPlan)) :: Plan

local StreetPerformers = {}
StreetPerformers.__index = StreetPerformers

export type Performers = typeof(setmetatable(
	{} :: {
		posts: { Post },
		playingAt: Vector3?,
		speech: StaffSpeechApi?,
		speechLoading: boolean,
		rng: Random,
		warned: { [string]: boolean },
		deps: Deps,
	},
	StreetPerformers
))

local B, V = C.Busker, C.Vendor
local TICK = Kit.Streets.Tick

local function warnOnce(self: Performers, reason: string, message: string)
	if self.warned[reason] ~= true then
		self.warned[reason] = true
		warn("StreetPerformers: " .. message)
	end
end

-- ---------------------------------------------------------------- the busker
local function buskerPlays(self: Performers): boolean
	local late = StreetActs.lateSpan(Kit.Atmosphere.Segments, Kit.Atmosphere.Night.to)
	return StreetActs.plays(self.deps.nightLeft(), late)
end

local function busk(self: Performers, npc: Npc, live: () -> boolean)
	local root = npc.root
	local guitar, why = StreetProps.guitar(npc.model)
	if guitar == nil then
		warnOnce(self, "Guitar", "the busker has no guitar: " .. tostring(why))
	end
	local strum: AnimationTrack? =
		NpcBody.loadTrack(npc.animator, C.Anim.GuitarStrum, Enum.AnimationPriority.Action, true)
	root:SetAttribute(N.Attr.Playing, false)
	CollectionService:AddTag(root, N.Tag.Busker)
	local playing = false
	while live() do
		local now = buskerPlays(self)
		if now ~= playing then
			playing = now
			root:SetAttribute(N.Attr.Playing, playing)
			NpcBody.setAction(npc, if playing then strum else nil)
		end
		self.playingAt = if playing then root.Position else nil
		NpcBody.animate(npc)
		task.wait(TICK)
	end
	self.playingAt = nil
end

function StreetPerformers.watch(self: Performers, at: Vector3): (Vector3?, number)
	local busker = self.playingAt
	if busker == nil then
		return nil, 0
	end
	if not StreetActs.watches((at - busker).Magnitude, self.rng:NextNumber(), B) then
		return nil, 0
	end
	return busker, StreetActs.between(B.Watch, self.rng:NextNumber())
end

-- ---------------------------------------------------------------- the vendor
-- StaffSpeech (the house's bubble route), loaded once in its own thread: it waits for the house life's modules
local function speech(self: Performers): StaffSpeechApi?
	if self.speech == nil and not self.speechLoading then
		self.speechLoading = true
		task.spawn(function()
			local ok, m = pcall(function()
				return require(DalbitNpcs:WaitForChild(N.Module.StaffSpeech)) :: StaffSpeechApi
			end)
			if ok then
				self.speech = m
			else
				warnOnce(self, "Speech", "the vendor has no chat bubbles: StaffSpeech failed to load: " .. tostring(m))
			end
		end)
	end
	return self.speech
end

-- toss the food piece at the flick: up turning half over, then down turned over (b1's GriddleFlip timing)
local function toss(piece: BasePart)
	local base = piece.CFrame
	local function at(rise: number, turn: number): CFrame
		return CFrame.new(base.Position + Vector3.new(0, rise, 0)) * CFrame.Angles(turn, 0, 0) * base.Rotation
	end
	local up = TweenService:Create(piece, TweenInfo.new(V.FlipUp, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = at(V.FlipRise, math.pi / 2),
	})
	local down = TweenService:Create(piece, TweenInfo.new(V.FlipDown, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = at(0, math.pi),
	})
	task.delay(V.FlipAt, function()
		if piece.Parent ~= nil then
			up:Play()
		end
	end)
	task.delay(V.FlipAt + V.FlipUp, function()
		if piece.Parent ~= nil then
			down:Play()
		end
	end)
end

-- one flip: the flip animation (a Shot slot one-shot for a body the slots know, else its loaded track), the food's
-- toss, the sizzle and the vendor's line
local function flip(self: Performers, npc: Npc, n: number, track: AnimationTrack?, food: { BasePart }, sizzle: Sound?)
	local slotted = NpcAnimSlots.forModel(npc.model)
	if slotted ~= nil then
		if C.Anim.GriddleFlip ~= 0 then
			NpcAnimSlots.shot(
				slotted,
				C.Anim.GriddleFlip,
				{ priority = NpcAnimNames.Priority.Action, fade = Kit.Npc.Fade }
			)
		end
	elseif track ~= nil then
		track:Play(Kit.Npc.Fade)
	end
	if #food > 0 then
		toss(food[1])
	end
	if sizzle ~= nil then
		sizzle:Play()
	end
	local say = speech(self)
	if say ~= nil then
		say.say(npc.model, N.Speech.Vendor, StreetActs.line(n, V.Lines))
	else
		warnOnce(self, "SpeechWait", "a vendor line skipped: StaffSpeech is not loaded yet")
	end
end

local function playerNear(at: Vector3): boolean
	local players: { { number } } = {}
	for _, root in NpcWalk.playerRoots() do
		local p = root.Position
		table.insert(players, { p.X, p.Y, p.Z })
	end
	return StreetStream.want({ { at.X, at.Y, at.Z } }, players, {}, V.Near, V.Near + 1)[1] == true
end

local function vend(self: Performers, npc: Npc, live: () -> boolean, cookTop: Vector3)
	local spatula, why = StreetProps.spatula(npc.model)
	if spatula == nil then
		warnOnce(self, "Spatula", "the vendor has no spatula: " .. tostring(why))
	end
	local food = StreetProps.food(CFrame.new(cookTop), npc.model)
	local sizzle: Sound? = nil
	if V.SizzleId ~= 0 and #food > 0 then
		local s = Instance.new("Sound")
		s.Name = N.Prop.Sizzle
		s.SoundId = "rbxassetid://" .. V.SizzleId
		s.Volume = V.SizzleVolume
		s.RollOffMaxDistance = V.SizzleReach
		s.Parent = food[1]
		sizzle = s
	end
	local track: AnimationTrack? = if NpcAnimSlots.forModel(npc.model) == nil
		then NpcBody.loadTrack(npc.animator, C.Anim.GriddleFlip, Enum.AnimationPriority.Action, false)
		else nil
	local n = 0
	local nextAt = StreetActs.nextAt(os.clock(), 0, V.Jitter, self.rng:NextNumber())
	while live() do
		if os.clock() >= nextAt and playerNear(npc.root.Position) then
			n += 1
			flip(self, npc, n, track, food, sizzle)
			nextAt = StreetActs.nextAt(os.clock(), V.Gap, V.Jitter, self.rng:NextNumber())
		end
		NpcBody.animate(npc)
		task.wait(TICK)
	end
end

-- ---------------------------------------------------------------- the posts
local function vendorPost(self: Performers): Post
	local M = DistrictPlan.PLACES.market
	local stall = M.stalls[V.Stall]
	local south = M.faces[V.Stall] == N.Face.South
	local floor = DistrictPlan.LEVELS.sunken
	local cook, backY = StreetActs.griddle(stall, {
		post = DistrictPlan.PLACES.D.tent.post,
		counterD = DistrictPlan.GROUND.D.market.counter_d,
		counterH = DistrictPlan.GROUND.D.market.counter_h,
		topT = Kit.Detail.TOP_T,
		floor = floor,
	}, south)
	local at, faces = StreetActs.stand(cook, backY, south, V.HandSide * Kit.Npc.NpcScale, V.StandBack, floor)
	local cookTop = self.deps.worldOf(cook)
	return {
		name = N.Prop.Vendor,
		look = StreetLooks.PERFORMERS.vendor,
		at = at,
		faces = faces,
		work = function(npc: Npc, live: () -> boolean)
			vend(self, npc, live, cookTop)
		end,
		shown = function(): boolean
			return true
		end,
	}
end

local function buskerPost(self: Performers): Post
	local street = DistrictPlan.LEVELS.street
	local ring = DistrictPlan.PLACES.D.ring
	return {
		name = N.Prop.Busker,
		look = StreetLooks.PERFORMERS.busker,
		at = { B.At[1], B.At[2], street },
		faces = { ring.x, ring.y, street },
		work = function(npc: Npc, live: () -> boolean)
			busk(self, npc, live)
		end,
		shown = function(): boolean
			return buskerPlays(self)
		end,
	}
end

function StreetPerformers.new(deps: Deps): Performers
	local self = setmetatable({
		posts = {},
		playingAt = nil :: Vector3?,
		speech = nil :: StaffSpeechApi?,
		speechLoading = false,
		rng = Random.new(),
		warned = {},
		deps = deps,
	}, StreetPerformers)
	self.posts = { buskerPost(self), vendorPost(self) }
	local missing = StreetRain.missing({ GuitarStrum = C.Anim.GuitarStrum, GriddleFlip = C.Anim.GriddleFlip })
	if #missing > 0 then
		warn(
			"StreetPerformers: no animation uploaded yet for "
				.. table.concat(missing, ", ")
				.. "; the props show without it"
		)
	end
	if V.SizzleId == 0 then
		warn(
			"StreetPerformers: no sizzle sound chosen yet (StreetLifeConfig.Vendor.SizzleId); the vendor flips silently"
		)
	end
	return self
end

return StreetPerformers
