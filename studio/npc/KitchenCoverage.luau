--!strict
-- The workers able to take each ticket stage, including a clocked-in replacement.
-- refresh rebuilds the same zone sets on staff changes. accepts checks every class before admission.
-- cancelLost removes only tickets still needing an exhausted post, preserving other lanes of the batch.
-- luau studio/npc/tests/kitchen_coverage.luau
local Service = require("./Service")
local Kitchen = require("./Kitchen")
local Machine = require("./Machine")

local Coverage = {}
local K, State = Service.KIND, Kitchen.STATE
type Zones = { [string]: boolean }
export type Map = { [string]: Zones }

function Coverage.new(): Map
	return { [K.Cook] = {}, [K.Plate] = {}, [K.Lift] = {}, [K.Carry] = {} }
end

function Coverage.refresh(map: Map, servers: { any }, cfg: any, active: (any) -> boolean)
	for _, zones in map do
		table.clear(zones)
	end
	for _, r in servers do
		if active(r) then
			for kind, zones in map do
				if Service.mayTake(r.m.role, kind, cfg) then
					for zone, enabled in r.m.zones do
						if enabled then
							zones[zone] = true
						end
					end
				end
			end
		end
	end
end

function Coverage.accepts(
	map: Map,
	cfg: any,
	items: { [string]: number },
	place: string?,
	area: string?,
	floor: string?
): boolean
	for class in items do
		if Kitchen.barMakes(cfg, place, class) then
			local lane = Kitchen.lane(cfg, place)
			if not lane or not map[K.Plate][lane] or not map[K.Carry][lane] then
				return false
			end
		else
			local ride, along = Kitchen.ride(cfg, floor)
			local zone = if along then cfg.RideZone else area
			if not map[K.Plate][cfg.Zone] or (cfg.Classes[class].cook and not map[K.Cook][cfg.Zone]) then
				return false
			end
			if ride and not map[K.Lift][if along then cfg.RideZone else cfg.Zone] then
				return false
			end
			if not zone or not map[K.Carry][zone] then
				return false
			end
		end
	end
	return true
end

-- An NPC already waiting at startup retains its chosen order until the lane opens or it stops waiting.
function Coverage.resume(map: Map, kitchen: Kitchen.Kitchen, party: any, now: number)
	local spec = party.pendingFood
	if not spec then
		return
	end
	if party.state ~= Machine.STATE.Wait or (party.deadline and now >= party.deadline) then
		party.pendingFood = nil
	elseif Coverage.accepts(map, kitchen.cfg, spec.items, spec.place, spec.zone, spec.floor) then
		party.pendingFood = nil
		Kitchen.order(kitchen, spec, now)
	end
end

function Coverage.cancelLost(map: Map, kitchen: Kitchen.Kitchen, machine: any, cfg: any, notify: (any) -> ())
	local function lost(kind: string, zone: string): boolean
		return machine.zones[zone] == true and Service.mayTake(machine.role, kind, cfg) and not map[kind][zone]
	end
	local notified = {}
	for _, t in table.clone(kitchen.tickets) do
		local cooking = t.state == State.Held or t.state == State.Rail or t.state == State.Cooking
		local plating = cooking or t.state == State.Ready or t.state == State.Plating
		local liftZone = if t.rideAlong then kitchen.cfg.RideZone else kitchen.cfg.Zone
		if
			(cooking and t.cooks and lost(K.Cook, t.lane))
			or (plating and lost(K.Plate, t.lane))
			or (t.lift and (plating or t.state == State.Plated or t.state == State.Loading) and lost(K.Lift, liftZone))
			or lost(K.Carry, if t.rideAlong then liftZone else t.zone)
		then
			Kitchen.drop(kitchen, t.owner, t.key, t.id)
			if t.isPlayer and not notified[t.owner] then
				notified[t.owner] = true
				notify(t)
			end
		end
	end
end

return table.freeze(Coverage)
