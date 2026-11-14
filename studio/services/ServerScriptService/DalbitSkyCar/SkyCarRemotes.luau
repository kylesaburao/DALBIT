--!strict
-- The sky car's remote (brief 68; docs/detail-notes/68/runtime.md "The remote"; docs/ops/architecture.md P3): the one
-- RemoteEvent SkyCarNames.Remote in ReplicatedStorage.DalbitSkyCar, made by the server, and its handler.
--   SkyCarRemotes.make(folder) -> RemoteEvent   the remote under folder, made once (an existing one is reused)
--   SkyCarRemotes.listen(remote, fleet) -> Scope
--       the handler, held in the returned scope. The protocol:
--         client -> server   FireServer(verb, arg): verb a SkyCarNames.Verb; Pick's arg is a bay key (from the seated
--                            rider's pick view, or the landed panel's RIDE TO), Go (RIDE NOW) and Skip take none. The
--                            car is the one whose seat holds the sender, who counts as near it; a Pick from one seats
--                            nobody anew (SkyCarRiders' SeatMe leaves them in their seat)
--         server -> client   SkyCarRemotes.failed(remote, player, verb): FireClient(player, SkyCarNames.Reply.Failed,
--                            verb), that one player's verb refused or failed, verb the server's own SkyCarNames.Verb
--                            value (never the client's string); none for a verb that is no Verb
--       Each call: SkyCarRide.admit (the verb known; Go and Skip from someone seated in that car, Skip only while its
--       seats are locked; Pick from someone seated in that car, naming one of its destinations), then DalbitShared.
--       Limiter with Kit.SkyCar.Limits, then the rider's event: Picked (with the bay), Go or Skip (SkyCarRiders applies
--       SKIP: the rider streamed to, freed and stood at the destination; the car flies on). A known verb that admit
--       refused, or whose event did not do its work, is answered Failed once the limiter has let it through, so no
--       answer comes faster than the verb's gap; a verb the limiter or its unknown name stopped is not answered. A
--       refusal warns once per reason and never echoes the client's value. A leaving player's limiter record is
--       dropped.
--   SkyCarRemotes.failed(remote, player, verb)   the Failed answer above (the fleet's deps.failed too)
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarRemotes. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarRemotes.luau.
local Players = game:GetService("Players")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local Limiter = require("../../ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarPads = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPads")
local SkyCarRide = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarRide")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarCar = require("./SkyCarCar")
local SkyCarFleet = require("./SkyCarFleet")

type Car = SkyCarCar.Car
type Fleet = SkyCarFleet.Fleet

local C = Kit.SkyCar
local VERB = SkyCarNames.Verb
local RE = SkyCarRide.Event
local MODULE = "DalbitSkyCar.SkyCarRemotes: "
-- the car named in admit's who when the sender has none: no car's id, so every verb is refused
local NO_CAR = ""
-- the remote's verbs by their own name: the server's value answered back, never the client's string
local VERBS: { [string]: SkyCarTypes.Verb } = { [VERB.Pick] = VERB.Pick, [VERB.Go] = VERB.Go, [VERB.Skip] = VERB.Skip }
-- why a verb that admit passed was still refused
local Refused = table.freeze({ Rate = "too soon after the last", Undone = "the car or the seat could not do it" })

local say = SayOnce.new(warn)

local SkyCarRemotes = {}

function SkyCarRemotes.make(folder: Instance): RemoteEvent
	local found = folder:FindFirstChild(SkyCarNames.Remote)
	if found ~= nil and found:IsA("RemoteEvent") then
		return found
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = SkyCarNames.Remote
	remote.Parent = folder
	return remote
end

function SkyCarRemotes.failed(remote: RemoteEvent, player: Player, verb: SkyCarTypes.Verb)
	remote:FireClient(player, SkyCarNames.Reply.Failed, verb)
end

local function destKeys(fleet: Fleet, car: Car): { string }
	local m = car.machine
	return SkyCarPads.destinations(fleet.state.bays, m.bay, m.homeBay, SkyCarCar.atArrival(car))
end

function SkyCarRemotes.listen(remote: RemoteEvent, fleet: Fleet): Scope.Scope
	local scope = Scope.new()
	local limiter = Limiter.new(C.Limits, say)

	local function handle(player: Player, verb: unknown, arg: unknown)
		-- the car is the one whose seat holds the sender, who counts as near it
		local car = fleet.carOf(player)
		local known: SkyCarTypes.Verb? = if type(verb) == "string" then VERBS[verb] else nil
		local who: SkyCarRide.Who = {
			seatedIn = if car ~= nil then car.id else nil,
			near = if car ~= nil then car.id else nil,
			car = if car ~= nil then car.id else NO_CAR,
			state = if car ~= nil then car.machine.state else SkyCarNames.State.Docked,
		}
		local ok, reason = SkyCarRide.admit(
			if type(verb) == "string" then verb else NO_CAR,
			who,
			if car ~= nil then destKeys(fleet, car) else {},
			arg
		)
		if known == nil then
			say(tostring(reason), MODULE .. "a verb was refused: " .. tostring(reason))
			return
		end
		-- the limiter before any answer, so no verb is answered faster than its gap
		if not limiter.allow(player, known, fleet.now()) then
			say(Refused.Rate, MODULE .. "a " .. known .. " was refused: " .. Refused.Rate)
			return
		end
		if not ok or car == nil then
			say(tostring(reason), MODULE .. "a verb was refused: " .. tostring(reason))
			SkyCarRemotes.failed(remote, player, known)
			return
		end
		local done = false
		if known == VERB.Pick then
			done = fleet.event(car, player, { kind = RE.Picked, dest = arg :: string })
		elseif known == VERB.Go then
			done = fleet.event(car, player, { kind = RE.Go })
		elseif known == VERB.Skip then
			done = fleet.event(car, player, { kind = RE.Skip })
		end
		if not done then
			say(known .. Refused.Undone, MODULE .. "a " .. known .. " was refused: " .. Refused.Undone)
			SkyCarRemotes.failed(remote, player, known)
		end
	end

	scope:add(remote.OnServerEvent:Connect(handle))
	scope:add(Players.PlayerRemoving:Connect(function(player: Player)
		limiter.forget(player)
	end))
	return scope
end

return table.freeze(SkyCarRemotes)
