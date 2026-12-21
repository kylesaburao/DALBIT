--!strict
-- The indoor summon marker (brief 69 item 9; the boards' Menu 10): a car summoned from indoors waits at the nearest open
-- spot outside, and the house world marker (PartyMarker, the YOUR TABLE marker's builder) stands over it, reading the car's
-- distance (SKY CAR 42 M, SkyCarPilotHudView.marker), its words alone as the board draws it. Script (RunContext Client by its meta file) at
-- ReplicatedStorage.DalbitSkyCar.SkyCarMarker.
--   The car: a Model in Workspace[Kit.SkyCar.Names.CarFolder] whose Owner attribute (SkyCarPilotNames.Attr.Owner) is the
--   local player's UserId and whose Outside attribute (SkyCarPilotNames.Attr.Outside) is true; the marker stands over its
--   PrimaryPart while both hold, and goes when either ends or the car does. The words follow the player's distance to the
--   car each frame and change only when its whole metres do. Photo mode hides it (PartyMarker).
-- Every Instance is in the marker's scope and every connection in this script's scope; both end with the script.
-- A place without a sky car bay can omit the service. Bind once if it arrives.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local whenChild = require("../DalbitPlayer/LineWhenChild")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local PlayerNames = require("../DalbitPlayer/PlayerNames")
local PartyMarker = require("../DalbitNpcs/PartyMarker")
local SkyCarPilotHudView = require("./SkyCarPilotHudView")
local SkyCarPilotNames = require("./SkyCarPilotNames")

local SCREEN = Kit.SkyCar.Screen
local OWNER, OUTSIDE = SkyCarPilotNames.Attr.Owner, SkyCarPilotNames.Attr.Outside
local PRIMARY = "PrimaryPart" -- the car's root arrives after the Model

local player = Players.LocalPlayer
local life = Scope.new()
local shown = Scope.new() -- the marker's parts and its distance clock
local markerCar: Model? = nil

local function hide()
	markerCar = nil
	shown:clean()
end

life:add(hide)

local function distance(root: BasePart): number?
	local character = player.Character
	local body = if character ~= nil then character.PrimaryPart else nil
	return if body ~= nil then (root.Position - body.Position).Magnitude else nil
end

-- the marker over `car`'s root
local function show(car: Model, root: BasePart, gui: Instance)
	hide()
	markerCar = car

	local words = SkyCarPilotHudView.marker(distance(root) or 0, SCREEN.Words, SCREEN.MetersPerStud)
	local marker = PartyMarker.show(shown, {
		player = player,
		gui = gui,
		adornee = root,
		words = words,
		photo = Kit.PhotoMode.Attribute,
	})
	local lastMetres = SkyCarPilotHudView.metres(distance(root) or 0, SCREEN.MetersPerStud)
	shown:add(RunService.Heartbeat:Connect(function()
		local studs = distance(root)
		if studs == nil then
			return
		end
		-- the words are made only when the whole metres change
		local metres = SkyCarPilotHudView.metres(studs, SCREEN.MetersPerStud)
		if metres ~= lastMetres then
			lastMetres = metres
			marker.setWords(SkyCarPilotHudView.marker(studs, SCREEN.Words, SCREEN.MetersPerStud))
		end
	end))
end

-- the marker is wanted over a car of the player's that waits outside
local function settle(car: Model, gui: Instance)
	local mine = car:GetAttribute(OWNER) == player.UserId and car:GetAttribute(OUTSIDE) == true
	local root = car.PrimaryPart
	if mine and root ~= nil then
		if markerCar ~= car then
			show(car, root, gui)
		end
	elseif markerCar == car then
		hide()
	end
end

local function watchFolder(folder: Instance, gui: Instance)
	local watches: { [Instance]: Scope.Scope? } = {}
	local function remove(inst: Instance)
		local watch = watches[inst]
		if watch ~= nil then
			watches[inst] = nil
			watch:clean()
			if markerCar == inst then
				hide()
			end
		end
	end
	local function watchCar(inst: Instance)
		if not inst:IsA("Model") or watches[inst] ~= nil then
			return
		end
		local watch = Scope.new()
		watches[inst] = watch
		local function update()
			settle(inst, gui)
		end
		watch:add(inst:GetAttributeChangedSignal(OWNER):Connect(update))
		watch:add(inst:GetAttributeChangedSignal(OUTSIDE):Connect(update))
		watch:add(inst:GetPropertyChangedSignal(PRIMARY):Connect(update))
		update()
	end
	life:add(function()
		for inst in watches do
			remove(inst)
		end
	end)
	life:add(folder.ChildAdded:Connect(watchCar))
	life:add(folder.ChildRemoved:Connect(remove))
	for _, child in folder:GetChildren() do
		watchCar(child)
	end
end

life:add(script.Destroying:Connect(function()
	life:clean()
end))
whenChild(player, PlayerNames.Roblox.PlayerGui, life, function(gui)
	whenChild(workspace, Kit.SkyCar.Names.CarFolder, life, function(folder)
		watchFolder(folder, gui)
	end)
end)
