--!strict
-- Client lifetime for residence media. Only tags below the installed
-- residence participate. No output is created outside player range.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Kit = require("./Kit")
local N = require("./Residence93Names")
local Scope = require("./Scope")
local Audio = require("./ResidenceMediaAudio")
local Ambience = require("./ResidenceAmbience")
local Displays = require("./ResidenceMediaDisplays")
local Mirror = require("./ResidenceMediaMirror")

local Tag = N.Tag
local TAGS = table.freeze({ Tag.Device, Tag.Mirror, Tag.Door, Tag.Speaker, Tag.Button, Tag.Water })
local player = Players.LocalPlayer
local owner = Scope.new()
local audio = Audio.new(owner)
local ambience = Ambience.new(owner, TweenInfo.new(Kit.Sound.Rooms.interval, Enum.EasingStyle.Linear))
local residence: Instance? = nil
local screens = Displays.new(owner)
local glass = Mirror.new(owner, player)
local timer: thread? = nil
local count = 0

local function scan()
	timer = nil
	local avatar = player.Character
	local head = if avatar ~= nil then avatar:FindFirstChild(Kit.Food.Hand.Head) else nil
	local ear = if head ~= nil and head:IsA("BasePart") then head.Position else nil
	local root = if avatar ~= nil then avatar.PrimaryPart else nil
	local actor = if root ~= nil then root.Position else nil
	local now = workspace:GetServerTimeNow()
	ambience.update(residence, ear, actor, now)
	local meter = audio.update(ear, now, actor)
	screens.update(ear, meter)
	glass.update(avatar, workspace.CurrentCamera)
	if count > 0 then
		timer = task.delay(Kit.Sound.Rooms.interval, scan)
	end
end

local function add(tag: string, part: BasePart)
	if tag == Tag.Mirror then
		glass.add(part)
	elseif tag == Tag.Water then
		ambience.add(part)
	elseif tag == Tag.Button then
		screens.add(part)
	else
		if tag == Tag.Device then
			screens.add(part)
		end
		audio.add(tag, part)
	end
	count += 1
	if timer == nil then
		timer = task.defer(scan)
	end
end

local function remove(tag: string, part: BasePart)
	if tag == Tag.Mirror then
		glass.remove(part)
	elseif tag == Tag.Water then
		ambience.remove(part)
	elseif tag == Tag.Button then
		screens.remove(part)
	else
		if tag == Tag.Device then
			screens.remove(part)
		end
		audio.remove(tag, part)
	end
	count -= 1
	if count == 0 then
		residence = nil
	end
end

local function stream(tag: string)
	local live: { [BasePart]: boolean } = {}
	local function arrive(inst: Instance)
		if not inst:IsA("BasePart") or live[inst] == true then
			return
		end
		local kind = inst:GetAttribute(N.Attr.Kind)
		if tag == Tag.Button and kind ~= N.Slide.Screen then
			return
		end
		local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
		local home = if world ~= nil then world:FindFirstChild(Kit.Residence.Root) else nil
		if home ~= nil and inst:IsDescendantOf(home) then
			residence = home
			audio.home(home)
			live[inst] = true
			add(tag, inst)
		end
	end
	local function depart(inst: Instance)
		if inst:IsA("BasePart") and live[inst] == true then
			live[inst] = nil
			remove(tag, inst)
		end
	end
	owner:add(CollectionService:GetInstanceAddedSignal(tag):Connect(arrive))
	owner:add(CollectionService:GetInstanceRemovedSignal(tag):Connect(depart))
	for _, inst in CollectionService:GetTagged(tag) do
		arrive(inst)
	end
end

for _, tag in TAGS do
	stream(tag)
end
owner:add(function()
	if timer ~= nil then
		task.cancel(timer)
		timer = nil
	end
end)
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
