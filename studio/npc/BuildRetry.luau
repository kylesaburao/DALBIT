--!strict
-- How a body's build that fails is handled (LifeBodies.makeBody's): the look's build is tried again up to Tries more
-- times, Gap seconds apart (a transient asset load during the burst of builds at server start has usually passed),
-- then the plain body (NpcLooks.plain) is built in its place with one warning, and that plain build too is tried again
-- up to Tries times. Pure: the attempt, the wait and the warning are passed in, so no clock or Roblox API is read here.
--
--   BuildRetry.next(failures, onPlain, tries) -> Step -- what follows the failures-th failed build in a row of one kind
--                                          -- (the look's, or the plain body's when onPlain): Retry while failures is at
--                                          -- most tries, then Plain when the look's was the kind, else Give
--   BuildRetry.run(spec, attempt, wait, say) -> T? -- builds a body: spec is { name, look (whether the body has a look),
--                                          -- tries, gap }; attempt(plain) builds the look's body, or the plain one
--                                          -- (plain true), returning the body or nil and the error; wait(gap) pauses;
--                                          -- say(line) warns. The body, or nil once the plain build gave up
--   BuildRetry.post(tries, gap, alive, enter, wait) -- retry a failed post with exponential backoff
-- Kit values: Kit.Npc.BuildRetry (Tries, Gap), read by the caller into spec.
-- Mirror of studio/npc/BuildRetry.luau in the project folder.
local BuildRetry = {}

export type Step = "retry" | "plain" | "give"

BuildRetry.Step = table.freeze({ Retry = "retry" :: Step, Plain = "plain" :: Step, Give = "give" :: Step })

export type Spec = { name: string, look: boolean, tries: number, gap: number }

function BuildRetry.next(failures: number, onPlain: boolean, tries: number): Step
	if failures <= tries then
		return BuildRetry.Step.Retry
	end
	return if onPlain then BuildRetry.Step.Give else BuildRetry.Step.Plain
end

function BuildRetry.run<T>(
	spec: Spec,
	attempt: (plain: boolean) -> (T?, unknown),
	wait: (seconds: number) -> (),
	say: (line: string) -> ()
): T?
	local onPlain = not spec.look
	local failures = 0
	while true do
		local body, err = attempt(onPlain)
		if body ~= nil then
			return body
		end
		failures += 1
		local step = BuildRetry.next(failures, onPlain, spec.tries)
		if step == BuildRetry.Step.Retry then
			wait(spec.gap)
		elseif step == BuildRetry.Step.Plain then
			say(string.format("Life: %s's look failed %d times (%s): built plain", spec.name, failures, tostring(err)))
			onPlain, failures = true, 0
		else
			say(string.format("Life: skipping %s: %s", spec.name, tostring(err)))
			return nil
		end
	end
end

function BuildRetry.post(
	tries: number,
	gap: number,
	alive: () -> boolean,
	enter: () -> boolean,
	wait: (number) -> ()
): boolean
	for attempt = 0, tries do
		if not alive() then
			return false
		end
		if attempt > 0 then
			wait(gap * 2 ^ (attempt - 1))
			if not alive() then
				return false
			end
		end
		if enter() then
			return true
		end
	end
	return false
end

return table.freeze(BuildRetry)
