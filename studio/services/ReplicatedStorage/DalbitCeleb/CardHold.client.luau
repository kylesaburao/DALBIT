--!strict
-- The arm held out while this player holds a photocard (brief 23 item 14; Script ReplicatedStorage.DalbitCeleb.CardHold,
-- RunContext Client by its meta file): while the own character's HeldKind is Kit.Celeb.Held.card, the hold animation
-- (Kit.Celeb.Card.hold: its id, priority and fade) plays looped on the character's Animator, keying the right arm only,
-- so walking, idling and sitting go on under it; it replicates to everyone from here. The server turns the card in the
-- hand for this pose (CelebGrip) under the same terms: an R15 arm (the hand and the forearm, Kit.Celeb.Card.grip's part
-- and lower) and an uploaded id. With the id 0 the arm hangs at rest and the card hangs at the side (warned once).
-- The track's lifetime is the club's GlassHold holder (ReplicatedStorage.DalbitClub.GlassHold), one per character.
-- Mirror of studio/services/ReplicatedStorage/DalbitCeleb/CardHold.client.luau in the project folder.
local Players = game:GetService("Players")

local Kit = require("../DalbitShared/Kit")
local CelebNames = require("./CelebNames")
local GlassHold = require("../DalbitClub/GlassHold")
local Scope = require("../DalbitShared/Scope")

local C = Kit.Celeb
local H, G, HOLD = C.Held, C.Card.grip, C.Card.hold

local player = Players.LocalPlayer
local named = Enum.AnimationPriority:FromName(HOLD.priority)
if named == nil then
	warn("CardHold: Kit.Celeb.Card.hold.priority is no AnimationPriority (" .. HOLD.priority .. "); Action is used")
end
local priority: Enum.AnimationPriority = if named ~= nil then named else Enum.AnimationPriority.Action

local warnedNoId = false

-- the hold's track on the Animator, looped at its priority; nil (warned) where it fails to load
local function loader(animator: Animator): () -> AnimationTrack?
	return function(): AnimationTrack?
		local anim = Instance.new("Animation")
		anim.AnimationId = CelebNames.AssetPrefix .. tostring(HOLD.anim)
		local ok, res = pcall(function(): AnimationTrack
			return animator:LoadAnimation(anim)
		end)
		anim:Destroy()
		if not ok then
			warn("CardHold: the hold animation did not load (" .. tostring(res) .. "); the arm hangs")
			return nil
		end
		local track: AnimationTrack = res
		track.Priority = priority
		track.Looped = true
		return track
	end
end

-- the character's hold: the arm out while it holds a card, ended with the character
local function watch(character: Model, scope: Scope.Scope)
	scope:clean()
	local humanoid = character:WaitForChild(CelebNames.Class.Humanoid)
	local animator = humanoid:WaitForChild(CelebNames.Class.Animator)
	if not animator:IsA("Animator") or character.Parent == nil then
		return
	end
	if character:FindFirstChild(G.part) == nil or character:FindFirstChild(G.lower) == nil then
		warn("CardHold: " .. character.Name .. " has no R15 right arm; a held card hangs at the side")
		return
	end
	local holder = GlassHold.new(loader(animator))
	local function sync()
		local want = character:GetAttribute(H.kind) == H.card
		if want and HOLD.anim == 0 then
			if not warnedNoId then
				warnedNoId = true
				warn("CardHold: Kit.Celeb.Card.hold.anim is 0 (HoldFoodChest not uploaded); the card hangs at the side")
			end
			return
		end
		holder.sync(want, HOLD.fade)
	end
	scope:add(character:GetAttributeChangedSignal(H.kind):Connect(sync))
	scope:add(function()
		holder.reset()
	end)
	sync()
end

-- the script's life: the own character's watch, ended when the script goes
local character = Scope.new()
local life = Scope.new()
life:add(function()
	character:clean()
end)
life:add(player.CharacterAdded:Connect(function(c: Model)
	watch(c, character)
end))
life:add(player.CharacterRemoving:Connect(function()
	character:clean()
end))
life:add(script.Destroying:Connect(function()
	life:clean()
end))
if player.Character ~= nil then
	task.spawn(watch, player.Character, character)
end
