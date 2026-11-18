--!strict
-- What one bite shows and sounds like at the eater (brief 74 items 2 and 4), the runtime glue over EatFxRules: the
-- PERFECT word over their head (EatWord) and the moment's sound from the eater (a 3D Sound on their root part, so it
-- falls off with distance). Both are only for an eater within Kit.Food.Eat.Word.Distance of this client's character.
--   One word at a time per eater: a second PERFECT replaces the first. The word fades in, stands Word.Seconds in all
-- and is cleaned up. A sound Kit has no asset for is skipped (warned once).
--
--   EatMomentFx.new(kit, session) -> Fx   session a Scope that ends every word and sound still showing
--   fx:play(character, moment, own)       own: the character is this client's, whose own sounds it already played
-- Types: Fx. Values: Kit.Food.Eat.Word (Seconds, Distance, Text, Volume, Fade, Lift, Width, Height), Kit.Food.Eat.React.Sounds,
-- Kit.Sound.Assets (id, volume, speed, window).
-- ModuleScript at ReplicatedStorage.DalbitFood.EatMomentFx. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatMomentFx.luau.
local Players = game:GetService("Players")

local EatDepthNames = require("./EatDepthNames")
local EatFxRules = require("./EatFxRules")
local EatWord = require("./EatWord")
local Fusion = require("../Packages/Fusion")
local HudProps = require("../DalbitPlayer/HudProps")
local Scope = require("./Scope")

type KitT = typeof(require("../DalbitShared/Kit")) -- a type only, never run
type Asset = { id: number, volume: number, speed: number?, window: number? }
export type Fx = { play: (self: Fx, character: Model, moment: EatFxRules.Moment, own: boolean) -> () }

local EatMomentFx = {}

local PART = table.freeze({ Head = "Head", Root = "HumanoidRootPart", Class = "BasePart" })
local ASSET = "rbxassetid://"
-- the React.Sounds key a NEW WRAP plays (Kit.Food.Eat.React.Sounds), named like its moment
local NEW_WRAP_SOUND = EatDepthNames.MOMENT.NewWrap

local function partOf(character: Model, name: string): BasePart?
	local part = character:FindFirstChild(name)
	return if part ~= nil and part:IsA(PART.Class) then part :: BasePart else nil
end

-- studs from this client's character to `part`; 0 when this client has no character yet (nothing is hidden)
local function distanceTo(part: BasePart): number
	local mine = Players.LocalPlayer.Character
	local root = if mine ~= nil then partOf(mine, PART.Root) else nil
	return if root ~= nil then (root.Position - part.Position).Magnitude else 0
end

function EatMomentFx.new(kit: KitT, session: Scope.Scope): Fx
	local W = kit.Food.Eat.Word
	local assets: { [string]: Asset } = kit.Sound.Assets
	local words: { [Model]: HudProps.Scope } = {}
	local warned: { [string]: boolean } = {}

	local function endWord(character: Model)
		local scope = words[character]
		if scope ~= nil then
			words[character] = nil
			scope:doCleanup()
		end
	end
	session:add(function()
		for character in words do
			endWord(character)
		end
	end)

	local function showWord(character: Model, head: BasePart)
		endWord(character)
		local scope: HudProps.Scope = Fusion.scoped(Fusion)
		words[character] = scope
		local word = EatWord.Word(scope, { head = head, text = W.Text, cfg = W })
		word:show(true)
		task.delay(W.Seconds - W.Fade, function()
			if words[character] == scope then
				word:show(false)
			end
		end)
		task.delay(W.Seconds, function()
			if words[character] == scope then
				endWord(character)
			end
		end)
	end

	local function playSound(root: BasePart, key: string, share: number)
		local soundName = kit.Food.Eat.React.Sounds[key]
		local asset: Asset? = if soundName ~= nil then assets[soundName] else nil
		if asset == nil then
			if warned[key] ~= true then
				warned[key] = true
				warn("EatMomentFx: no Kit.Sound.Assets entry for the reaction " .. key .. ": silent")
			end
			return
		end
		local sound = Instance.new("Sound")
		sound.SoundId = ASSET .. asset.id
		sound.Volume = asset.volume * share
		sound.RollOffMaxDistance = W.Distance
		if asset.speed ~= nil then
			sound.PlaybackSpeed = asset.speed
		end
		sound.Parent = root
		sound.Ended:Once(function()
			sound:Destroy()
		end)
		sound:Play()
		if asset.window ~= nil then
			task.delay(asset.window, function()
				sound:Destroy()
			end)
		end
	end

	local fx = {} :: Fx
	function fx.play(_self: Fx, character: Model, moment: EatFxRules.Moment, own: boolean)
		local head, root = partOf(character, PART.Head), partOf(character, PART.Root)
		if head == nil or root == nil or not EatFxRules.wordShown(distanceTo(root), W.Distance) then
			return
		end
		if moment.kind == EatDepthNames.MOMENT.Perfect then
			showWord(character, head)
		end
		local key = EatFxRules.soundKey(moment, own, NEW_WRAP_SOUND)
		if key ~= nil then
			playSound(root, key, EatFxRules.soundShare(moment, W.Volume))
		end
	end
	return fx
end

return table.freeze(EatMomentFx)
