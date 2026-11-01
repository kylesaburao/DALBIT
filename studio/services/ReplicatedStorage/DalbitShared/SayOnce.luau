--!strict
-- SayOnce: the warning for a failure that can repeat (docs/ops/rules.md "No silent failures": a skip or fallback warns,
-- rate-limited where it can repeat). The rule is once per reason: the first time a reason comes its message is warned,
-- then that reason stays quiet for the say's lifetime (make a new say to hear it again). Pure Luau with no Roblox API:
-- the warn function is passed in, so the offline tests record what it says.
--
--   SayOnce.new(warn) -> Say          warn(message) is called for a reason's first message only
--   say(reason, message)              warns `message` the first time `reason` comes; quiet after
-- Types: Warn, Say.
-- Shared: any system's repeated warnings (the food loop's hooks, the table jobs, the limiters). Owner: b6. Offline test:
-- tests/sayonce.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.SayOnce. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/SayOnce.luau.
local SayOnce = {}

export type Warn = (message: string) -> ()
export type Say = (reason: string, message: string) -> ()

function SayOnce.new(warn: Warn): Say
	local said: { [string]: boolean } = {}
	return function(reason: string, message: string)
		if said[reason] == nil then
			said[reason] = true
			warn(message)
		end
	end
end

return table.freeze(SayOnce)
