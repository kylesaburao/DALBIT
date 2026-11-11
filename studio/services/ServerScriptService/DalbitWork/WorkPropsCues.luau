--!strict
-- WorkPropsCues: the sounds and motion of the shared work props (brief 61 item 88, mech-design.md section 3, "THE LINE's
-- timing in the world" and "Marks"), Roblox glue over WorkPropsRules' pure cues. Everyone near hears and sees them: the
-- props are the server's. ModuleScript at ServerScriptService.DalbitWork.WorkPropsCues.
--
--   WorkPropsCues.new(ctx) -> Cues   ctx: { Kit, say }
--   cues.hold(vessel, lid, prop, now)   a held step's pot from the server's hold begin (prop.holdAt): bubbling builds and the
--                                    simmer loop rises in pitch to greenFrom, the lid rattles once at greenFrom (its sound
--                                    and a WorkPropsConfig.Hold.Rattle degree tilt), the steam thickens past greenTo and it
--                                    hisses past amberTo (LineConfig.Holds' band of prop.step)
--   cues.griddle(piece) -> Sound?    FLIP's piece's sizzle loop, the house sizzle's
--   cues.flip(piece, sizzle, prop, now, cut)   the piece browned by WorkPropsRules.flipLook (FoodModels.tone of the cut)
--                                    and its sizzle sharpened as it browns
--   cues.knock(parent), cues.chime(parent)   SLICE's board knock and a PERFECT dish's chime (WorkGearConfig.Sounds)
-- Sounds: the house's (Kit.Sound.Assets: the sizzle loops, Kit.Sound.Sizzle) and the new ones in WorkGearConfig.Sounds,
-- whose nil slot is skipped with one warning. Every sound rolls off as the grill tables' sizzle (Kit.Sound.Sizzle's near
-- and far). Delayed cues act only while their prop stands. Types: Ctx, Cues.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local FoodModels = require(ReplicatedStorage.DalbitFood.FoodModels)
local LineConfig = require(ReplicatedStorage.DalbitLine.LineConfig)
local WorkGearConfig = require(ReplicatedStorage.DalbitWork.WorkGearConfig)
local WorkGearNames = require(ReplicatedStorage.DalbitWork.WorkGearNames)
local WorkPropsConfig = require(ReplicatedStorage.DalbitWork.WorkPropsConfig)
local WorkPropsRules = require(ReplicatedStorage.DalbitWork.WorkPropsRules)

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))

export type Ctx = { Kit: KitT, say: (reason: string, message: string) -> () }
export type Cues = {
	hold: (vessel: BasePart, lid: BasePart, prop: WorkPropsRules.Prop, now: number) -> (),
	griddle: (piece: BasePart) -> Sound?,
	flip: (piece: BasePart, sizzle: Sound?, prop: WorkPropsRules.Prop, now: number, cut: string) -> (),
	knock: (parent: Instance) -> (),
	chime: (parent: Instance) -> (),
}

local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
local C, N, H = WorkPropsConfig, WorkPropsConfig.Names, WorkPropsConfig.Hold

local WorkPropsCues = {}

function WorkPropsCues.new(ctx: Ctx): Cues
	local Kit, say = ctx.Kit, ctx.say
	local roll = Kit.Sound.Sizzle

	local function sound(parent: Instance, name: string, id: number, volume: number?, looped: boolean): Sound
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = ASSET_URI .. tostring(id)
		s.Volume = if volume ~= nil then volume else 1
		s.Looped = looped
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = roll.near
		s.RollOffMaxDistance = roll.far
		s.Parent = parent
		if not looped then
			s.Ended:Once(function()
				s:Destroy()
			end)
		end
		s:Play()
		return s
	end

	-- a house sound by its Kit.Sound.Assets key
	local function house(parent: Instance, key: string, looped: boolean): Sound?
		local asset = Kit.Sound.Assets[key]
		if asset == nil then
			say(
				"asset:" .. key,
				"DalbitWork.WorkPropsCues: no Kit.Sound.Assets." .. key .. ", so the work props play none"
			)
			return nil
		end
		return sound(parent, key, asset.id, asset.volume, looped)
	end

	-- a new sound by its WorkGearConfig.Sounds slot: nil until picked
	local function gear(parent: Instance, slot: string)
		local id = (WorkGearConfig.Sounds :: { [string]: number? })[slot]
		if id == nil then
			say(
				"slot:" .. slot,
				"DalbitWork.WorkPropsCues: WorkGearConfig.Sounds." .. slot .. " is not picked yet, so it plays nothing"
			)
			return
		end
		sound(parent, slot, id, nil, false)
	end

	local function emitter(parent: Instance, name: string, rate: number, size: number, life: number, speed: number)
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = Kit.Motion.SteamTexture
		e.Rate = rate
		e.Size = NumberSequence.new(size)
		e.Lifetime = NumberRange.new(life)
		e.Speed = NumberRange.new(speed)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = parent
		return e
	end

	local function rattle(lid: BasePart)
		gear(lid, WorkGearNames.Sound.LidRattle)
		local rest = lid.CFrame
		lid.CFrame = rest * CFrame.Angles(math.rad(H.Rattle), 0, 0)
		task.delay(H.RattleSeconds, function()
			if lid.Parent ~= nil then
				lid.CFrame = rest
			end
		end)
	end

	local function hold(vessel: BasePart, lid: BasePart, prop: WorkPropsRules.Prop, now: number)
		local band = if prop.step ~= nil then LineConfig.Holds[prop.step] else nil
		if band == nil or prop.holdAt == nil then
			return -- the pot waits for the hold's begin
		end
		local cues = WorkPropsRules.holdCues(band, now - prop.holdAt)
		local bubbles = emitter(vessel, N.Bubbles, H.Bubbles * cues.ramp, H.BubbleSize, H.BubbleLife, H.BubbleSpeed)
		local steam = emitter(
			vessel,
			N.Steam,
			if cues.thick then H.SteamThick else H.SteamThin,
			H.SteamSize,
			H.SteamLife,
			H.SteamSpeed
		)
		local simmer = house(vessel, roll.loops[C.Loops.Simmer], true)
		local linear = TweenInfo.new(cues.rampLeft, Enum.EasingStyle.Linear)
		TweenService:Create(bubbles, linear, { Rate = H.Bubbles }):Play()
		if simmer ~= nil then
			simmer.Volume = H.Volume
			simmer.PlaybackSpeed = H.PitchFrom + (H.PitchTo - H.PitchFrom) * cues.ramp
			TweenService:Create(simmer, linear, { PlaybackSpeed = H.PitchTo }):Play()
		end
		for _, ev in cues.events do
			task.delay(ev.after, function()
				if vessel.Parent == nil then
					return -- the step moved on
				elseif ev.cue == C.Cue.Rattle then
					rattle(lid)
				elseif ev.cue == C.Cue.Steam then
					steam.Rate = H.SteamThick
				elseif ev.cue == C.Cue.Hiss then
					house(vessel, roll.loops[C.Loops.Hiss], false)
				end
			end)
		end
	end

	local function flip(piece: BasePart, sizzle: Sound?, prop: WorkPropsRules.Prop, now: number, cut: string)
		local fryAt, seconds = prop.stepAt, prop.cookSeconds
		if fryAt == nil or seconds == nil then
			return -- no FRY time or cook seconds: the piece keeps its raw look
		end
		local stage, fraction, share = WorkPropsRules.flipLook(fryAt, now, seconds)
		local color, material = FoodModels.tone(cut, stage, fraction)
		piece.Color = color
		local mat = Enum.Material:FromName(material)
		if mat ~= nil then
			piece.Material = mat
		else
			say(
				"material " .. material,
				"DalbitWork.WorkPropsCues: FoodModels.tone gave an unknown material "
					.. material
					.. ", so FLIP's piece keeps its material"
			)
		end
		if sizzle ~= nil then
			sizzle.PlaybackSpeed = C.Flip.SizzleFrom + (C.Flip.SizzleTo - C.Flip.SizzleFrom) * share
		end
	end

	return {
		hold = hold,
		griddle = function(piece: BasePart): Sound?
			return house(piece, roll.loops[C.Loops.Griddle], true)
		end,
		flip = flip,
		knock = function(parent: Instance)
			gear(parent, WorkGearNames.Sound.BoardKnock)
		end,
		chime = function(parent: Instance)
			gear(parent, WorkGearNames.Sound.PerfectChime)
		end,
	}
end

return table.freeze(WorkPropsCues)
