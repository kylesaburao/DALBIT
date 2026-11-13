--!strict
-- Sky mask freshness gate (run with execute_luau, datamodel "Edit"; read-only but for its result attribute; brief 66
-- answers 21.5 and 21.24, docs/detail-notes/66/skymask-algorithm.md section 5). The mask
-- (ReplicatedStorage.DalbitSkyMask, Build5o's skymask kind) is built from the live Workspace. Two checks, in order:
--   1. the instant one, in this call: SkyMask.stale, the roots' swap stamps (SwapStamp) against the live Header's
--      Fingerprint. Stale (a swap since the mask was built, a root with no stamp, or no live mask) is a FAIL at once:
--      rebuild and swap the skymask kind (docs/ops/build.md "Rebuild the sky mask last");
--   2. the deep one, when the stamps agree: SkyMask.check, the walk's tile sums against the live mask's stored sums,
--      which finds what no stamp covers (an edit through no swap, a swap that forgot its stamp, a section stamped below
--      its root) and names the stale tiles. It walks the Workspace with yields, so it runs in two calls:
--        a. this script starts it in its own thread (task.spawn), sets ServerStorage's RESULT attribute to RUNNING and
--           returns at once;
--        b. the short call this one returns, repeated until it reads something other than RUNNING: the result lines
--           (the stamps' line, the deep check's line, then PASS or FAIL). The call that reads them clears the
--           attribute, so a later save doesn't keep it in the place.
-- SkyMask is required from fresh clones of DalbitBuild and DalbitContext in one Folder, so the gate reads the modules
-- Rojo last synced. The Folder is destroyed on every exit: after the instant check fails, when the deep check ends
-- (passed, failed or errored), and when loading or the instant check errors (an error is reported as its message, then
-- FAIL).
local ServerStorage = game:GetService("ServerStorage")

type SkyMaskApi = typeof(require(ServerStorage.DalbitContext.SkyMask))

local RESULT = "SkyMaskGate" -- ServerStorage's attribute carrying the deep check's result
local RUNNING = "running"
local PASS, FAIL = "PASS", "FAIL"

local tree = Instance.new("Folder")

-- SkyMask from the fresh clones, and the instant check's verdict and line
local function instant(): (SkyMaskApi, boolean, string)
	local build = ServerStorage.DalbitBuild:Clone()
	local context = ServerStorage.DalbitContext:Clone()
	build.Parent = tree
	context.Parent = tree
	local SkyMask = require(context.SkyMask) :: SkyMaskApi
	local stale, line = SkyMask.stale()
	return SkyMask, stale, `stamps: {line}`
end

local loaded, SkyMask, stale, line = pcall(instant)
if not loaded then
	tree:Destroy()
	return `error {SkyMask}\n{FAIL}`
elseif stale then
	tree:Destroy()
	return `{line}\n{FAIL}`
end

ServerStorage:SetAttribute(RESULT, RUNNING)
task.spawn(function()
	local ok, pass, text = pcall(SkyMask.check)
	tree:Destroy()
	local result = if ok then `{line}\n{text}\n{if pass then PASS else FAIL}` else `{line}\nerror {pass}\n{FAIL}`
	ServerStorage:SetAttribute(RESULT, result)
end)
-- the read-back call: the attribute's value, cleared once it holds the result
local READ = `local s = game:GetService("ServerStorage") local v = s:GetAttribute("{RESULT}") `
	.. `if v ~= "{RUNNING}" then s:SetAttribute("{RESULT}", nil) end return v`
return `{line}; the deep check started; until it isn't {RUNNING}, run: {READ}`
