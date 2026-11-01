--!strict
-- The emotes' and dances' values for the clients (Kit.Emotes): ReplicatedStorage.DalbitPlayer.Emotes (a Configuration)
-- carries one attribute per Kit.Emotes number and string, and List, Groups (the wheel's pages) and DanceTabs (the DANCE
-- panel's tabs) as JSON. List is Kit.Emotes.List with each anim key resolved to its id from Kit.Npc.Anim, which holds
-- the club's Kit.ClubLife.Anim ids too, one source (an entry whose id is 0 or missing, not uploaded yet, is left out:
-- EmoteList); EmoteWheel and DanceHud, the client scripts, read it. After Kit.Emotes' own come the shop's played items
-- (decision 25; EmoteList.shop from ServerStorage.DalbitBuild.Catalogue): the dances among the free ones on their
-- style's DANCE tab (Catalogue.Style; brief 25 answer 4), after that tab's own, and the emotes on a wheel page of their
-- own (Kit.MoonPanel's EmotePage, named its ButtonText), every item listed
-- whether the player owns it or not (the clients dim one they may not use, through ProfileState).
-- Its RemoteEvents (Kit.Emotes.Remote*) keep the server's picture of the players' dances (DanceSession): the client
-- reports the dance it plays (Playing) and whether it wants the glowsticks (Sticks), and the server
--   puts the glowsticks in the hands of a player who toggles them on, over any dance or none, for everyone to see
--   (ClubDance.sticks, ServerScriptService.DalbitClub.ClubDance), setting the Player attribute
--   Kit.Emotes.SticksAttribute true while they are held, till the player toggles them off, dies or leaves;
--   shows a JOIN ProximityPrompt (Kit.Emotes.PairPromptName on the picker's HumanoidRootPart, to players within PairRange)
--   while a player dances the pair offered. A player who triggers it within PairRange + PairSlack is set PairGap in front
--   of the picker, facing them; both are told (Start) to begin on the server's clock, the picker dancing the first half
--   and the joiner the partner half. The player who moves (Humanoid.MoveDirection times WalkSpeed over StopSpeed), whose
--   client reports no dance, dies or leaves, ends their dance (told Stop when it was the server's call); the other is told
--   (Solo) to carry on alone and offers the pair again.
-- Script (RunContext Legacy) at ServerScriptService.DalbitPlayer.Emotes. Mirror of studio/player/Emotes.server.luau in
-- the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

-- the modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type CatalogueT = typeof(require(ServerStorage.DalbitBuild.Catalogue))
type EmoteNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.EmoteNames))
type ClubDanceT = typeof(require(ServerScriptService.DalbitClub.ClubDance))

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit")) :: KitT
local Catalogue = require(build:WaitForChild("Catalogue")) :: CatalogueT
-- the player system's folder in ReplicatedStorage and the names module in it, by their own names (written once here)
local FOLDER, NAMES_MODULE = "DalbitPlayer", "EmoteNames"
local folder = ReplicatedStorage:WaitForChild(FOLDER)
local N = require(folder:WaitForChild(NAMES_MODULE)) :: EmoteNamesT
local EmoteList = require("./EmoteList")
local DanceSession = require("./DanceSession")
local E = Kit.Emotes
local CHARACTER = N.Character

-- a warning naming the module, once per reason
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn("Emotes: " .. reason)
	end
end

local old = folder:FindFirstChild(N.Config)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = N.Config
for name, value in E do
	if type(value) ~= "table" then
		config:SetAttribute(name, value)
	end
end
-- Kit.Emotes' entries, then the shop's: the dances on their styles' tabs, the emotes on their own page
local M = Kit.MoonPanel
local list = EmoteList.resolve(E, Kit.Npc.Anim)
local shop = EmoteList.shop(Catalogue, Kit.ClubLife.Anim, Kit.Profile.Emotes, E.DanceTabs, M.EmotePage)
local onPage = 0
for _, slice in shop do
	table.insert(list, slice)
	onPage += if slice.group == M.EmotePage then 1 else 0
end
assert(onPage <= E.MaxSlices, "Emotes: the shop's wheel page holds more than Kit.Emotes.MaxSlices")
local groups = table.clone(E.Groups)
table.insert(groups, { key = M.EmotePage, name = M.ButtonText })
config:SetAttribute(N.Attr.List, HttpService:JSONEncode(list))
config:SetAttribute(N.Attr.Groups, HttpService:JSONEncode(groups))
config:SetAttribute(N.Attr.DanceTabs, HttpService:JSONEncode(E.DanceTabs))

local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = config
	return r
end
local playing, start, solo, stop =
	remote(E.RemotePlaying), remote(E.RemoteStart), remote(E.RemoteSolo), remote(E.RemoteStop)
local sticksRemote = remote(E.RemoteSticks)

-- the dances a client may report (the shop's among them: the profile is the panel's, so a report isn't checked against
-- what the player owns), and the one that is a pair (its pair entry's anim key)
local dances, pairKey = {}, nil
for _, slice in list do
	if slice.dance then
		dances[slice.key] = true
		if slice.pair then
			pairKey = slice.key
		end
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character ~= nil then character:FindFirstChild(CHARACTER.RootPart) :: BasePart? else nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character ~= nil then character:FindFirstChildOfClass(CHARACTER.Humanoid) :: Humanoid? else nil
end

-- ---------------------------------------------------------------- the effects
local function noSticks() end

-- the parts in the character's hands (none without ClubDance or a character), and the attribute that lights the
-- toggles while they are held
local function sticks(player: Player): () -> ()
	local character = player.Character
	local club = ServerScriptService:FindFirstChild("DalbitClub")
	local module = if club ~= nil then club:FindFirstChild("ClubDance") else nil
	local remove = noSticks
	if character ~= nil and module ~= nil then
		remove = (require(module) :: ClubDanceT).sticks(character)
	elseif character ~= nil then
		warnOnce("no ServerScriptService.DalbitClub.ClubDance, so no glow sticks")
	else
		warnOnce("a player with no character toggled the glow sticks on, so none are in their hands")
	end
	player:SetAttribute(E.SticksAttribute, true)
	return function()
		remove()
		player:SetAttribute(E.SticksAttribute, false)
	end
end

local session: any -- DanceSession's Session, made below once its effects are defined
local prompts: { [Player]: ProximityPrompt } = {}

-- the joiner takes the offer if they are near enough, alive and standing
local function tryJoin(joiner: Player, owner: Player)
	local mine, theirs = rootOf(joiner), rootOf(owner)
	local who = humanoidOf(joiner)
	if mine == nil or theirs == nil or who == nil or who.Health <= 0 or who.SeatPart ~= nil then
		warnOnce("a JOIN from a player with no character, or dead or seated, or to one with no character, is ignored")
		return
	end
	if (mine.Position - theirs.Position).Magnitude > E.PairRange + E.PairSlack then
		warnOnce("a JOIN from beyond PairRange + PairSlack is ignored")
		return
	end
	session:join(joiner, owner)
end

local function offer(player: Player, on: boolean)
	local shown: ProximityPrompt? = prompts[player]
	if shown ~= nil then
		prompts[player] = nil
		shown:Destroy()
	end
	if not on then
		return
	end
	local root = rootOf(player)
	if root == nil then
		warnOnce("a player offering the pair has no character, so no JOIN prompt shows")
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = E.PairPromptName
	prompt.ActionText = E.PairActionText
	prompt.ObjectText = E.PairObjectText
	prompt.MaxActivationDistance = E.PairRange
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	-- the prompt's own: its Destroy (above, or with the character) disconnects it
	prompt.Triggered:Connect(function(joiner)
		tryJoin(joiner, player)
	end)
	prompt.Parent = root
	prompts[player] = prompt
end

-- sets the second in front of the first, facing them, then both begin together on the server's clock
local function begin(first: Player, second: Player)
	local a, b = rootOf(first), rootOf(second)
	local character = second.Character
	if a ~= nil and b ~= nil and character ~= nil then
		local look = Vector3.new(a.CFrame.LookVector.X, 0, a.CFrame.LookVector.Z)
		look = if look.Magnitude > 0 then look.Unit else Vector3.zAxis
		local at = a.Position + look * E.PairGap
		local stand = Vector3.new(at.X, b.Position.Y, at.Z)
		local facing = CFrame.lookAt(stand, Vector3.new(a.Position.X, b.Position.Y, a.Position.Z))
		character:PivotTo(facing * b.CFrame:Inverse() * character:GetPivot())
	else
		warnOnce("a pair began with a character missing, so the joiner is not set in front of the picker")
	end
	local startedAt = workspace:GetServerTimeNow()
	start:FireClient(first, false, startedAt)
	start:FireClient(second, true, startedAt)
end

session = DanceSession.new({
	sticks = sticks,
	offer = offer,
	start = begin,
	solo = function(player: Player)
		solo:FireClient(player)
	end,
})

-- ---------------------------------------------------------------- the clients
-- the remotes' handlers last as long as the script (the remotes are its own)
playing.OnServerEvent:Connect(function(player: Player, key: unknown, pair: unknown)
	if key ~= nil and not (type(key) == "string" and dances[key] == true) then
		warnOnce("a Playing report of a dance that is not on the List is ignored")
		return
	end
	local who = humanoidOf(player)
	if key ~= nil and (who == nil or who.Health <= 0) then
		warnOnce("a Playing report from a player with no living character is ignored")
		return
	end
	session:report(player, key, pair == true and key == pairKey)
end)

-- the toggle: on needs a living character; off always goes through
sticksRemote.OnServerEvent:Connect(function(player: Player, on: unknown)
	if type(on) ~= "boolean" then
		warnOnce("a Sticks toggle that is not a boolean is ignored")
		return
	end
	local who = humanoidOf(player)
	if on and (who == nil or who.Health <= 0) then
		warnOnce("a Sticks toggle on from a player with no living character is ignored")
		return
	end
	session:sticks(player, on)
end)

-- each player's connections, disconnected when they leave: their character events, and the current character's Died
-- (replaced at each spawn)
type Watch = { connections: { RBXScriptConnection }, died: RBXScriptConnection? }
local watching: { [Player]: Watch } = {}

local function watch(player: Player)
	local w: Watch = { connections = {}, died = nil }
	watching[player] = w
	local function bind(character: Model)
		local who = character:WaitForChild(CHARACTER.Humanoid, 10)
		if who == nil then
			warnOnce("a character has no Humanoid after the wait, so its death doesn't end its dance")
			return
		end
		if watching[player] ~= w then
			return -- the player left while the character loaded
		end
		local died = w.died
		if died ~= nil then
			died:Disconnect()
		end
		w.died = (who :: Humanoid).Died:Once(function()
			session:gone(player)
		end)
	end
	table.insert(w.connections, player.CharacterAdded:Connect(bind))
	table.insert(
		w.connections,
		player.CharacterRemoving:Connect(function()
			session:gone(player)
		end)
	)
	if player.Character ~= nil then
		task.spawn(bind, player.Character)
	end
end
-- the Players events last as long as the script
Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	session:gone(player)
	local w = watching[player]
	watching[player] = nil
	if w ~= nil then
		for _, c in w.connections do
			c:Disconnect()
		end
		if w.died ~= nil then
			w.died:Disconnect()
		end
	end
end)

-- a player offering the pair or in one who moves ends their dance (a player pushing against a wall has the intent
-- without the speed); a jump ends it on the client (DanceHud), which reports the stop. The list is one table, refilled
-- each frame; the Heartbeat lasts as long as the script
local pairedNow: { Player } = {}
RunService.Heartbeat:Connect(function()
	for _, player in session:paired(pairedNow) do
		local who = humanoidOf(player)
		if who ~= nil and who.MoveDirection.Magnitude * who.WalkSpeed > E.StopSpeed then
			session:leave(player)
			stop:FireClient(player)
		end
	end
end)

config.Parent = folder
