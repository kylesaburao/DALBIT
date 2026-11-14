--!strict
-- The staff panel's SKY CARS section flow (brief 69 items 27, 47, 48; the boards docs/ui-spec/player-sky-car/Staff.dc.html):
-- one pure state machine from the server's Rows (SkyCarPilotRemote.Row) and the staff member's presses to what the section
-- shows. Pure Luau, no Roblox API: values in, rows out; the section's glue feeds it events and applies its effects.
-- Staff send another player's car away, so it is asked first (item 47). Each row has a phase:
--   Rest      SEND AWAY
--   Confirm   NO and YES (focus on NO); the section's count reads SEND AWAY? while any row asks. One row asks at a time:
--             SEND AWAY on another row moves the question. YES takes no press for `guard` seconds after the pair
--             appears, so a double press on SEND AWAY never lands on YES (Parts section 6)
--   Sending   YES pressed: the row's button pending until the car is gone from the server's Rows (or Kit.SkyCar.Hud.PendingMax)
--   Sent      SENT for ResultHold seconds, then the row leaves the list
-- Each row keeps the car's plate, the pilot's name and the riders aboard of the car's seats, so it says whose car.
--   SkyCarStaffFlow.new(cfg) -> Flow
--       cfg: words (Kit.SkyCar.Screen.Words), seats (Kit.SkyCar.Seats), hold (Kit.SkyCar.Screen.ResultHold), pending
--       (Kit.SkyCar.Hud.PendingMax), guard (Kit.Display.ConfirmGuard)
--   SkyCarStaffFlow.rows(flow, rows, now)   the server's Rows reply: new cars join, a car that is gone ends its Sending in
--                                           Sent and leaves otherwise, a car's riders and name update in place
--   SkyCarStaffFlow.press(flow, press, car, now) -> Effect?   Send (SEND AWAY), No, Yes on `car`'s row; the Effect is the
--                                           car to send away (Yes), else nil
--   SkyCarStaffFlow.failed(flow, now)       the server refused a SendAway: every Sending row returns to Rest
--   SkyCarStaffFlow.tick(flow, now)         time passes: a Sent row leaves, a Sending row gives up
--   SkyCarStaffFlow.show(flow) -> Show      the section's count words, its rows and whether it has none
-- Names: Phase, Press. Types: Cfg, Flow, Entry, Show, ShowRow.
-- Test: tests/skycar_staff_flow.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarStaffFlow. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarStaffFlow.luau.
local SkyCarPilotRemote = require("./SkyCarPilotRemote")

export type Phase = "Rest" | "Confirm" | "Sending" | "Sent"
export type Press = "Send" | "No" | "Yes"
export type Cfg = {
	words: {
		OutFormat: string,
		SendAwayAsk: string,
		SendAway: string,
		No: string,
		Yes: string,
		Sent: string,
		RidersFormat: string,
	},
	seats: number,
	hold: number,
	pending: number,
	guard: number,
}
-- endsAt: when a Sending or Sent phase ends; guardUntil: until when a Confirm pair takes no YES
export type Entry = { row: SkyCarPilotRemote.Row, phase: Phase, endsAt: number, guardUntil: number }
export type Flow = { cfg: Cfg, entries: { Entry } }
-- a row as shown: the pilot's name, the plate, the riders text and its action(s): one SEND AWAY, a NO | YES pair, or the
-- result word (SENT)
export type ShowRow = {
	car: number,
	pilot: string,
	plate: string,
	riders: string,
	phase: Phase,
	action: string, -- the single action's words (Rest, Sending, Sent), "" for a pair
	no: string,
	yes: string,
}
export type Show = { count: string, rows: { ShowRow }, empty: boolean }

local Phase = table.freeze({
	Rest = "Rest" :: Phase,
	Confirm = "Confirm" :: Phase,
	Sending = "Sending" :: Phase,
	Sent = "Sent" :: Phase,
})
local Press = table.freeze({ Send = "Send" :: Press, No = "No" :: Press, Yes = "Yes" :: Press })

local SkyCarStaffFlow = {}

SkyCarStaffFlow.Phase = Phase
SkyCarStaffFlow.Press = Press

function SkyCarStaffFlow.new(cfg: Cfg): Flow
	return { cfg = cfg, entries = {} }
end

local function find(flow: Flow, car: number): Entry?
	for _, e in flow.entries do
		if e.row.car == car then
			return e
		end
	end
	return nil
end

function SkyCarStaffFlow.rows(flow: Flow, rows: { SkyCarPilotRemote.Row }, now: number)
	local present: { [number]: boolean } = {}
	for _, row in rows do
		present[row.car] = true
		local entry = find(flow, row.car)
		if entry ~= nil then
			entry.row = row
		else
			table.insert(flow.entries, { row = row, phase = Phase.Rest, endsAt = 0, guardUntil = 0 })
		end
	end
	local kept: { Entry } = {}
	for _, e in flow.entries do
		if present[e.row.car] == true or e.phase == Phase.Sent then
			table.insert(kept, e)
		elseif e.phase == Phase.Sending then
			e.phase, e.endsAt = Phase.Sent, now + flow.cfg.hold
			table.insert(kept, e)
		end
	end
	table.sort(kept, function(a: Entry, b: Entry): boolean
		return a.row.car < b.row.car
	end)
	flow.entries = kept
end

function SkyCarStaffFlow.press(flow: Flow, press: Press, car: number, now: number): number?
	local entry = find(flow, car)
	if entry == nil then
		return nil
	end
	if press == Press.Send and entry.phase == Phase.Rest then
		for _, e in flow.entries do
			if e.phase == Phase.Confirm then
				e.phase = Phase.Rest
			end
		end
		entry.phase, entry.guardUntil = Phase.Confirm, now + flow.cfg.guard
	elseif press == Press.No and entry.phase == Phase.Confirm then
		entry.phase = Phase.Rest
	elseif press == Press.Yes and entry.phase == Phase.Confirm and now >= entry.guardUntil then
		entry.phase, entry.endsAt = Phase.Sending, now + flow.cfg.pending
		return car
	end
	return nil
end

function SkyCarStaffFlow.failed(flow: Flow, _now: number)
	for _, e in flow.entries do
		if e.phase == Phase.Sending then
			e.phase, e.endsAt = Phase.Rest, 0
		end
	end
end

function SkyCarStaffFlow.tick(flow: Flow, now: number)
	local kept: { Entry } = {}
	for _, e in flow.entries do
		local over = e.endsAt > 0 and now >= e.endsAt
		if over and e.phase == Phase.Sent then
			continue
		elseif over and e.phase == Phase.Sending then
			e.phase, e.endsAt = Phase.Rest, 0
		end
		table.insert(kept, e)
	end
	flow.entries = kept
end

function SkyCarStaffFlow.show(flow: Flow): Show
	local w = flow.cfg.words
	local rows: { ShowRow } = {}
	local asking = false
	for _, e in flow.entries do
		asking = asking or e.phase == Phase.Confirm
		table.insert(rows, {
			car = e.row.car,
			pilot = e.row.pilot,
			plate = e.row.plate,
			riders = string.format(w.RidersFormat, e.row.riders, flow.cfg.seats),
			phase = e.phase,
			action = if e.phase == Phase.Sent then w.Sent elseif e.phase == Phase.Confirm then "" else w.SendAway,
			no = w.No,
			yes = w.Yes,
		})
	end
	return {
		count = if asking then w.SendAwayAsk else string.format(w.OutFormat, #rows),
		rows = rows,
		empty = #rows == 0,
	}
end

return table.freeze(SkyCarStaffFlow)
