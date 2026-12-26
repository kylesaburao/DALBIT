--!strict
-- A player's trays on shift (brief 61 item 88, the TRAY; docs/detail-notes/61/mech-design.md "Trays"): the runtime of
-- StaffBus.carry, setDown, stow and unstow over TrayCarry's book (S.trays), so a player's tray goes through the same
-- sets as an NPC server's and nothing is laid twice. The bookkeeping is StaffBus's (pure: hold, stepHand, lower,
-- stowHand, unstowHand, release over S.staffBook.hands, keyed by the player); this is its Roblox side.
--
-- The hand: TrayCarry's grip and stack at the player's grip hand (Kit.Food.Eat.GripPart, or GripPartLeft for a
-- LEFT-HANDED player, Kit.Food.Hand.LeftHandedAttr; their R6 arms without one), the trays under the character, and the
-- one-handed Kit.Npc.Anim.CarryTray looped at Kit.Food.Tools.HoldPriority (the hold pose's, which yields to it) while
-- the hand holds a tray with the TRAY out. Stowed, the trays are parented inside the TRAY Tool (welds kept) and the
-- animation stops; out again, they come back to the character and the next step re-grips them. The tray flag is this
-- module's: ToolPose's pose.tray (ServerScriptService.DalbitFood.ToolPose) is set on the character while the hand holds
-- a tray with the TRAY out and cleared whenever that ends (stowed, set down, let go, released), so the work tools' hold
-- pose yields to CarryTray and plays again after it.
-- Each Life pass (Kit.Npc.ControlTick, Life.server's) every player's hand is stepped with the tickets DalbitWork's getter
-- (StaffBus.playerTickets) says the player's Carry or Lift holds now, so a job that ended by any path lets its set go
-- by TrayCarry's rule. A grip on a body that is gone (a respawn) is made again on the new one; as a character is
-- removed its trays are taken out of it first, so they outlive the body.
--
--   LifeHands.holdOf(player) -> (BasePart?, Instance?)   the player's grip hand and where its trays go (the stowed
--                                       TRAY Tool, else the character); LifeJobs.trayOps' placing and grip read it
--   LifeHands.isPlayer(who) -> boolean  whether a hand's owner is a player (else an NPC server's record)
--   LifeHands.init()                    StaffBus.carry, setDown, stow and unstow filled, the tick started and each
--                                       leaving player's hand released (S.trayOps must be set first: LifeJobs.init)
--   LifeHands.teardown()                the slots cleared and every hand released (the tick ends with S.alive)
-- Kit values: Kit.Npc (ControlTick, Anim.CarryTray, JobWarnGap), Kit.Food.Eat (GripPart, GripPartR6, GripPartLeft,
-- GripPartLeftR6), Kit.Food.Hand.LeftHandedAttr, Kit.Food.Tools (HoldPriority, Anims' Hold and HoldLeft).
-- Mirror of studio/npc/LifeHands.luau in the project folder.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local D = require("./LifeDeps")
local S = require("./LifeState")
local StaffBus = require("./StaffBus")
local TableJobs = require("./TableJobs")
local TrayCarry = require("./TrayCarry")
local ToolPose = require(ServerScriptService.DalbitFood.ToolPose)

local Kit, Kitchen, NpcBody = D.Kit, D.Kitchen, D.NpcBody
local C = Kit.Npc
local EAT = Kit.Food.Eat

local LifeHands = {}

local MODULE = "LifeHands: "
-- the tray flag's writer (the hold pose's ids and priority, Kit's)
local POSE = ToolPose.new({
	ids = C.Anim,
	hold = Kit.Food.Tools.Anims.Hold,
	holdLeft = Kit.Food.Tools.Anims.HoldLeft,
	priority = Kit.Food.Tools.HoldPriority,
}, "LifeHands")
-- the rate-limited warnings' reasons (S.jobWarned, Kit.Npc.JobWarnGap apart)
local WARN = table.freeze({
	NoTicket = "LifeHands.NoTicket",
	NoGetter = "LifeHands.NoGetter",
	Getter = "LifeHands.Getter",
	Step = "LifeHands.Step",
	NoAnimator = "LifeHands.NoAnimator",
	Priority = "LifeHands.Priority",
})
-- Roblox's class names read here
local ROBLOX = table.freeze({ Player = "Player", BasePart = "BasePart", Humanoid = "Humanoid", Animator = "Animator" })

local NO_STEP: TrayCarry.Step = table.freeze({ tickets = {}, lift = false, atPost = false })

local function warnOnce(reason: string, message: string)
	if TableJobs.warnDue(S.jobWarned, reason, os.clock(), C.JobWarnGap) then
		warn(MODULE .. message)
	end
end

function LifeHands.isPlayer(who: any): boolean
	return typeof(who) == "Instance" and who:IsA(ROBLOX.Player)
end

-- the player's grip hand on its character now, or nil
local function gripOf(player: Player): BasePart?
	local char = player.Character
	if char == nil then
		return nil
	end
	local left = player:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
	local hand = char:FindFirstChild(if left then EAT.GripPartLeft else EAT.GripPart)
	if hand == nil then
		hand = char:FindFirstChild(if left then EAT.GripPartLeftR6 else EAT.GripPartR6)
	end
	return if hand ~= nil and hand:IsA(ROBLOX.BasePart) then hand :: BasePart else nil
end

function LifeHands.holdOf(player: Player): (BasePart?, Instance?)
	local holder = StaffBus.handOf(S.staffBook, player)
	local tool = if holder ~= nil then holder.stowed else nil
	if tool ~= nil and tool.Parent ~= nil then
		return gripOf(player), tool
	end
	return gripOf(player), player.Character
end

-- every tray the hand holds
local function traysOf(holder: StaffBus.Holder): { any }
	local out = {}
	for _, set in holder.hand.sets do
		for _, tray in set.trays do
			table.insert(out, tray)
		end
	end
	return out
end

-- what the player's Carry or Lift holds now, from DalbitWork's getter, as TrayCarry's step; none (warned) with no
-- getter or a failing one, so the sets are let go
local function stepOf(player: Player): TrayCarry.Step
	local getter = StaffBus.playerTickets
	if getter == nil then
		warnOnce(WARN.NoGetter, "StaffBus.playerTickets is not set: a player's trays are let go")
		return NO_STEP
	end
	local ok, ids, lift = pcall(getter, player)
	if not ok or type(ids) ~= "table" then
		warnOnce(WARN.Getter, "StaffBus.playerTickets failed: " .. tostring(ids) .. "; a player's trays are let go")
		return NO_STEP
	end
	local tickets = {}
	for _, id in ids do
		local t = if type(id) == "number" then Kitchen.get(S.kitchen, id) else nil
		if t ~= nil then
			table.insert(tickets, t)
		end
	end
	return { tickets = tickets, lift = lift == true, atPost = false }
end

-- the CarryTray loop playing while the hand holds a tray with the TRAY out, stopped otherwise
local function syncAnim(player: Player, holder: StaffBus.Holder)
	local want = holder.stowed == nil and TrayCarry.holds(holder.hand) and player.Character ~= nil
	local char = player.Character
	if char ~= nil and ToolPose.trayHeld(char) ~= want then
		POSE.tray(char, want)
	end
	if not want then
		if holder.track ~= nil then
			holder.track:Stop(C.Fade)
			holder.track = nil
		end
		return
	end
	if holder.track ~= nil then
		return
	end
	local humanoid = (char :: Model):FindFirstChildOfClass(ROBLOX.Humanoid)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(ROBLOX.Animator) else nil
	if animator == nil then
		warnOnce(WARN.NoAnimator, player.Name .. " has no Animator: the tray is held without CarryTray")
		return
	end
	local priority = Enum.AnimationPriority:FromName(Kit.Food.Tools.HoldPriority)
	if priority == nil then
		warnOnce(WARN.Priority, "no Enum.AnimationPriority." .. Kit.Food.Tools.HoldPriority .. ": CarryTray is skipped")
		return
	end
	local track = NpcBody.loadTrack(animator :: Animator, C.Anim.CarryTray, priority, true)
	if track ~= nil then
		track:Play(C.Fade)
		holder.track = track
	end
end

-- one player's hand on a Life tick: a grip on a body that is gone made again, then the step and the animation
local function stepPlayer(player: Player, holder: StaffBus.Holder)
	if holder.stowed == nil and TrayCarry.holds(holder.hand) then
		local hand = gripOf(player)
		local grip = holder.hand.grip
		if hand ~= nil and (grip == nil or grip.Part0 ~= hand) then
			holder.hand.restack = true
		end
	end
	StaffBus.stepHand(S.staffBook, player, stepOf(player), S.trays, S.trayOps)
	syncAnim(player, holder)
end

-- the character's removal: its trays taken out of it (and out of a Backpack's TRAY Tool) first, so they outlive it, and
-- the hand unstowed (StaffBus.bodyGone), so the next step re-grips them at the new body whatever runs first
local function link(player: Player, holder: StaffBus.Holder)
	if holder.link ~= nil then
		return
	end
	holder.link = player.CharacterRemoving:Connect(function()
		StaffBus.bodyGone(S.staffBook, player, S.trayOps)
		holder.track = nil
	end)
end

local function carry(player: Player, ticketId: number): boolean
	local ticket = if type(ticketId) == "number" then Kitchen.get(S.kitchen, ticketId) else nil
	if ticket == nil then
		warnOnce(WARN.NoTicket, "carry for no kitchen ticket " .. tostring(ticketId) .. ": nothing is held")
		return false
	end
	-- a lower-floor tray still on the car's rack comes off it as at StaffBus.unload; a later step takes its set
	if S.aboard[ticketId] ~= nil then
		S.toUnload[ticketId] = true
	end
	local held = StaffBus.hold(S.staffBook, player, ticket, stepOf(player), S.trays, S.trayOps)
	local holder = StaffBus.handOf(S.staffBook, player)
	if holder ~= nil then
		link(player, holder)
		syncAnim(player, holder)
	end
	return held
end

local function setDown(player: Player, ticketId: number): (boolean?, TrayCarry.Receipt?)
	if type(ticketId) ~= "number" then
		return nil, nil
	end
	return StaffBus.lower(S.staffBook, player, ticketId, S.trayOps)
end

local function stow(player: Player, tool: Instance)
	local holder = StaffBus.handOf(S.staffBook, player)
	if holder == nil then
		return
	end
	StaffBus.stowHand(S.staffBook, player, tool)
	for _, tray in traysOf(holder) do
		tray.Parent = tool
	end
	syncAnim(player, holder)
end

local function unstow(player: Player)
	local holder = StaffBus.handOf(S.staffBook, player)
	if holder == nil then
		return
	end
	StaffBus.unstowHand(S.staffBook, player)
	stepPlayer(player, holder)
end

-- the player's hand let go (its sets by TrayCarry's rule), its animation stopped and its connection dropped
local function release(player: any)
	local holder = StaffBus.release(S.staffBook, player, S.trays, S.trayOps)
	if holder == nil then
		return
	end
	if holder.track ~= nil then
		holder.track:Stop(C.Fade)
		holder.track = nil
	end
	local char = if LifeHands.isPlayer(player) then player.Character else nil
	if char ~= nil and ToolPose.trayHeld(char) then
		POSE.tray(char, false)
	end
	if holder.link ~= nil then
		holder.link:Disconnect()
		holder.link = nil
	end
end

-- a player's step that errored: warned, and the next tick tries again
local function stepFailed(err: any)
	warnOnce(WARN.Step, "a player's tray step failed: " .. tostring(err))
end

-- every player's hand stepped each Life tick while the house runs (S.alive: LifeController.teardown ends it)
local function tick()
	while S.alive do
		task.wait(C.ControlTick)
		local book = S.staffBook
		if not S.alive then
			return
		elseif book == nil then
			continue -- LifeSetup.init has not made the book yet: no hand to step
		end
		for player, holder in book.hands do
			xpcall(stepPlayer, stepFailed, player, holder)
		end
	end
end

function LifeHands.init()
	StaffBus.carry = carry
	StaffBus.setDown = setDown
	StaffBus.stow = stow
	StaffBus.unstow = unstow
	local leaving: RBXScriptConnection = Players.PlayerRemoving:Connect(release)
	table.insert(S.connections, leaving)
	task.spawn(tick)
end

function LifeHands.teardown()
	StaffBus.carry, StaffBus.setDown, StaffBus.stow, StaffBus.unstow = nil, nil, nil, nil
	local book = S.staffBook
	if book == nil then
		return
	end
	for player in table.clone(book.hands) do
		release(player)
	end
end

return table.freeze(LifeHands)
