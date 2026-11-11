--!strict
-- TablesideRules: the pure decisions of a staff player's GRILL FOR GUESTS visit (TablesidePress, TablesideHooks), on plain
-- values with no Roblox API, so the offline test drives them (tests/tableside.luau). A table is named by its grill key; a job
-- belongs to a table by its own key when it has one, else by its party (TableJobs.party's string, which partyOf gives).
-- ModuleScript at ServerScriptService.DalbitWork.TablesideRules.
--
--   TablesideRules.Outcome                 what a finished? answer does to the held visit: Keep, Paid, Unpaid
--   TablesideRules.settle(done, paid) -> string   Keep while not done; Paid when done and counted as a job (the
--                                          finish pays JOB 5); Unpaid when done and not (the queue's job finishes, nothing is paid)
--   TablesideRules.isAt(job, key, party) -> boolean   the job is that table's
--   TablesideRules.keyOf(job, keys, partyOf) -> string?   the table a job belongs to among keys
--   TablesideRules.openKeys(jobs, keys, kind, partyOf) -> { [string]: boolean }   the tables with an open job of kind
--                                          (no taker, not waiting)
-- Types: Job.
export type Job = { kind: string, key: string?, party: any?, staff: any?, waiting: boolean? }

local TablesideRules = {}

TablesideRules.Outcome = table.freeze({ Keep = "Keep", Paid = "Paid", Unpaid = "Unpaid" })

function TablesideRules.settle(done: boolean, paid: boolean): string
	if not done then
		return TablesideRules.Outcome.Keep
	end
	return if paid then TablesideRules.Outcome.Paid else TablesideRules.Outcome.Unpaid
end

function TablesideRules.isAt(job: Job, key: string, party: any): boolean
	return job.key == key or (job.party ~= nil and job.party == party)
end

function TablesideRules.keyOf(job: Job, keys: { string }, partyOf: (key: string) -> any): string?
	if type(job.key) == "string" then
		return job.key
	end
	for _, key in keys do
		if TablesideRules.isAt(job, key, partyOf(key)) then
			return key
		end
	end
	return nil
end

function TablesideRules.openKeys(
	jobs: { Job },
	keys: { string },
	kind: string,
	partyOf: (key: string) -> any
): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, job in jobs do
		if job.kind == kind and job.staff == nil and job.waiting ~= true then
			local key = TablesideRules.keyOf(job, keys, partyOf)
			if key ~= nil then
				out[key] = true
			end
		end
	end
	return out
end

return TablesideRules
