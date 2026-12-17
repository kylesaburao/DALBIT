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
-- reports the dance it plays (Playing) and whether it wants the glowsticks (Sticks). A player's dance reports apply at
-- most once per Kit.Emotes.ReportGap (EmoteLimits.playing): one within the gap is held, replacing any held before, and
-- applied when the gap ends if the character still lives and is not seated (DalbitShared.DanceGate, which also refuses
-- a report from such a character), so a quick switch is never lost; a report of no dance, death, a new character, the
-- server's own stop and leaving apply at once and drop the held one. A glowsticks toggle on goes
-- through one DalbitShared.Limiter (EmoteLimits' Sticks act, SticksGap); a toggle off always goes through. The server
--   gives each player the club's glowsticks hotbar Tool for each character, once its Humanoid arrives
--   (ClubStickTool.give, ServerScriptService.DalbitClub.ClubStickTool, found by ClubNames.Module.ClubStickTool);
--   turns a Sticks toggle into equipping or unequipping that Tool (ClubStickTool.set), so the DANCE panel's switch
--   and the hotbar drive one state, and equipping the sticks puts a drink away and the reverse (Roblox's one
--   equipped tool);
--   puts the glowsticks in the hands of a player whose Tool is equipped, over any dance or none, for everyone to see
--   (ClubStickTool.changed, at most once per Kit.Emotes.SticksGap with the Tool's latest state, then ClubDance.sticks,
--   ServerScriptService.DalbitClub.ClubDance), setting the Player
--   attribute Kit.Emotes.SticksAttribute true while they are held, till the Tool is put away, the player dies or
--   leaves;
--   hands a throw (Sticks with EmoteNames.Sticks.Throw and an aim Vector3) from a living player holding the
--   glowsticks to the club's owner API (ClubThrow.throw, ServerScriptService.DalbitClub, found by
--   ReplicatedStorage.DalbitClub's ClubThrowNames), after ThrowRules' checks: a finite aim longer than
--   ThrowConfig.MinAim, normalised, and no throw within ThrowConfig.Gap of the player's last; the club makes the throw;
--   shows a JOIN ProximityPrompt (Kit.Emotes.PairPromptName on the picker's HumanoidRootPart, to players within PairRange)
--   while a player dances the pair offered. A living player who triggers it within PairRange + PairSlack is set PairGap
--   in front of the picker, facing them (DanceSession.inReach and pairStand), by DalbitLifts' LiftBodies.place with the
--   pair kept (freed first from whatever else holds them, a seat or a lift ride); both are told (Start) to begin on the
--   server's clock, the picker dancing the first half and the joiner the partner half. The player who moves
--   (Humanoid.MoveDirection times WalkSpeed over StopSpeed), whose client reports no dance, dies or leaves, ends their
--   dance (told Stop when it was the server's call); the other is told (Solo) to carry on alone and offers the pair
--   again. A pair is the Dance hold LiftBodies.place frees a character from (LiftBodies.holdBy): a player with a
--   partner, let go as a walk-off is.
-- The food hand (brief 37 answers 22, 87, 88; EmoteFood, the pure rules): the wheel reports the emote it plays (Emote,
-- Kit.Emotes.RemoteEmote: a wheel emote's key or default emote, from a living character, through the limiter's Emote act
-- (ReportGap); nil when it ends), and DanceSession tells each dance's start and end (its dancing effect). While either
-- plays the server sets the character attribute Kit.Food.Tools.StowFoodAttribute true, and clears it when neither
-- does, at death, a new character or leaving: DalbitFood puts a food tool away meanwhile (drinks stay in hand); this
-- script never touches tools. The same dancing effect sets the boolean character attribute N.State.DancingAttribute true while a
-- dance plays and false when it ends, is replaced or the player is gone; an emote never sets it.
-- CHEERS TO ALL (Kit.Emotes.CheersEmote) asks first (Cheers, Kit.Emotes.RemoteCheers): with
-- a drink out (the character's Kit.Food.Eat.HeldKindAttribute, a kind of ReplicatedStorage.DalbitFood's Hand.DRINKS)
-- the server starts the food's toast (Eat.toast, ServerScriptService.DalbitFood.Eat, found by FoodNames), which raises
-- the real glass, and replies EmoteNames.Cheers.Glass; else, or when the toast is refused or fails (warned once), or
-- the ask is within the limiter's Cheers act (ReportGap), it replies Empty and the client plays the emote as it is.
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
type PlayerNamesT = typeof(require(ReplicatedStorage.DalbitPlayer.PlayerNames))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type ClubDanceT = typeof(require(ServerScriptService.DalbitClub.ClubDance))
type ClubThrowNamesT = typeof(require(ReplicatedStorage.DalbitClub.ClubThrowNames))
type ClubThrowT = typeof(require(ServerScriptService.DalbitClub.ClubThrow))
type ClubNamesT = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type ClubStickToolT = typeof(require(ServerScriptService.DalbitClub.ClubStickTool))
type FoodNamesT = typeof(require(ServerScriptService.DalbitFood.FoodNames))
type EatT = typeof(require(ServerScriptService.DalbitFood.Eat))
type HandT = typeof(require(ReplicatedStorage.DalbitFood.Hand))
-- the shared limiter and its warning, required by their static paths (the server has the place's tree at start)
local LatestReply = require(ReplicatedStorage.DalbitShared.LatestReply)
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local DanceGate = require(ReplicatedStorage.DalbitShared.DanceGate)
-- the lifts' shared place step, by its static path
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

-- the club's folder (one name in ServerScriptService and ReplicatedStorage): ClubNames.Inst.DalbitClub, ClubNames
-- required by its static path (ReplicatedStorage.DalbitClub.ClubNames; the server has the place's tree at start), nil
-- (warned once where it is needed) when the club is not in the place. Its modules this script finds, by their own
-- names, written once here: ClubThrowNames names ClubThrow; ClubNames names ClubStickTool
local clubLoaded, clubNames = pcall(function(): ClubNamesT
	return require(ReplicatedStorage.DalbitClub.ClubNames)
end)
local CLUB: string? = if clubLoaded then clubNames.Inst.DalbitClub else nil
local STICK_TOOL: string? = if clubLoaded then clubNames.Module.ClubStickTool else nil
local CLUB_DANCE, CLUB_THROW_NAMES = "ClubDance", "ClubThrowNames"
-- the class the club's modules are (a Roblox class name, written once here for the ClubStickTool check)
local MODULE_SCRIPT = "ModuleScript"

-- the player system's folder in ReplicatedStorage and its names module, by their own names (written once here;
-- PlayerNames.Folder owns the first)
local BOOT = table.freeze({ Folder = "DalbitPlayer", Names = "PlayerNames" })
local folder = ReplicatedStorage:WaitForChild(BOOT.Folder)
local PlayerNames = require(folder:WaitForChild(BOOT.Names)) :: PlayerNamesT
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local build = ServerStorage:WaitForChild(P.Build)
local Kit = require(build:WaitForChild(P.Kit)) :: KitT
local Catalogue = require(build:WaitForChild(P.Catalogue)) :: CatalogueT
local N = require(folder:WaitForChild(PlayerNames.Module.EmoteNames)) :: EmoteNamesT
local EmoteList = require("./EmoteList")
local DanceSession = require("./DanceSession")
local ThrowRules = require("./ThrowRules")
local ThrowConfig = require("./ThrowConfig")
local EmoteFood = require("./EmoteFood")
local EmoteLimits = require("./EmoteLimits")
local E = Kit.Emotes
local ACT = EmoteLimits.ACT
-- each player's Emote, Cheers and Sticks acts (EmoteLimits); a leaving player's record goes (PlayerRemoving, below)
local limits: Limiter.Limiter<Player> = Limiter.new(EmoteLimits.gaps(E), SayOnce.new(warn))
-- each player's dance reports, the latest at most once per ReportGap, and the task that applies a held one when the
-- gap ends (cancelled by a stop, death, a new character or leaving: dropHeld, below)
local dancesIn: EmoteLimits.Playing<Player> = EmoteLimits.playing(E.ReportGap)
local heldTasks: { [Player]: thread } = {}
local STOW_FOOD, HELD_KIND = Kit.Food.Tools.StowFoodAttribute, Kit.Food.Eat.HeldKindAttribute
assert(Kit.Profile.Emotes[E.CheersEmote] ~= nil, "Emotes: Kit.Emotes.CheersEmote is no Kit.Profile.Emotes key")
local ROBLOX = PlayerNames.Roblox

-- a warning naming the module, once per reason
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn("Emotes: " .. reason)
	end
end

local old = folder:FindFirstChild(PlayerNames.Config.Emotes)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = PlayerNames.Config.Emotes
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
local emoteRemote, cheersRemote = remote(E.RemoteEmote), remote(E.RemoteCheers)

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
-- the wheel's emotes a client may report playing (Emote): each non-dance slice's anim key or default emote
local emotes: { [string]: boolean } = {}
for _, slice in list do
	local key = if slice.key ~= nil then slice.key else slice.emote
	if not slice.dance and key ~= nil then
		emotes[key] = true
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return if character ~= nil then character:FindFirstChild(ROBLOX.HumanoidRootPart) :: BasePart? else nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) :: Humanoid? else nil
end

-- ---------------------------------------------------------------- the effects
local function noSticks() end

-- the parts in the character's hands (none without ClubDance or a character), and the attribute that lights the
-- toggles while they are held
local function sticks(player: Player): () -> ()
	local character = player.Character
	local club = if CLUB ~= nil then ServerScriptService:FindFirstChild(CLUB) else nil
	local module = if club ~= nil then club:FindFirstChild(CLUB_DANCE) else nil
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

-- the joiner takes the offer if they are near enough and alive (a seated joiner is freed by the placing: begin)
local function tryJoin(joiner: Player, owner: Player)
	local mine, theirs = rootOf(joiner), rootOf(owner)
	local who = humanoidOf(joiner)
	if mine == nil or theirs == nil or who == nil or who.Health <= 0 then
		warnOnce("a JOIN from a player with no character, or dead, or to one with no character, is ignored")
		return
	end
	local d = mine.Position - theirs.Position
	if not DanceSession.inReach(d.X, d.Y, d.Z, E.PairRange, E.PairSlack) then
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

-- sets the second in front of the first, facing them (DanceSession.pairStand, on the floor the first stands on), by
-- LiftBodies.place with the pair kept; then both begin together on the server's clock
local function begin(first: Player, second: Player)
	local a = rootOf(first)
	local who = humanoidOf(first)
	if a ~= nil and who ~= nil and second.Character ~= nil then
		local at, look = a.Position, a.CFrame.LookVector
		local floor = at.Y - who.HipHeight - a.Size.Y / 2
		local sx, sy, sz, fx, fy, fz = DanceSession.pairStand(at.X, at.Z, look.X, look.Z, floor, E.PairGap)
		local facing = CFrame.lookAt(Vector3.new(sx, sy, sz), Vector3.new(fx, fy, fz))
		LiftBodies.place(second, facing, LiftBodies.Holder.Dance)
	else
		warnOnce("a pair began with a character missing, so the joiner is not set in front of the picker")
	end
	local startedAt = workspace:GetServerTimeNow()
	start:FireClient(first, false, startedAt)
	start:FireClient(second, true, startedAt)
end

-- the food put away while an emote or a dance plays: Kit.Food.Tools.StowFoodAttribute on the character, true or cleared
-- (DalbitFood reacts; brief 37 answers 22, 87)
local stow = EmoteFood.tracker(function(player: Player, on: boolean)
	local character = player.Character
	if character == nil then
		if on then
			warnOnce("an emote or a dance began for a player with no character, so no food is put away")
		end
		return
	end
	character:SetAttribute(STOW_FOOD, if on then true else nil)
end)

-- N.State.DancingAttribute on the character: true while a dance (not an emote) plays, false when it ends
local function markDancing(player: Player, on: boolean)
	local character = player.Character
	if character == nil then
		if on then
			warnOnce("a dance began for a player with no character, so no Dancing attribute is set")
		end
		return
	end
	character:SetAttribute(N.State.DancingAttribute, on)
end

-- the player's held dance report goes, and its task with it
local function dropHeld(player: Player)
	dancesIn.stop(player)
	local held = heldTasks[player]
	if held ~= nil then
		heldTasks[player] = nil
		task.cancel(held)
	end
end

session = DanceSession.new({
	dropHeld = dropHeld,
	sticks = sticks,
	offer = offer,
	start = begin,
	solo = function(player: Player)
		solo:FireClient(player)
	end,
	dancing = function(player: Player, on: boolean)
		stow:dance(player, on)
		markDancing(player, on)
	end,
})

-- ---------------------------------------------------------------- the clients
-- a dance may start for the player now (DanceGate: a living, unseated character)
local function canDance(player: Player): boolean
	local who = humanoidOf(player)
	local seated = who ~= nil and (who.SeatPart ~= nil or who.Sit)
	return DanceGate.canDance(if who ~= nil then who.Health else nil, seated)
end

-- the gap ended: the player's held dance report applies, if their character still lives
local function applyHeld(player: Player)
	heldTasks[player] = nil
	local report = dancesIn.due(player, os.clock())
	if report == nil then
		return
	end
	if not canDance(player) then
		warnOnce("a held Playing report for a player with no living, unseated character is dropped")
		return
	end
	session:report(player, report.key, report.pair)
end

-- the remotes' handlers last as long as the script (the remotes are its own)
playing.OnServerEvent:Connect(function(player: Player, key: unknown, pair: unknown)
	if key ~= nil and not (type(key) == "string" and dances[key] == true) then
		warnOnce("a Playing report of a dance that is not on the List is ignored")
		return
	end
	if key == nil then
		dropHeld(player)
		session:report(player, nil, false)
		return
	end
	if not canDance(player) then
		warnOnce("a Playing report from a player with no living, unseated character is ignored")
		return
	end
	local now, report = os.clock(), { key = key :: string, pair = pair == true and key == pairKey }
	local apply, wait = dancesIn.report(player, report, now)
	if apply ~= nil then
		session:report(player, apply.key, apply.pair)
	elseif wait ~= nil then
		heldTasks[player] = task.delay(wait, applyHeld, player)
	end
end)

-- the Emote report: nil (the emote ended) always goes through; a start must be a wheel emote, from a living character,
-- through the limiter's Emote act (ReportGap)
emoteRemote.OnServerEvent:Connect(function(player: Player, key: unknown)
	if key == nil then
		stow:emote(player, false)
		return
	end
	if type(key) ~= "string" or emotes[key] ~= true then
		warnOnce("an Emote report of an emote that is not on the wheel is ignored")
		return
	end
	local who = humanoidOf(player)
	if who == nil or who.Health <= 0 then
		warnOnce("an Emote report from a player with no living character is ignored")
		return
	end
	if not limits.allow(player, ACT.Emote, os.clock()) then
		warnOnce("an Emote start within Kit.Emotes.ReportGap of the player's last is ignored, so no food is put away")
		return
	end
	stow:emote(player, true)
end)

-- ---------------------------------------------------------------- CHEERS TO ALL and the food's toast
-- DalbitFood's names (FoodNames, required by its static path, as ClubNames is above), its server folder (FoodNames'
-- own) and the two modules CHEERS TO ALL needs: Eat (Eat.toast, the toast path) and ReplicatedStorage.DalbitFood's
-- Hand (Hand.itemKind, Hand.isDrink: which held kinds are drinks; FoodNames.MODULE.Hand). Found at the first CHEERS, nil
-- (warned once) while any is missing or fails to load
type Food = { eat: EatT, hand: HandT }
local food: Food? = nil

local function foodModules(): Food?
	if food ~= nil then
		return food
	end
	local ok, found = pcall(function(): Food
		local namesModule = ServerScriptService.DalbitFood.FoodNames
		local names = require(namesModule) :: FoodNamesT
		local server = namesModule.Parent :: Instance
		local eatModule = server:FindFirstChild(names.MODULE.Eat)
		local shared = ReplicatedStorage:FindFirstChild(names.MODULE.Shared)
		local handModule = if shared ~= nil then shared:FindFirstChild(names.MODULE.Hand) else nil
		assert(eatModule ~= nil and eatModule:IsA(MODULE_SCRIPT), "no ServerScriptService.DalbitFood.Eat")
		assert(handModule ~= nil and handModule:IsA(MODULE_SCRIPT), "no ReplicatedStorage.DalbitFood.Hand")
		return { eat = require(eatModule) :: EatT, hand = require(handModule) :: HandT }
	end)
	if not ok then
		warnOnce("DalbitFood's Eat or Hand did not load, so CHEERS TO ALL plays empty-handed: " .. tostring(found))
		return nil
	end
	food = found
	return found
end

-- the food's toast for the character; false (warned once) when it is refused or fails
local function toastWith(eat: EatT, character: Model): boolean
	local ok, stood, why = pcall(eat.toast, character)
	if not ok then
		warnOnce("Eat.toast failed, so CHEERS TO ALL plays empty-handed: " .. tostring(stood))
		return false
	elseif not stood then
		warnOnce("Eat.toast refused CHEERS TO ALL with a drink out (" .. tostring(why) .. "), so it plays empty-handed")
		return false
	end
	return true
end

-- the Cheers ask: a drink out raises the real glass through the food's toast (the client plays nothing); else, or when
-- the toast is refused, the player is too soon after their last ask or has no living character, the reply is Empty and
-- the client plays the emote as it is
cheersRemote.OnServerEvent:Connect(function(player: Player, id: unknown)
	if not LatestReply.valid(id) then
		warnOnce("a Cheers ask with an invalid sequence was refused")
		return
	end
	local character = player.Character
	local who = humanoidOf(player)
	local glass = false
	if character == nil or who == nil or who.Health <= 0 then
		warnOnce("a Cheers ask from a player with no living character raises no glass")
	elseif not limits.allow(player, ACT.Cheers, os.clock()) then
		warnOnce("a Cheers ask within Kit.Emotes.ReportGap of the player's last raises no glass")
	else
		local f = foodModules()
		if f ~= nil then
			local hand = f.hand
			-- a kind of Hand.DRINKS, the set Hand.isDrink reads (walked here, as a kind named by a string reaches
			-- Hand.isDrink's typed parameter only through a cast)
			local isDrink = function(kind: string): boolean
				for drink, on in hand.DRINKS do
					if drink == kind then
						return on
					end
				end
				return false
			end
			glass = EmoteFood.cheers(character:GetAttribute(HELD_KIND), isDrink, function(): boolean
				return toastWith(f.eat, character)
			end)
		end
	end
	cheersRemote:FireClient(player, if glass then N.Cheers.Glass else N.Cheers.Empty, id)
end)

-- the club's glowsticks Tool (ClubStickTool), required once at start; nil (warned once) when the club or the module
-- is missing or fails to load, and then the GLOWSTICKS switch and the hotbar do nothing
local function stickToolModule(): ClubStickToolT?
	local club = if CLUB ~= nil then ServerScriptService:FindFirstChild(CLUB) else nil
	local module = if club ~= nil and STICK_TOOL ~= nil then club:FindFirstChild(STICK_TOOL) else nil
	if module == nil or not module:IsA(MODULE_SCRIPT) then
		warnOnce("no ServerScriptService.DalbitClub.ClubStickTool, so no glowsticks Tool and no glow sticks")
		return nil
	end
	local ok, loaded = pcall(require, module)
	if not ok then
		warnOnce("ClubStickTool failed to load, so no glowsticks Tool and no glow sticks: " .. tostring(loaded))
		return nil
	end
	return loaded :: ClubStickToolT
end
local stickTool = stickToolModule()

-- the sticks follow the Tool: in hand on a living character, on; put away, dead or gone, off. The subscription lasts
-- as long as the script
if stickTool ~= nil then
	stickTool.changed(function(player: Player, on: boolean)
		session:sticks(player, on)
	end)
end

-- the toggle equips or puts away the Tool: on needs a living character and the limiter's Sticks act (SticksGap); off
-- always goes through
local function toggle(player: Player, on: boolean)
	local who = humanoidOf(player)
	if on and (who == nil or who.Health <= 0) then
		warnOnce("a Sticks toggle on from a player with no living character is ignored")
		return
	end
	if stickTool == nil then
		warnOnce("a Sticks toggle with no ClubStickTool is ignored")
		return
	end
	if on and not limits.allow(player, ACT.Sticks, os.clock()) then
		warnOnce("a Sticks toggle on within Kit.Emotes.SticksGap of the player's last is ignored")
		return
	end
	stickTool.set(player, on)
end

-- the club's ClubThrow module, found by its names table at each throw (nil, warned once, while either is missing)
local function clubThrow(): ModuleScript?
	local shared = if CLUB ~= nil then ReplicatedStorage:FindFirstChild(CLUB) else nil
	local namesModule = if shared ~= nil then shared:FindFirstChild(CLUB_THROW_NAMES) else nil
	local server = if CLUB ~= nil then ServerScriptService:FindFirstChild(CLUB) else nil
	if namesModule == nil or not namesModule:IsA("ModuleScript") or server == nil then
		warnOnce("no DalbitClub ClubThrowNames or server folder, so throws are dropped")
		return nil
	end
	local ok, names = pcall(require, namesModule)
	if not ok then
		warnOnce("ClubThrowNames failed to load, so throws are dropped: " .. tostring(names))
		return nil
	end
	local module = server:FindFirstChild((names :: ClubThrowNamesT).Module.ClubThrow)
	if module == nil or not module:IsA("ModuleScript") then
		warnOnce("no ClubThrow module in ServerScriptService.DalbitClub, so throws are dropped")
		return nil
	end
	return module
end

-- each player's last throw time (os.clock), cleared when they leave
local lastThrow: { [Player]: number } = {}

-- the throw: a finite aim of some length, the player's limiter, the glowsticks held and a living character, then the
-- club makes it
local function throw(player: Player, aim: unknown)
	if typeof(aim) ~= "Vector3" then
		warnOnce("a Sticks throw whose aim is not a Vector3 is ignored")
		return
	end
	local v = aim :: Vector3
	local x, y, z = ThrowRules.aim(v.X, v.Y, v.Z, ThrowConfig.MinAim)
	if x == nil or y == nil or z == nil then
		warnOnce("a Sticks throw whose aim is not finite or not longer than ThrowConfig.MinAim is ignored")
		return
	end
	local now = os.clock()
	if not ThrowRules.allow(lastThrow[player], now, ThrowConfig.Gap) then
		warnOnce("a Sticks throw within ThrowConfig.Gap of the player's last is ignored")
		return
	end
	lastThrow[player] = now
	local who = humanoidOf(player)
	if player:GetAttribute(E.SticksAttribute) ~= true or who == nil or who.Health <= 0 then
		warnOnce("a Sticks throw from a player not holding the glowsticks, or with no living character, is ignored")
		return
	end
	local module = clubThrow()
	if module == nil then
		return
	end
	local ok, err = pcall(function()
		return (require(module) :: ClubThrowT).throw(player, Vector3.new(x, y, z))
	end)
	if not ok then
		warnOnce("ClubThrow.throw failed: " .. tostring(err))
	end
end

-- the Sticks remote: a boolean is the toggle, the Throw verb a throw with its aim, anything else is ignored
sticksRemote.OnServerEvent:Connect(function(player: Player, first: unknown, aim: unknown)
	local verb = ThrowRules.verb(first, N.Sticks.Throw)
	if verb == ThrowRules.VERB.Toggle then
		toggle(player, first :: boolean)
	elseif verb == ThrowRules.VERB.Throw then
		throw(player, aim)
	else
		warnOnce("a Sticks event that is neither a boolean toggle nor the Throw verb is ignored")
	end
end)

-- each player's connections, disconnected when they leave: their character events, and the current character's Died
-- (replaced at each spawn)
type Watch = { connections: { RBXScriptConnection }, died: RBXScriptConnection? }
local watching: { [Player]: Watch } = {}

local function watch(player: Player)
	local w: Watch = { connections = {}, died = nil }
	watching[player] = w
	local function bind(character: Model)
		local who = character:WaitForChild(ROBLOX.Humanoid, 10)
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
			dropHeld(player)
			session:gone(player)
			stow:gone(player)
		end)
		if stickTool ~= nil then
			stickTool.give(player)
		end
	end
	table.insert(w.connections, player.CharacterAdded:Connect(bind))
	table.insert(
		w.connections,
		player.CharacterRemoving:Connect(function()
			dropHeld(player)
			session:gone(player)
			stow:gone(player)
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
	dropHeld(player)
	dancesIn.forget(player)
	session:gone(player)
	stow:gone(player)
	lastThrow[player] = nil
	limits.forget(player)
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
-- the server ends the player's dance and tells their client (Stop)
local function endDance(player: Player)
	dropHeld(player)
	session:leave(player)
	stop:FireClient(player)
end
RunService.Heartbeat:Connect(function()
	for _, player in session:paired(pairedNow) do
		local who = humanoidOf(player)
		if who ~= nil and who.MoveDirection.Magnitude * who.WalkSpeed > E.StopSpeed then
			endDance(player)
		end
	end
end)

-- a pair is the Dance hold LiftBodies.place frees a character from (as a walk-off ends it), for the script's lifetime
LiftBodies.holdBy(LiftBodies.Holder.Dance, {
	holds = function(model: Model): boolean
		local player = Players:GetPlayerFromCharacter(model)
		return player ~= nil and session:partner(player) ~= nil
	end,
	free = function(model: Model)
		local player = Players:GetPlayerFromCharacter(model)
		if player ~= nil then
			endDance(player)
		end
	end,
})

config.Parent = folder
