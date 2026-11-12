--!strict
-- PlayerOnAir: a venue light reader's link to the player DJ's on-air music (brief 61 item 146), DalbitPlayer's MixOnAir,
-- found by name with no yield so a place without it still runs its lights on the house music.
--   PlayerOnAir.new(zone, scope) -> (ClubMusic.OnAir?, string?)
--       the composer MixOnAir.new(zone, scope) gives (nil for a zone no player DJ venue plays), its watches in scope, which
--       the caller cleans as its reader stops; with no ReplicatedStorage.DalbitPlayer.MixOnAir module, nil and the warning
--       to give (the caller warns it once, under its own name)
--   PlayerOnAir.await(zone, scope) -> (ClubMusic.OnAir?, string?)
--       new's, after waiting for ReplicatedStorage.DalbitMix (Names.Mix), which MixOnAir's requires read, while the module
--       is there (a place without it waits for nothing). It may yield, so a caller runs it in its own thread (the setups
--       of VenueMusic.song's readers); RaveRig asks new, which never yields
--   PlayerOnAir.follow(zone, scope, house, prepare, warn) -> ClubMusic.Source
--       the source a reader reads: house through new's composer (ClubMusic.compose), house alone when there is none; a
--       missing module warned through warn
-- Names: Names (below). ModuleScript at ReplicatedStorage.DalbitClub.PlayerOnAir. Mirror of
-- studio/club/client/PlayerOnAir.luau. Tested through the rave mock (tests/rave_runner.luau's on-air cases).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubMusic = require("./ClubMusic")
local Scope = require("../DalbitShared/Scope")

type MixOnAirModule = typeof(require("../DalbitPlayer/MixOnAir"))

local MODULE = "PlayerOnAir"

local PlayerOnAir = {}

PlayerOnAir.Names = table.freeze({
	Folder = "DalbitPlayer",
	OnAir = "MixOnAir",
	Class = "ModuleScript",
	Mix = "DalbitMix",
})
local NAMES = PlayerOnAir.Names

-- DalbitPlayer's MixOnAir module, found with no yield, or nil
local function moduleOf(): ModuleScript?
	local folder = ReplicatedStorage:FindFirstChild(NAMES.Folder)
	local module = if folder ~= nil then folder:FindFirstChild(NAMES.OnAir) else nil
	return if module ~= nil and module:IsA(NAMES.Class) then module :: ModuleScript else nil
end

function PlayerOnAir.new(zone: string, scope: Scope.Scope): (ClubMusic.OnAir?, string?)
	local module = moduleOf()
	if module == nil then
		return nil,
			"no "
				.. NAMES.Folder
				.. "."
				.. NAMES.OnAir
				.. ": the lights of zone "
				.. zone
				.. " follow the house music alone"
	end
	local MixOnAir = require(module) :: MixOnAirModule
	return MixOnAir.new(zone, scope), nil
end

function PlayerOnAir.await(zone: string, scope: Scope.Scope): (ClubMusic.OnAir?, string?)
	if moduleOf() ~= nil then
		ReplicatedStorage:WaitForChild(NAMES.Mix)
	end
	return PlayerOnAir.new(zone, scope)
end

function PlayerOnAir.follow(
	zone: string,
	scope: Scope.Scope,
	house: ClubMusic.Source,
	prepare: ClubMusic.Prepare,
	warn: (string) -> ()
): ClubMusic.Source
	local onAir, missing = PlayerOnAir.new(zone, scope)
	if missing ~= nil then
		warn(MODULE .. ": " .. missing)
	end
	return ClubMusic.compose(house, onAir, prepare)
end

return table.freeze(PlayerOnAir)
