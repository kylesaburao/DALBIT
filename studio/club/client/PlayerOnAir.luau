--!strict
-- PlayerOnAir: a venue light reader's link to the player DJ's on-air music (brief 61 item 146), DalbitPlayer's MixOnAir,
-- found by name with no yield so a place without it still runs its lights on the house music.
--   PlayerOnAir.new(zone, scope) -> (ClubMusic.OnAir?, string?)
--       the composer MixOnAir.new(zone, scope) gives (nil for a zone no player DJ venue plays), its watches in scope, which
--       the caller cleans as its reader stops; with no ReplicatedStorage.DalbitPlayer.MixOnAir module, nil and the warning
--       to give (the caller warns it once, under its own name)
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
})
local NAMES = PlayerOnAir.Names

function PlayerOnAir.new(zone: string, scope: Scope.Scope): (ClubMusic.OnAir?, string?)
	local folder = ReplicatedStorage:FindFirstChild(NAMES.Folder)
	local module = if folder ~= nil then folder:FindFirstChild(NAMES.OnAir) else nil
	if module == nil or not module:IsA(NAMES.Class) then
		return nil,
			"no "
				.. NAMES.Folder
				.. "."
				.. NAMES.OnAir
				.. ": the lights of zone "
				.. zone
				.. " follow the house music alone"
	end
	local MixOnAir = require(module :: ModuleScript) :: MixOnAirModule
	return MixOnAir.new(zone, scope), nil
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
