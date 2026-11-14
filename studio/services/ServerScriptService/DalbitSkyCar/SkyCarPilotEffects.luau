--!strict
-- How the pilot glue drives SkyCarPilots (brief 69; docs/ops/rules.md "States ... are explicit"): one event fired, its
-- effects applied in the order the machine gave them, and the follow-up events an effect asks for (a SetDown with nobody
-- aboard gives SetDownDone at once) queued and fired only after the whole list, first in first out, so the order is the
-- same every time and no effect runs inside another's application. Pure Luau with no Roblox API: the glue passes the
-- application in.
--   SkyCarPilotEffects.drive(reg, first, now, apply, refused) -> string?
--       fires first ({ event, ctx }) and then each queued follow-up; apply(effect) applies one effect and returns the
--       follow-ups it asks for (nil for none); refused(fire, reason) hears a follow-up the machine turned down. Returns
--       the first event's refusal (nothing applied), else nil
--   SkyCarPilotEffects.goalStat(kind, counters) -> string?
--       the profile stat a goal effect bumps: counters[kind] for a SkyCarPilots.Goal kind (counters is
--       Kit.Profile.SkyCounters, passed in), nil for any other effect
-- Types: Fire.
-- Test: tests/skycar_pilot_glue.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotEffects. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotEffects.luau.
local SkyCarPilots = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarPilots")

type Registry = SkyCarPilots.Registry
type Effect = SkyCarPilots.Effect

export type Fire = { event: SkyCarPilots.PilotEvent, ctx: SkyCarPilots.Ctx }

local GOAL = SkyCarPilots.Goal
local GOALS: { [string]: boolean } = {}
local kinds: { string } = { GOAL.FirstFlight :: string, GOAL.RooftopLanding :: string, GOAL.CarriedFive :: string }
for _, kind in kinds do
	GOALS[kind] = true
end
table.freeze(GOALS)

local SkyCarPilotEffects = {}

function SkyCarPilotEffects.drive(
	reg: Registry,
	first: Fire,
	now: number,
	apply: (effect: Effect) -> { Fire }?,
	refused: (fire: Fire, reason: string) -> ()
): string?
	local queue: { Fire } = { first }
	local head = 1
	while head <= #queue do
		local fire = queue[head]
		head += 1
		local effects, refusal = SkyCarPilots.fire(reg, fire.event, fire.ctx, now)
		if refusal ~= nil then
			if head == 2 then
				return refusal
			end
			refused(fire, refusal)
		end
		for _, effect in effects do
			local more = apply(effect)
			if more ~= nil then
				for _, f in more do
					table.insert(queue, f)
				end
			end
		end
	end
	return nil
end

function SkyCarPilotEffects.goalStat(kind: string, counters: { [string]: string }): string?
	return if GOALS[kind] == true then counters[kind] else nil
end

return table.freeze(SkyCarPilotEffects)
