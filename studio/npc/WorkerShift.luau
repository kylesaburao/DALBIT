--!strict
-- A player's stand-in ends before its worker can run again. LifeClock owns the transition on
-- the staff record. The walker consumes want, so a pending return lives separately in restoring.
-- ready gates dispatch, coverage and further takeovers. arrived waits only for the walk it owns.
-- restore keeps the worker retired across entry and publishes the prepared post without yielding.
-- LifeStaff's existing walker thread owns queue recovery after a failed body is destroyed.
local WorkerShift = {}

-- LifeState's loose staff records include the body, machine and walk supplied by the runtime.
type Worker = { [string]: any }
export type House = { alive: boolean, house: any, parked: any }
export type Ops = {
	enter: (Worker) -> (),
	prepare: (Worker) -> (),
	failed: (Worker, string) -> (),
	refresh: () -> (),
	repost: (Worker, any) -> (),
}

local function live(s: House, r: Worker): boolean
	return s.alive and s.house.Parent ~= nil and r.dead ~= true and r.npc ~= nil
end

function WorkerShift.ready(s: House, r: Worker): boolean
	return r.retired ~= true and live(s, r) and r.npc.model.Parent == s.house
end

function WorkerShift.arrived(s: House, r: Worker, want: any, pause: () -> ()): boolean
	local npc, house, retired = r.npc, s.house, r.retired
	while
		live(s, r)
		and s.house == house
		and r.npc == npc
		and npc.model.Parent == house
		and r.want == want
		and r.retired == retired
	do
		if want.done == true then
			return true
		end
		pause()
	end
	return false
end

function WorkerShift.restore(s: House, r: Worker, want: any, ops: Ops)
	if not live(s, r) or r.retired ~= true then
		return
	end
	local npc, house = r.npc, s.house
	r.want, r.restoring = nil, want
	local ok, err = pcall(function()
		if npc.model.Parent == s.parked then
			ops.enter(r)
		end
	end)
	if not live(s, r) or s.house ~= house or r.npc ~= npc or r.restoring ~= want or r.retired ~= true then
		return
	end
	r.restoring = nil
	if not ok or npc.model.Parent ~= house then
		ops.failed(r, if ok then "body missing from house" else tostring(err))
		-- Only queue workers have a recovery thread waiting for retirement to end.
		if r.m ~= nil then
			r.retired = false
			ops.refresh()
		end
		return
	end
	ops.prepare(r)
	r.want, r.retired = want, false
	if r.m ~= nil then
		ops.refresh()
	else
		ops.repost(r, want)
	end
end

return table.freeze(WorkerShift)
