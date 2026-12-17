--!strict
-- Build5o owns one job per kind. Status is a non-yielding read of its last reported progress.
-- Run from the repo root: luau studio/context/tests/build_progress.luau
local BuildProgress = {}
local JOB = table.freeze({
	running = "running",
	done = "done",
	failed = "failed",
	cancelled = "cancelled",
})

-- a job in _G.Build5oJobs
export type Job = {
	state: string,
	t0: number,
	generation: number,
	cancel: boolean,
	progress: string?, -- the progress line its build last set (Context.progress)
	result: string?,
	seconds: number?,
}

function BuildProgress.status(kind: string, job: Job?, now: number): string
	if job == nil then
		return kind .. ": no job"
	end
	local generation = job.generation or 0
	if job.state == JOB.running then
		local text = job.progress or "starting"
		return string.format(
			"%s: running %.0f s, generation %d%s: %s",
			kind,
			now - job.t0,
			generation,
			if job.cancel then ", cancelling" else "",
			text
		)
	end
	return string.format(
		"%s: %s in %.0f s, generation %d: %s",
		kind,
		job.state,
		job.seconds or 0,
		generation,
		tostring(job.result)
	)
end

BuildProgress.State = JOB
return table.freeze(BuildProgress)
