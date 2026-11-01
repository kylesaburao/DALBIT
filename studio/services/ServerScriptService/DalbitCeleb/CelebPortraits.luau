--!strict
-- The stars' portrait templates (the living photocards, docs/DIRECTOR-HANDOFF.md "Next session's scope" answers 1, 2,
-- 13; ModuleScript ServerScriptService.DalbitCeleb.CelebPortraits): each star's real look (CelebLookData.STARS by its
-- Kit.Celeb.Stars look key) built once at the server's start by the house's looks (DalbitNpcs.HouseLooks.build, the
-- same rig the visiting star walks in) and published for the clients' living cards, which clone it into a card's
-- screen and play its pose (Kit.Celeb.Living.Portraits) on its Animator.
--
--   CelebPortraits.publish()   -- builds every star's template into ReplicatedStorage.<Kit.Celeb.State.folder>.
--                              -- <CelebNames.Inst.Portraits> (made when missing), one star after another, each a Model
--                              -- named by its star id: anchored, no scripts, its Humanoid kept with an Animator, and
--                              -- the attribute CelebNames.Attr.ClosedFace (the closed-eye face's texture) where its
--                              -- look has a closedFace. Yields while the catalogue assets load, so the caller spawns
--                              -- it. A star whose build fails Kit.Celeb.Living.tries times is skipped with a warning
--                              -- (its card shows the drawn silhouette). Call once.
-- Server only: HouseLooks builds through Players:CreateHumanoidModelFromDescription.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local CelebNames = require(ReplicatedStorage.DalbitCeleb.CelebNames)
local CelebLookData = require("./CelebLookData")

-- the house's looks: found by Kit.Celeb.Living.looks' names, typed from its fixed place (never run from there)
type HouseLooks = typeof(require(ServerScriptService.DalbitNpcs.HouseLooks))
-- a look's optional closed-eye face (13): the face decal's texture for the blink; no look carries one until a real
-- closed-eye asset of that look's face exists
type Blinking = { closedFace: string? }

local CelebPortraits = {}

local C = Kit.Celeb
local L = C.Living

-- the templates' folder, made when missing
local function portraitsFolder(): Folder
	local name: string = C.State.folder
	local root = ReplicatedStorage:FindFirstChild(name)
	if root == nil then
		root = Instance.new("Folder")
		root.Name = name
		root.Parent = ReplicatedStorage
	end
	local found = root:FindFirstChild(CelebNames.Inst.Portraits)
	if found ~= nil and found:IsA("Folder") then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = CelebNames.Inst.Portraits
	folder.Parent = root
	return folder
end

-- the built rig made a template: no scripts, every part anchored (the clients unanchor all but the root to animate a
-- clone), an Animator on its Humanoid, the closed-eye face named where the look has one
local function prepare(model: Model, look: Blinking)
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	local humanoid = model:FindFirstChildOfClass(CelebNames.Class.Humanoid)
	if humanoid == nil then
		warn("CelebPortraits: " .. model.Name .. " has no Humanoid, so its card's portrait can't move")
	elseif humanoid:FindFirstChildOfClass(CelebNames.Class.Animator) == nil then
		Instance.new("Animator").Parent = humanoid
	end
	if look.closedFace ~= nil then
		model:SetAttribute(CelebNames.Attr.ClosedFace, look.closedFace)
	end
end

-- one star's rig, built in a pcall up to L.tries times; nil (warned) when every try fails
local function build(looks: HouseLooks, starId: string, look): Model?
	for try = 1, L.tries do
		local ok, res = pcall(looks.build, look)
		if ok then
			return res
		end
		warn(string.format("CelebPortraits: %s's build failed (try %d of %d): %s", starId, try, L.tries, tostring(res)))
		if try < L.tries then
			task.wait(L.retry)
		end
	end
	return nil
end

function CelebPortraits.publish()
	local npcs = ServerScriptService:WaitForChild(L.looks.folder)
	local looks = require(npcs:WaitForChild(L.looks.module) :: ModuleScript) :: HouseLooks
	local folder = portraitsFolder()
	local ids = {}
	for id in C.Stars do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local look = CelebLookData.STARS[C.Stars[id].look]
		if look == nil then
			warn(
				"CelebPortraits: "
					.. id
					.. " has no look "
					.. tostring(C.Stars[id].look)
					.. "; its card shows a silhouette"
			)
			continue
		end
		local model = build(looks, id, look)
		if model == nil then
			warn("CelebPortraits: " .. id .. " has no portrait template; its card shows a silhouette")
			continue
		end
		prepare(model, look)
		model.Name = id
		model.Parent = folder
	end
end

return table.freeze(CelebPortraits)
