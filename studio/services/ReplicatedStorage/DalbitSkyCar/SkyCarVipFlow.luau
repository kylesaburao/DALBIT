--!strict
-- The MOON menu's VIP tab flow (brief 69 items 1, 9, 20, 25, 26, 47, 55; the boards docs/ui-spec/player-sky-car/Menu.dc.html):
-- one pure state machine from the server's Section (SkyCarPilotRemote.Section) and the player's presses to what the
-- tab's two stack slots show. Pure Luau, no Roblox API: values in, rows out; the tab's glue feeds it events and applies
-- its effects, so the offline test drives every state and event once.
-- The tab is one stack of two slots (the stack's height is fixed: slot 2 stays empty when it has nothing to show).
-- Phases (the boards' 1 to 8):
--   Rest        slot 1 SUMMON SKY CAR; slot 2 SEND AWAY while the player has a car out, GET VIP for a player who may not
--               fly (SUMMON Unavailable then); SUMMON Unavailable with the clock while the cooldown runs (SEND AWAY live)
--   Summoning   SUMMON pressed: pending, no second press, ends with an assigned car on cooldown or Summon failure (or Kit.SkyCar.Hud.PendingMax)
--   Sending     SEND AWAY pressed (instant, no confirm, item 47): pending endsAt the Section that says no car is out
--   Sent        CAR SENT AWAY in slot 2 for ResultHold seconds, then Rest
--   Refused     the refusal's words (SkyCarPilotNames.Reason, Kit.SkyCar.Screen.Failed) in slot 1 and SUMMON as the primary
--               in slot 2, for ResultHold seconds, then Rest
--   SkyCarVipFlow.new(cfg) -> Flow
--       cfg: words (Kit.SkyCar.Screen.Words), failed (Kit.SkyCar.Screen.Failed, by Reason), clock (Kit.SkyCar.Hud.Clock),
--       hold (Kit.SkyCar.Screen.ResultHold), pending (Kit.SkyCar.Hud.PendingMax), plates (Kit.SkyCar.Pilot.Plates: the
--       plate words by SkyCarPilotRules.Plate), robux (the VIP pass's price, Kit.Store.Passes.Vip.Robux)
--   SkyCarVipFlow.section(flow, section, now)   the server's Section reply (now: the server's time)
--   SkyCarVipFlow.plate(flow, plate)            the player's plate (SkyCarPilotRules.plate): Vip, Staff or nil
--   SkyCarVipFlow.failed(flow, failed, now)     the server's Failed reply for a verb of this tab
--   SkyCarVipFlow.press(flow, press, now) -> Effect?   a press; the Effect the glue carries out: Summon, SendAway (the
--       remote's verbs) or GetVip (brief 61's VIP pass purchase); nil when the press does nothing (Unavailable, pending)
--   SkyCarVipFlow.tick(flow, now)               time passes: a held notice ends, a pending press gives up, the wait counts down
--   SkyCarVipFlow.show(flow, now) -> Show       the plate word and the two slots' rows now
--   SkyCarVipFlow.waiting(flow, now) -> boolean   a clock is counting down (the glue ticks each second while it is)
-- Names: Phase, Press, Effect, Role, Look, Kind. Types: Cfg, Flow, Show, Row.
-- Test: tests/skycar_vip_flow.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarVipFlow. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVipFlow.luau.
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarPilotRemote = require("./SkyCarPilotRemote")
local SkyCarPilotRules = require("./SkyCarPilotRules")

export type Phase = "Rest" | "Summoning" | "Sending" | "Sent" | "Refused"
-- a press and its effect, one of Press's names (Summon, SendAway, GetVip): plain strings, since a literal union exported
-- beside a table of the same name widens to string across modules
export type Press = string
export type Effect = string
export type Role = "Primary" | "Secondary" | "Robux"
export type Look = "Rest" | "Unavailable" | "Pending"
export type Kind = "Button" | "Notice" | "Empty"
-- a slot's row: a Button (its words, role and look; a Robux button its price; an Unavailable one its clock) or a Notice
-- (Done or Failed, its words) or nothing
export type Row = {
	kind: Kind,
	text: string,
	role: Role,
	look: Look,
	clock: string?,
	price: number?,
	failed: boolean,
	press: Press?,
}
export type Show = { plate: string, held: boolean, first: Row, second: Row }
export type Cfg = {
	words: { Summon: string, SendAway: string, GetVip: string, VipOnly: string, CarSentAway: string },
	failed: { [string]: string },
	clock: string,
	hold: number,
	pending: number,
	plates: { Vip: string, Staff: string },
	robux: number,
}
export type Flow = {
	cfg: Cfg,
	phase: Phase,
	section: SkyCarPilotRemote.Section?,
	plate: SkyCarPilotRules.Plate?,
	endsAt: number, -- when the phase ends by itself (a held notice, a pending press), 0 for none
	refusal: string, -- the Refused phase's words
}

local Phase = table.freeze({
	Rest = "Rest" :: Phase,
	Summoning = "Summoning" :: Phase,
	Sending = "Sending" :: Phase,
	Sent = "Sent" :: Phase,
	Refused = "Refused" :: Phase,
})
local Press: { Summon: Press, SendAway: Press, GetVip: Press } =
	table.freeze({ Summon = "Summon", SendAway = "SendAway", GetVip = "GetVip" })
local Role = table.freeze({ Primary = "Primary" :: Role, Secondary = "Secondary" :: Role, Robux = "Robux" :: Role })
local Look = table.freeze({ Rest = "Rest" :: Look, Unavailable = "Unavailable" :: Look, Pending = "Pending" :: Look })
local Kind = table.freeze({ Button = "Button" :: Kind, Notice = "Notice" :: Kind, Empty = "Empty" :: Kind })
local VERB = SkyCarPilotNames.Verb
local SECTION = SkyCarPilotRules.Summon
local SECONDS_PER_MINUTE = 60

local SkyCarVipFlow = {}

SkyCarVipFlow.Phase = Phase
SkyCarVipFlow.Press = Press
SkyCarVipFlow.Effect = Press
SkyCarVipFlow.Role = Role
SkyCarVipFlow.Look = Look
SkyCarVipFlow.Kind = Kind

function SkyCarVipFlow.new(cfg: Cfg): Flow
	return { cfg = cfg, phase = Phase.Rest, section = nil, plate = nil, endsAt = 0, refusal = "" }
end

local function to(flow: Flow, phase: Phase, endsAt: number)
	flow.phase, flow.endsAt = phase, endsAt
end

function SkyCarVipFlow.plate(flow: Flow, plate: SkyCarPilotRules.Plate?)
	flow.plate = plate
end

function SkyCarVipFlow.section(flow: Flow, section: SkyCarPilotRemote.Section, now: number)
	local was = flow.section
	flow.section = section
	local carGone = not section.sendAway
		and (flow.phase == Phase.Sending or (flow.phase == Phase.Rest and was ~= nil and was.sendAway))
	-- Section also refreshes independently. Only a running cooldown with a car acknowledges the press.
	if
		flow.phase == Phase.Summoning
		and section.summon == SECTION.Wait
		and section.readyAt > now
		and section.car ~= nil
	then
		to(flow, Phase.Rest, 0)
	elseif carGone then
		-- the car went, by the press or on its own (sent from the staff panel, flown off after its reserve): CAR SENT AWAY
		to(flow, Phase.Sent, now + flow.cfg.hold)
	end
end

function SkyCarVipFlow.failed(flow: Flow, failed: SkyCarPilotRemote.Failed, now: number)
	local words = flow.cfg.failed[failed.reason]
	if words == nil then
		return
	end
	if flow.phase == Phase.Summoning and failed.what == VERB.Summon then
		flow.refusal = words
		to(flow, Phase.Refused, now + flow.cfg.hold)
	elseif flow.phase == Phase.Sending and failed.what == VERB.SendAway then
		to(flow, Phase.Rest, 0)
	end
end

-- seconds of cooldown left at `now`: the server's ready time less now, whole seconds up
local function waitLeft(section: SkyCarPilotRemote.Section, now: number): number
	if section.summon ~= SECTION.Wait then
		return 0
	end
	return math.max(0, math.ceil(section.readyAt - now))
end

function SkyCarVipFlow.waiting(flow: Flow, now: number): boolean
	local s = flow.section
	return s ~= nil and waitLeft(s, now) > 0
end

local function summonLook(flow: Flow, now: number): Look
	local s = flow.section
	if flow.phase == Phase.Summoning then
		return Look.Pending
	elseif s == nil or s.summon == SECTION.Locked or waitLeft(s, now) > 0 then
		return Look.Unavailable
	end
	return Look.Rest
end

function SkyCarVipFlow.press(flow: Flow, press: Press, now: number): Effect?
	local s = flow.section
	if s == nil then
		return nil
	end
	local busy = flow.phase == Phase.Summoning or flow.phase == Phase.Sending
	if press == Press.Summon then
		if busy or summonLook(flow, now) ~= Look.Rest then
			return nil
		end
		to(flow, Phase.Summoning, now + flow.cfg.pending)
		return Press.Summon
	elseif press == Press.SendAway then
		if busy or not s.sendAway then
			return nil
		end
		to(flow, Phase.Sending, now + flow.cfg.pending)
		return Press.SendAway
	end
	return if s.getVip then Press.GetVip else nil
end

function SkyCarVipFlow.tick(flow: Flow, now: number)
	if flow.endsAt > 0 and now >= flow.endsAt then
		to(flow, Phase.Rest, 0)
	end
end

local function clockText(seconds: number, format: string): string
	return string.format(format, seconds // SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE)
end

local EMPTY: Row = table.freeze({
	kind = Kind.Empty,
	text = "",
	role = Role.Secondary,
	look = Look.Rest,
	clock = nil,
	price = nil,
	failed = false,
	press = nil,
}) :: Row

local function button(text: string, role: Role, look: Look, press: Press): Row
	return {
		kind = Kind.Button,
		text = text,
		role = role,
		look = look,
		clock = nil,
		price = nil,
		failed = false,
		press = press,
	}
end

local function notice(text: string, failed: boolean): Row
	return {
		kind = Kind.Notice,
		text = text,
		role = Role.Secondary,
		look = Look.Rest,
		clock = nil,
		price = nil,
		failed = failed,
		press = nil,
	}
end

function SkyCarVipFlow.show(flow: Flow, now: number): Show
	local cfg, s = flow.cfg, flow.section
	local words = cfg.words
	local plate = if flow.plate ~= nil then cfg.plates[flow.plate] else words.VipOnly
	local summon = button(words.Summon, Role.Primary, summonLook(flow, now), Press.Summon)
	local left = if s ~= nil then waitLeft(s, now) else 0
	if left > 0 and flow.phase ~= Phase.Summoning then
		summon.clock = clockText(left, cfg.clock)
	end
	local second: Row = EMPTY
	if flow.phase == Phase.Refused then
		return {
			plate = plate,
			held = flow.plate ~= nil,
			first = notice(flow.refusal, true),
			second = button(words.Summon, Role.Primary, Look.Rest, Press.Summon),
		}
	elseif flow.phase == Phase.Sent then
		second = notice(words.CarSentAway, false)
	elseif s ~= nil and s.getVip then
		local get = button(words.GetVip, Role.Robux, Look.Rest, Press.GetVip)
		get.price = cfg.robux
		second = get
	elseif s ~= nil and s.sendAway then
		local look: Look = if flow.phase == Phase.Sending then Look.Pending else Look.Rest
		second = button(words.SendAway, Role.Secondary, look, Press.SendAway)
	end
	return { plate = plate, held = flow.plate ~= nil, first = summon, second = second }
end

return table.freeze(SkyCarVipFlow)
