--!strict
-- The staff's chat-bubble route (brief 22 item 45, brief 31 6b3-E): the one way any NPC staff member says a line, for
-- the house life (LifeSpeech) and for other systems' staff (DalbitClub's, by requiring this module). A line goes over
-- the speaker's head (its root part where the body has none) on every client through the house's HostLine
-- (ReplicatedStorage.DalbitHouse.HostLine, made by LifeSetup), and HouseClient shows it with
-- TextChatService:DisplayBubble. StaffLines picks the line and holds the rules of the rate limit. With the client
-- animation switch on (NpcAnimSlots.enabled, brief 61 item 242) the remote also carries a server-time stamp, and each
-- client shows the bubble when its own ListenerClock reaches it; off, it carries none and shows at once.
--
--   StaffSpeech.say(model, action?, text?, at?) -> boolean -- text, else a line of StaffLines' action (StaffSpeech.ACTION),
--                            -- over model's head, when the rate limit allows: one line per speaker every
--                            -- Kit.Npc.Speech.Gap seconds, and at most Max lines per Window on each floor (the main
--                            -- floor, the lower floor; LifeGeo.floorAt of the head). Whether it was said. With text
--                            -- given, action may be nil (the rate limit keys on the speaker, not the action). A
--                            -- removed model, a missing HostLine, neither text nor action, an action with no lines or a
--                            -- model with no part to speak from is warned about (rate-limited, Kit.Npc.Speech.WarnGap)
--                            -- and skipped. at: the server time (workspace:GetServerTimeNow()) the line is said at,
--                            -- now where nil (a hype DJ's line passes its drop move's start); sent only with the switch on
--   StaffSpeech.send(remote, part, line?, at?) -- the one HostLine send, unlimited (say's, and LifeHost's greeting with
--                            -- no line): part and line, plus with the switch on the stamp at (now where nil)
--   StaffSpeech.ACTION       -- StaffLines.ACTION, the actions a caller names
-- State: this module owns the rate limit's book (StaffLines.newBook, speakers as weak keys), its warnings' book and
-- its own Random; nothing else reads or writes them.
-- Kit values: Kit.Npc.Speech (Gap, Window, Max, WarnGap).
-- ModuleScript at ServerScriptService.DalbitNpcs.StaffSpeech. Mirror of studio/npc/StaffSpeech.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local D = require("./LifeDeps")
local N = require("./LifeNames")
local LifeGeo = require("./LifeGeo")
local NpcAnimSlots = require("./NpcAnimSlots")
local StaffLines = require("./StaffLines")
local TableJobs = require("./TableJobs")

local SPEECH = D.Kit.Npc.Speech

local StaffSpeech = {}
StaffSpeech.ACTION = StaffLines.ACTION

-- this module's own state (see the header)
local book = StaffLines.newBook()
local warned: { [string]: number } = {}
local random = Random.new()
-- StaffLines' draw over this module's Random
local rng: StaffLines.Rng = {
	NextInteger = function(_, min: number, max: number): number
		return random:NextInteger(min, max)
	end,
}

local function warnLimited(reason: string, message: string)
	if TableJobs.warnDue(warned, reason, os.clock(), SPEECH.WarnGap) then
		warn("StaffSpeech: " .. message)
	end
end

-- the house's HostLine, or nil while the house life has not made it
local function relay(): RemoteEvent?
	local house = ReplicatedStorage:FindFirstChild(N.Inst.DalbitHouse)
	local remote = if house ~= nil then house:FindFirstChild(N.Inst.HostLine) else nil
	if remote ~= nil and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

-- the part a line shows over: the head, else the root part
local function speakingPart(model: Model): BasePart?
	for _, name in { N.Inst.Head, N.Inst.HumanoidRootPart } do
		local part = model:FindFirstChild(name)
		if part ~= nil and part:IsA("BasePart") then
			return part
		end
	end
	return model.PrimaryPart
end

function StaffSpeech.send(remote: RemoteEvent, part: Instance, line: string?, at: number?)
	if NpcAnimSlots.enabled() then
		remote:FireAllClients(part, line, if at ~= nil then at else workspace:GetServerTimeNow())
	else
		remote:FireAllClients(part, line)
	end
end

function StaffSpeech.say(model: Model, action: string?, text: string?, at: number?): boolean
	if model.Parent == nil then
		warnLimited("Gone:" .. model.Name, model.Name .. "'s line skipped: its body is gone")
		return false
	end
	local remote = relay()
	if remote == nil then
		warnLimited("NoHostLine", "a staff line skipped: ReplicatedStorage.DalbitHouse has no HostLine")
		return false
	end
	local line: string? = text
	if line == nil then
		if action == nil then
			warnLimited("NoAction", model.Name .. "'s line skipped: neither a text nor an action was given")
			return false
		end
		line = StaffLines.line(action, rng)
		if line == nil then
			warnLimited("NoLine:" .. action, "no line for the action " .. action)
			return false
		end
	end
	local part = speakingPart(model)
	if part == nil then
		warnLimited("NoPart:" .. model.Name, model.Name .. "'s line skipped: it has no head or root part")
		return false
	end
	if not StaffLines.allow(book, model, LifeGeo.floorAt(part.Position), os.clock(), SPEECH) then
		return false
	end
	StaffSpeech.send(remote, part, line, at)
	return true
end

return table.freeze(StaffSpeech)
