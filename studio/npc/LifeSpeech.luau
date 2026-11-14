--!strict
-- What the house life's staff say (brief 22 item 45, brief 31 6b3-E): a server's line as it begins a job, and a goodbye
-- to every party walking out, each said through StaffSpeech (the bubble route and the rate limit) from StaffLines' table.
--
--   LifeSpeech.speakJob(s)    -- a server that has just begun acting on its job says the job's line (StaffLines' action
--                             -- named after the kind; Cook and Lift say nothing). A delivery names what it brings: a
--                             -- player's basket by the menu's names (LifeLinks.menuItem), else the ticket's kitchen
--                             -- classes (also where LifeLinks finds no menu, which it warns about once), a plain line
--                             -- when the ticket is gone
--   LifeSpeech.farewellStep(p) -- a party walking out (Leave) hears a goodbye once: from the staff member nearest its
--                             -- first guest on the same floor (the main floor or the lower floor) within FarewellReach
--                             -- (the host as it passes the host's post, else a server, a bartender or any posted
--                             -- worker near it); not one a player stands in for (StaffBus) or the host while it leads.
--                             -- Until someone is near, and the rate limit lets the line through, it is tried again on
--                             -- the next pass
--   LifeSpeech.postStep(players) -- the posted workers' greetings (Kit.Npc.Speech.Greeters: the coat check, ECLIPSE's
--                             -- security and VIP host, the hall DJ, every bartender, the cart's included): a guest (a
--                             -- player or a party's guest) coming within PostReach of the worker's post while the worker
--                             -- stands there is greeted once a visit; a visit ends when the guest walks out of reach or
--                             -- leaves the house. One greeting per line: guests in reach when it is said, and guests
--                             -- arriving while its bubble is up (TextChatService's BubbleChatConfiguration.BubbleDuration), share it. One rate-limited try a pass
--                             -- while a guest stays near and ungreeted
-- Kit values: Kit.Npc.Speech (MaxItems, FarewellReach, PostReach, Greeters), Kit.Food.Table.KitchenClass.
-- Mirror of studio/npc/LifeSpeech.luau in the project folder.

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any
local LifeGeo = require(DalbitNpcs.LifeGeo) :: any
local LifeLinks = require(DalbitNpcs.LifeLinks) :: any
local StaffSpeech = require(DalbitNpcs.StaffSpeech) :: any

local Kit, Kitchen, StaffLines, StaffBus = D.Kit, D.Kitchen, D.StaffLines, D.StaffBus
local SPEECH = Kit.Npc.Speech
local ACTION = StaffLines.ACTION
local JOB_ACTION = StaffLines.jobActions(N.Job)

local LifeSpeech = {}

local TextChatService = game:GetService("TextChatService")
local warnedNoBubbleConfig = false

-- how long a staff bubble stays up: the place's BubbleChatConfiguration.BubbleDuration. Without the configuration the
-- greeting has no window (0), with one warning
local function bubbleLife(): number
	local config = TextChatService:FindFirstChildOfClass(N.Class.BubbleChatConfiguration)
	if config ~= nil then
		return config.BubbleDuration
	end
	if not warnedNoBubbleConfig then
		warnedNoBubbleConfig = true
		warn("LifeSpeech: TextChatService has no BubbleChatConfiguration; greetings have no bubble window")
	end
	return 0
end

-- what a delivery names (StaffLines.carry)
local function carryLine(job: any): string
	local t = if job.ticket ~= nil then Kitchen.get(S.kitchen, job.ticket) else nil
	local items = if t ~= nil then t.items else {}
	local payload = if t ~= nil then t.payload else nil
	local entries = {}
	if type(payload) == "table" and type(payload.basket) == "table" then
		entries = StaffLines.menuEntries(payload.basket, items, LifeLinks.menuItem, Kit.Food.Table.KitchenClass)
	end
	if #entries == 0 then
		entries = StaffLines.classEntries(items)
	end
	return StaffLines.carry(entries, SPEECH.MaxItems, S.rng)
end

function LifeSpeech.speakJob(s: any)
	local job = s.m.job
	local action = if s.m.state == N.Server.Acting and job ~= nil then JOB_ACTION[job.kind] else nil
	if action ~= nil and s.npc ~= nil then
		StaffSpeech.say(s.npc.model, action, if action == ACTION.Carry then carryLine(job) else nil)
	end
end

-- the staff member who says a leaving party's goodbye (see the header), or nil
local function farewellSpeaker(at: Vector3): any
	local floor = LifeGeo.floorAt(at)
	local best, bestD = nil, SPEECH.FarewellReach
	for _, r in S.staff do
		local npc = r.npc
		local free = StaffBus.holder(S.staffBook, r) == nil
			and not (r.entry.role == N.Role.Host and S.host.leading == true)
		if npc ~= nil and npc.model.Parent ~= nil and free then
			local d = (npc.root.Position - at).Magnitude
			if d <= bestD and LifeGeo.floorAt(npc.root.Position) == floor then
				best, bestD = r, d
			end
		end
	end
	return best
end

function LifeSpeech.farewellStep(p: any)
	if p.farewell ~= nil or p.state ~= N.State.Leave or p.members == nil then
		return
	end
	local m = p.members[1]
	local root = if m ~= nil and m.npc ~= nil then m.npc.root else nil
	if root == nil then
		return
	end
	local speaker = farewellSpeaker(root.Position)
	if speaker ~= nil and StaffSpeech.say(speaker.npc.model, ACTION.Goodbye) then
		p.farewell = true
	end
end

-- every guest in the house now, by key (a player, or a party's member record) -> its root part
local function guestRoots(players: { Player }): { [any]: BasePart }
	local out: { [any]: BasePart } = {}
	for _, player in players do
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild(N.Inst.HumanoidRootPart) else nil
		if root ~= nil and root:IsA("BasePart") then
			out[player] = root
		end
	end
	for _, p in S.parties do
		for _, m in if p.members ~= nil then p.members else {} do
			if m.npc ~= nil and m.npc.root ~= nil then
				out[m] = m.npc.root
			end
		end
	end
	return out
end

-- one posted worker's greetings: a guest within PostReach of its post, while the worker stands there, is greeted once
-- a visit, one greeting per line while its bubble is up (StaffLines.greetNear; r.greeted: seen guest -> true till it
-- walks out of reach or out of the house, and upto when the bubble ends)
local function greetStep(r: any, action: string, guests: { [any]: BasePart })
	local at = r.post.at
	local state = r.greeted
	if state == nil then
		state = { seen = {}, upto = 0 }
		r.greeted = state
	end
	local seen = state.seen
	for key in seen do
		local present: BasePart? = guests[key]
		if present == nil then
			seen[key] = nil
		end
	end
	if (r.npc.root.Position - at).Magnitude > SPEECH.PostReach then
		return
	end
	local near = {}
	for key, root in guests do
		if (root.Position - at).Magnitude > SPEECH.PostReach then
			seen[key] = nil
		else
			table.insert(near, key)
		end
	end
	StaffLines.greetNear(state, near, os.clock(), bubbleLife(), function()
		return StaffSpeech.say(r.npc.model, action)
	end)
end

function LifeSpeech.postStep(players: { Player })
	local guests = guestRoots(players)
	for _, r in S.staff do
		local action = SPEECH.Greeters[r.entry.role]
		local npc = r.npc
		if action ~= nil and npc ~= nil and npc.model.Parent ~= nil and StaffBus.holder(S.staffBook, r) == nil then
			greetStep(r, action, guests)
		end
	end
end

return table.freeze(LifeSpeech)
