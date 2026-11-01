--!strict
-- The held photocards on this client (docs/DIRECTOR-HANDOFF.md "Next session's scope", answers 5, 8, 15; Script
-- ReplicatedStorage.DalbitCeleb.HeldCards, RunContext Client by its meta file): every player's character holding a card
-- (Kit.Celeb.Held: HeldKind Card, HeldItem the star's id, the welded Model named Held with the Part CelebNames.Inst.Card)
-- gets the living portrait on its card's Front SurfaceGui (LivingCard, in the screen the server painted). The cards
-- within Kit.Celeb.Living.radius studs of the camera move, the nearest first, at most Kit.Celeb.Living.cap
-- (LivingSchedule, every Kit.Celeb.Living.gap seconds); the rest hold their pose. A moving card's view swings with the
-- angle between the camera and its face (LivingFrame.viewTilt). One RenderStepped connection, only while a card is
-- held.
-- Mirror of studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau in the project folder.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kit = require("../DalbitShared/Kit")
local CelebNames = require("./CelebNames")
local LivingCard = require("./LivingCard")
local LivingFrame = require("./LivingFrame")
local LivingSchedule = require("./LivingSchedule")
local Scope = require("../DalbitShared/Scope")

local C = Kit.Celeb
local H, L = C.Held, C.Living

local player = Players.LocalPlayer
local living = LivingCard.new({ Kit = Kit, player = player })

-- a card in a hand: its part, its star and its living handle
type Held = { card: BasePart, starId: string, handle: LivingCard.Handle, live: boolean }

local held: { [Model]: Held } = {} -- character -> its held card
local stepping: RBXScriptConnection? = nil
local sinceChoice = 0

-- the card welded in the character's hand: the Held model's card Part with its Front SurfaceGui (Eat's held model
-- shares the name, so each is looked into)
local function cardOf(character: Model): (BasePart?, SurfaceGui?)
	for _, child in character:GetChildren() do
		if child.Name == H.model and child:IsA("Model") then
			local card = child:FindFirstChild(CelebNames.Inst.Card)
			local front = if card ~= nil then card:FindFirstChild(CelebNames.Face.Front) else nil
			if card ~= nil and card:IsA("BasePart") and front ~= nil and front:IsA("SurfaceGui") then
				return card, front
			end
		end
	end
	return nil, nil
end

-- the live cards chosen again: the nearest within the radius, at most the cap
local function choose(camera: Camera)
	local entries: { LivingSchedule.Entry<Model> } = {}
	for character, h in held do
		table.insert(entries, { key = character, distance = (h.card.Position - camera.CFrame.Position).Magnitude })
	end
	local live = LivingSchedule.pick(entries, L.radius, L.cap)
	for character, h in held do
		local on = live[character] == true
		if on ~= h.live then
			h.live = on
			h.handle.setLive(on)
			if not on then
				h.handle.setTilt(0)
			end
		end
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	sinceChoice += dt
	if sinceChoice >= L.gap then
		sinceChoice = 0
		choose(camera)
	end
	local eye = camera.CFrame.Position
	for _, h in held do
		if h.live then
			local p = h.card.CFrame:PointToObjectSpace(eye)
			h.handle.setTilt(LivingFrame.viewTilt(p.X, p.Z, L))
		end
	end
end

-- the frame loop on while a card is held, off with none
local function loop()
	local holding = next(held) ~= nil
	local s = stepping
	if s == nil then
		if holding then
			sinceChoice = L.gap -- choose on the first frame
			stepping = RunService.RenderStepped:Connect(step)
		end
	elseif not holding then
		s:Disconnect()
		stepping = nil
	end
end

local function drop(character: Model)
	local h = held[character]
	if h ~= nil then
		held[character] = nil
		h.handle.destroy()
		loop()
	end
end

-- the character's card mounted when it holds one, dropped when it doesn't
local function refresh(character: Model)
	local item = character:GetAttribute(H.item)
	local holding = character:GetAttribute(H.kind) == H.card and type(item) == "string"
	local card, front = cardOf(character)
	local h = held[character]
	if holding and card ~= nil and front ~= nil and h ~= nil and h.card == card and h.starId == item then
		return
	end
	drop(character)
	if not holding or card == nil or front == nil then
		return
	end
	local starId = item :: string
	if C.Stars[starId] == nil then
		warn("HeldCards: " .. character.Name .. " holds a card of no star (" .. starId .. "); it shows its paint only")
		return
	end
	held[character] = {
		card = card,
		starId = starId,
		handle = living.mount(front, starId, { side = CelebNames.Face.Front }),
		live = false,
	}
	loop()
end

-- one character's watch: its held-item attributes and its children, ended with the character
local function watch(character: Model, scope: Scope.Scope)
	scope:clean()
	local function again()
		refresh(character)
	end
	scope:add(character:GetAttributeChangedSignal(H.kind):Connect(again))
	scope:add(character:GetAttributeChangedSignal(H.item):Connect(again))
	scope:add(character.ChildAdded:Connect(again))
	scope:add(character.ChildRemoved:Connect(again))
	scope:add(function()
		drop(character)
	end)
	refresh(character)
end

-- a player's watch: its character events, and its character's
type Watch = { clean: () -> () }
local players: { [Player]: Watch } = {}

local function added(p: Player)
	local scope = Scope.new()
	local character = Scope.new()
	players[p] = {
		clean = function()
			scope:clean()
		end,
	}
	scope:add(function()
		character:clean()
	end)
	scope:add(p.CharacterAdded:Connect(function(c: Model)
		watch(c, character)
	end))
	scope:add(p.CharacterRemoving:Connect(function()
		character:clean()
	end))
	if p.Character ~= nil then
		watch(p.Character, character)
	end
end

-- the script's life: the players' watches and the frame loop, ended when it goes
local life: Scope.Scope = Scope.new()
life:add(Players.PlayerAdded:Connect(added))
life:add(Players.PlayerRemoving:Connect(function(p: Player)
	local w = players[p]
	if w ~= nil then
		players[p] = nil
		w.clean()
	end
end))
life:add(function()
	for _, w in players do
		w.clean()
	end
	table.clear(players)
	living.destroy()
	local s = stepping
	if s ~= nil then
		s:Disconnect()
		stepping = nil
	end
end)
life:add(script.Destroying:Connect(function()
	life:clean()
end))
for _, p in Players:GetPlayers() do
	added(p)
end
