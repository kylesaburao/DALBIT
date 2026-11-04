--!strict
-- A show venue's looks on the server (brief 42 answer 39 item 8): the look list a venue's entry names, found by name.
-- A venue's Crowd.Looks names a look data module (one of ClubLifeNames.Looks, a sibling in
-- ServerScriptService.DalbitClub); its dancers wear the module's crowd list and its DJs are named in its DJ list
-- (ClubLifeNames.LookList). Thin glue; no module state.
--
--   VenueLooks.list(folder, name, list, warn) -> { Look }?
--       -- the module name's list (a { Look } in ClubLooks' Look shape): nil, said once through warn, when the name is
--       -- not a known look module, the module is absent (not on this branch or place yet) or fails to load, or the
--       -- list is missing or empty. folder: the modules' folder (the ClubLife Script's parent)
--   VenueLooks.nameOf(look) -> string     -- a look's name (its `name`), for VenueRun.cast
-- Mirror of studio/club/VenueLooks.luau in the project folder.
local N = require("./ClubLifeNames")
local ClubLooks = require("./ClubLooks")

export type Look = ClubLooks.Look
export type Warner = (reason: string, detail: string?) -> ()

local VenueLooks = {}

local REASON = table.freeze({
	Unknown = "the venue's Looks names no look data module ClubLifeNames.Looks knows",
	Absent = "the venue's look data module is not here yet: no crowd or DJs run there",
	Failed = "the venue's look data module failed to load",
	NoList = "the venue's look data module has no such look list, or it is empty",
})

function VenueLooks.list(folder: Instance, name: string, list: string, warn: Warner): { Look }?
	if N.Looks[name] == nil then
		warn(REASON.Unknown, name)
		return nil
	end
	local child = folder:FindFirstChild(name)
	if child == nil or not child:IsA(N.Class.ModuleScript) then
		warn(REASON.Absent, name)
		return nil
	end
	local ok, result = pcall(require, child :: ModuleScript)
	if not ok then
		warn(REASON.Failed, name .. ": " .. tostring(result))
		return nil
	end
	local found = if type(result) == "table" then (result :: { [string]: unknown })[list] else nil
	if type(found) ~= "table" or #(found :: { unknown }) == 0 then
		warn(REASON.NoList, name .. "." .. list)
		return nil
	end
	return found :: { Look }
end

function VenueLooks.nameOf(look: Look): string
	return look.name
end

return table.freeze(VenueLooks)
