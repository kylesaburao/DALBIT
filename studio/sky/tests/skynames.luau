-- Offline tests for the sky system's names (the pure module studio/sky/client/SkyNames.luau): every table is frozen
-- and holds strings, the names are keyed by themselves, and each chat command makes one of the requests. Kit's side
-- (SkySync's attributes, the commands, the locks) is studio/sky/tests/staff.luau's. Run from the repo root:
--     luau studio/sky/tests/skynames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyNames = require("../client/SkyNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local GROUPS = {
	"Module",
	"Inst",
	"Attr",
	"PanelAttr",
	"Request",
	"Fade",
	"BannerAnswer",
	"Kind",
	"Command",
	"DaySound",
	"Class",
	"Role",
	"Size",
	"Other",
	"Shape",
	"Slot",
}
-- the groups whose names are keyed by themselves (Command maps a command to its request)
local SELF_KEYED = {
	"Module",
	"Inst",
	"Attr",
	"PanelAttr",
	"Request",
	"Fade",
	"BannerAnswer",
	"Kind",
	"DaySound",
	"Class",
	"Role",
	"Size",
	"Other",
	"Shape",
	"Slot",
}

test("the module and each group are frozen tables of strings", function()
	eq(table.isfrozen(SkyNames), true, "SkyNames frozen")
	for _, group in GROUPS do
		local t = (SkyNames :: any)[group]
		eq(type(t), "table", group)
		eq(table.isfrozen(t), true, group .. " frozen")
		for key, name in t do
			eq(type(name), "string", group .. "." .. key)
			eq(#name > 0, true, group .. "." .. key .. " not empty")
		end
	end
	eq(type(SkyNames.Folder), "string", "Folder")
	eq(type(SkyNames.CommandPrefix), "string", "CommandPrefix")
end)

test("the names keyed by themselves", function()
	for _, group in SELF_KEYED do
		for key, name in (SkyNames :: any)[group] do
			eq(name, key, group .. "." .. key)
		end
	end
end)

test("the folder, SkySync and the module's own name, as the other systems find them", function()
	eq(SkyNames.Folder, "DalbitSky", "Folder")
	eq(SkyNames.Inst.SkySync, "SkySync", "Inst.SkySync")
	eq(SkyNames.Module.SkyNames, "SkyNames", "Module.SkyNames")
	eq(SkyNames.Module.RainLevel, "RainLevel", "Module.RainLevel")
end)

test("each chat command makes one of the requests, and no two the same", function()
	local seen = {}
	for key, request in SkyNames.Command do
		eq((SkyNames.Request :: any)[request], request, "Command." .. key)
		eq(seen[request], nil, "Command." .. key .. " unique")
		seen[request] = true
	end
end)

test("the banner's answers and the published lists' separator", function()
	eq(SkyNames.BannerAnswer.Taken ~= SkyNames.BannerAnswer.Refused, true, "Taken and Refused differ")
	eq(SkyNames.Request.BannerAnswer, "BannerAnswer", "Request.BannerAnswer")
	eq(type(SkyNames.ListSeparator) == "string" and #SkyNames.ListSeparator == 1, true, "ListSeparator one character")
end)

test("the fade's ways are the teleport fade's two", function()
	eq(SkyNames.Fade.Out ~= SkyNames.Fade.In, true, "Out and In differ")
	eq(SkyNames.Request.Fade, "Fade", "Request.Fade")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
