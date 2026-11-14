--!strict
-- The player-flown sky cars' remote (brief 69 items 1, 10, 13, 18, 20, 25-27, 38, 44, 47 and 48; docs/ops/architecture.md
-- P3): the one RemoteEvent SkyCarPilotNames.Remote in ReplicatedStorage.DalbitSkyCar, made by the server, its handler
-- and its replies. Every name below is SkyCarPilotNames'.
--   SkyCarPilotRemotes.make(folder) -> RemoteEvent   the remote under folder, made once (an existing one is reused)
--   SkyCarPilotRemotes.listen(remote, verbs, goals, now) -> Scope   the handler, held in the returned scope;
--                                                    verbs[verb](player, request) acts on one checked request, and for
--                                                    a goal event (SkyCarPilotCheck.kept) goals.check(player, request)
--                                                    reads it on arrival into a SkyCarPilotCheck.Event (nil: dropped,
--                                                    the check's own warning) and goals.deliver(player, verb, event)
--                                                    acts on it (SkyCarPilotServer's)
--   SkyCarPilotRemotes.send(remote, player, reply, payload)   a Section or Rows reply to one player
--   SkyCarPilotRemotes.failed(remote, player, what, reason)   a Failed reply to one player
-- The protocol (for the screens):
--   client -> server   remote:FireServer(verb, arg), verb a Verb:
--     Summon             SUMMON SKY CAR (VIP or staff, once the cooldown has passed): a car drops in beside the
--                        player, or at the nearest open spot outside when they are indoors (Attr.Outside on it)
--     SendAway [car]     no arg: the sender's own car, at once (no confirm). car (a whole number from 1, a Rows row's
--                        car): staff sending another player's car away; the screen confirms first
--                        (SkyCarPilotRules.sendAway gives Confirm), the server checks the sender is staff. Its riders
--                        are set down first
--     Lock, Unlock       the pilot's LOCK on their own car (seats to friends); the car's Attr.Locked shows it
--     Exit               the pilot steps out; refused (TooHigh) unless the car is low by the server's own ray
--     Flew               the pilot's client: the car moved off from stopped (FIRST FLIGHT, CARRY FIVE FRIENDS)
--     Touchdown roof     the pilot's client: the car just landed, roof (a boolean) on a rooftop (LAND ON A ROOFTOP); the
--                        server pays the rooftop only where its own ray agrees
--     Section            the VIP tab's state, answered with Section
--     Rows               staff only: the staff panel's rows, answered with Rows
--   server -> client   remote.OnClientEvent(reply, payload...):
--     Section, section   { summon: SkyCarPilotRules.Summon value (Ready, Wait, Locked), wait: whole seconds left when
--                        sent (0 unless Wait), readyAt: the server clock (workspace:GetServerTimeNow()) at which summon
--                        is Ready (0 unless Wait: the screen counts down to it), getVip: show GET VIP, sendAway: the
--                        player has a car out, car: that car's registry number or nil }. Sent on a Section request and
--                        pushed whenever the player's car or cooldown changes, or their VIP or staff attribute does
--     Rows, rows         { { car: number, plate: string (Kit.SkyCar.Pilot.Plates' word), pilot: string (the owner's
--                        DisplayName), riders: number (players aboard besides the pilot) } }, by car. Sent on a staff
--                        Rows request and after a staff's SendAway
--     Failed, what, reason   what: the refused Verb, or Prompt.Fly or Prompt.Ride for a refused prompt press; reason a
--                        Reason (NoAccess, Cooldown, NoSpot, Busy, NotYours, NoCar, TooHigh, Moving, Full, Locked)
-- Each call: SkyCarPilotCheck.request (the verb known, its arg typed and in range), then DalbitShared.Limiter with
-- Kit.SkyCar.Pilot.Limits, then the verb's handler. A call that is no Verb, has a bad arg or comes too soon is warned
-- once per reason and not answered (the client's value never echoed). A goal event (Flew, Touchdown; item 69) is never
-- dropped for coming too soon: it is checked when it arrives (the car the sender pilots then, its roof and low then),
-- queued per sender and verb (SkyCarPilotCheck.enqueue: the same car's merged), and delivered one at a time as the
-- limiter lets each through, the next tried its verb's gap later. A leaving player's limiter record and queues are
-- dropped.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotRemotes. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotRemotes.luau.
local Players = game:GetService("Players")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local Limiter = require("../../ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarPilotNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames")
local SkyCarPilotCheck = require("./SkyCarPilotCheck")

export type Handler = (player: Player, request: SkyCarPilotCheck.Request) -> ()
export type Verbs = { [string]: Handler }
type Event = SkyCarPilotCheck.Event
export type Goals = {
	check: (player: Player, request: SkyCarPilotCheck.Request) -> Event?,
	deliver: (player: Player, verb: SkyCarPilotNames.Verb, event: Event) -> (),
}

local MODULE = "DalbitSkyCar.SkyCarPilotRemotes: "
-- why a checked call was still dropped
local TOO_SOON = "too soon after the last"

local say = SayOnce.new(warn)

local SkyCarPilotRemotes = {}

function SkyCarPilotRemotes.make(folder: Instance): RemoteEvent
	local found = folder:FindFirstChild(SkyCarPilotNames.Remote)
	if found ~= nil and found:IsA("RemoteEvent") then
		return found
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = SkyCarPilotNames.Remote
	remote.Parent = folder
	return remote
end

function SkyCarPilotRemotes.send(remote: RemoteEvent, player: Player, reply: SkyCarPilotNames.Reply, payload: unknown)
	remote:FireClient(player, reply, payload)
end

function SkyCarPilotRemotes.failed(remote: RemoteEvent, player: Player, what: string, reason: SkyCarPilotNames.Reason)
	remote:FireClient(player, SkyCarPilotNames.Reply.Failed, what, reason)
end

function SkyCarPilotRemotes.listen(remote: RemoteEvent, verbs: Verbs, goals: Goals, now: () -> number): Scope.Scope
	local scope = Scope.new()
	local gaps = Kit.SkyCar.Pilot.Limits
	local limiter = Limiter.new(gaps, say)
	-- each sender's waiting goal events by verb, and whether a delivery is scheduled for that verb
	local queues: { [Player]: { [string]: { Event } } } = {}
	local scheduled: { [Player]: { [string]: boolean } } = {}

	local function flush(player: Player, verb: SkyCarPilotNames.Verb)
		local mine = queues[player]
		local queue = if mine ~= nil then mine[verb] else nil
		local marks = scheduled[player]
		if queue == nil or marks == nil then
			return
		end
		marks[verb] = nil
		if #queue > 0 and limiter.allow(player, verb, now()) then
			local first = table.remove(queue, 1) :: Event
			goals.deliver(player, verb, first)
		end
		if #queue > 0 then
			marks[verb] = true
			task.delay((gaps :: { [string]: number })[verb], flush, player, verb)
		end
	end

	local function keep(player: Player, request: SkyCarPilotCheck.Request)
		local event = goals.check(player, request)
		if event == nil then
			return
		end
		local mine = queues[player] or {}
		queues[player] = mine
		local marks = scheduled[player] or {}
		scheduled[player] = marks
		local queue = mine[request.verb] or {}
		mine[request.verb] = queue
		SkyCarPilotCheck.enqueue(queue, event)
		if not marks[request.verb] then
			flush(player, request.verb)
		end
	end

	scope:add(remote.OnServerEvent:Connect(function(player: Player, verb: unknown, arg: unknown)
		local request, refusal = SkyCarPilotCheck.request(verb, arg)
		if request == nil then
			say(tostring(refusal), MODULE .. "a call was refused: " .. tostring(refusal))
			return
		end
		if SkyCarPilotCheck.kept(request.verb) then
			keep(player, request)
			return
		end
		if not limiter.allow(player, request.verb, now()) then
			say(request.verb .. TOO_SOON, MODULE .. "a " .. request.verb .. " was refused: " .. TOO_SOON)
			return
		end
		local handler = verbs[request.verb]
		if handler == nil then
			say(request.verb, MODULE .. "no handler for " .. request.verb)
			return
		end
		handler(player, request)
	end))
	scope:add(Players.PlayerRemoving:Connect(function(player: Player)
		limiter.forget(player)
		queues[player] = nil
		scheduled[player] = nil
	end))
	return scope
end

return table.freeze(SkyCarPilotRemotes)
