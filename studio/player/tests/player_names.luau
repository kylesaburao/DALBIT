--!strict
-- Offline tests for the player system's shared names (studio/player/client/PlayerNames.luau): the names that must be
-- unique are, its boot names match PlaceNames' (studio/build/PlaceNames.luau), and every feature names table's shared
-- keys equal PlayerNames'. Run from the repo root:
--     luau studio/player/tests/player_names.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayerNames = require("../client/PlayerNames")
local PlaceNames = require("../../build/PlaceNames")
local EmoteNames = require("../client/EmoteNames")
local MoonNames = require("../client/MoonNames")
local PhotoNames = require("../client/PhotoNames")
local SeatPoseNames = require("../client/SeatPoseNames")
local SettingsNames = require("../client/SettingsNames")
local SprintNames = require("../client/SprintNames")
local UpdraftNames = require("../client/UpdraftNames")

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- every value of `t` is a non-empty string, none twice
local function unique(t: { [string]: string }, what: string)
	local seen: { [string]: string } = {}
	for key, value in t do
		assert(type(value) == "string" and #value > 0, what .. "." .. key .. " is not a name")
		assert(seen[value] == nil, what .. "." .. key .. " repeats " .. what .. "." .. tostring(seen[value]))
		seen[value] = key
	end
end

-- every key of `sub` names the same value in `whole` under the key `keyOf(key)` (the key itself by default)
local function sameAs(
	sub: { [string]: string },
	whole: { [string]: string },
	what: string,
	keyOf: { [string]: string }?
)
	for key, value in sub do
		local wholeKey = if keyOf ~= nil and keyOf[key] ~= nil then keyOf[key] else key
		eq(value, whole[wholeKey], what .. "." .. key)
	end
end

test("the modules' names are unique", function()
	unique(PlayerNames.Module, "PlayerNames.Module")
end)

test("the Configurations' names are unique, and none in the folder is a module's name", function()
	unique(PlayerNames.Config, "PlayerNames.Config")
	local modules: { [string]: boolean } = {}
	for _, name in PlayerNames.Module do
		modules[name] = true
	end
	-- Settings and Groups sit inside Player, the rest in the folder beside the modules
	for key, name in PlayerNames.Config do
		if key ~= "Settings" and key ~= "Groups" then
			assert(modules[name] == nil, "PlayerNames.Config." .. key .. " is a module's name: " .. name)
		end
	end
end)

test("the Roblox names are unique", function()
	unique(PlayerNames.Roblox, "PlayerNames.Roblox")
end)

test("the boot names reach PlaceNames", function()
	eq(PlayerNames.Shared.Folder, PlaceNames.Shared, "PlayerNames.Shared.Folder")
	assert(#PlayerNames.Shared.PlaceNames > 0, "PlayerNames.Shared.PlaceNames is empty")
	eq(SeatPoseNames.Others.Shared, PlaceNames.Shared, "SeatPoseNames.Others.Shared")
	eq(SeatPoseNames.Others.Kit, PlaceNames.Kit, "SeatPoseNames.Others.Kit")
end)

test("EmoteNames re-exports PlayerNames' shared names", function()
	eq(EmoteNames.Config, PlayerNames.Config.Emotes, "EmoteNames.Config")
	sameAs(EmoteNames.Module, PlayerNames.Module, "EmoteNames.Module")
	sameAs(EmoteNames.Character, PlayerNames.Roblox, "EmoteNames.Character", { RootPart = "HumanoidRootPart" })
end)

test("MoonNames re-exports PlayerNames' shared names", function()
	sameAs(MoonNames.Config, PlayerNames.Config, "MoonNames.Config")
	sameAs(MoonNames.Roblox, PlayerNames.Roblox, "MoonNames.Roblox")
	sameAs(MoonNames.Module, PlayerNames.Module, "MoonNames.Module")
end)

test("PhotoNames re-exports PlayerNames' shared names", function()
	eq(PhotoNames.Config, PlayerNames.Config.PhotoMode, "PhotoNames.Config")
	sameAs(PhotoNames.Roblox, PlayerNames.Roblox, "PhotoNames.Roblox")
end)

test("SeatPoseNames re-exports PlayerNames' shared names", function()
	sameAs(SeatPoseNames.Module, PlayerNames.Module, "SeatPoseNames.Module")
end)

test("SettingsNames re-exports PlayerNames' shared names", function()
	sameAs(SettingsNames.Config, PlayerNames.Config, "SettingsNames.Config")
	eq(SettingsNames.AssetPrefix, PlayerNames.AssetPrefix, "SettingsNames.AssetPrefix")
	sameAs(SettingsNames.Roblox, PlayerNames.Roblox, "SettingsNames.Roblox")
end)

test("SprintNames re-exports PlayerNames' shared names", function()
	eq(SprintNames.Config, PlayerNames.Config.Player, "SprintNames.Config")
	eq(SprintNames.Settings, PlayerNames.Config.Settings, "SprintNames.Settings")
	eq(SprintNames.Groups, PlayerNames.Config.Groups, "SprintNames.Groups")
	eq(SprintNames.AssetPrefix, PlayerNames.AssetPrefix, "SprintNames.AssetPrefix")
	sameAs(SprintNames.Module, PlayerNames.Module, "SprintNames.Module", { Rules = "SprintRules" })
	sameAs(SprintNames.Character, PlayerNames.Roblox, "SprintNames.Character")
end)

test("UpdraftNames re-exports PlayerNames' shared names", function()
	sameAs(UpdraftNames.Class, PlayerNames.Roblox, "UpdraftNames.Class")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("player names: " .. table.concat(failed, ", "))
end
