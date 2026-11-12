--!strict
-- ClubAir: the deck on air for ClubRig's own readers on this client (brief 61 item 146). While a player DJ's deck carries
-- ECLIPSE's music, RigClub (its one writer) publishes that deck's AudioPlayer and track key under ClubRig's script, and
-- ClubRig's parts read the music there in place of the set's player: its analyzer (ClubRigLevels.feed) and its mapped
-- drops (ClubRigDrops). Nothing is made until a deck first goes on air, so with none ClubRig runs exactly as built.
--   ClubAir.publish(cs, player, key, house)  -- this frame's music under ClubRig's script cs: on air while player is set
--       and isn't the set's player house; the ObjectValue Names.Value (made at the first deck, its Parent last) names the
--       deck and carries its key on Names.Track, the analyzer fed from it; off air the value and key are cleared and the
--       analyzer fed from house again (a rig with no set player keeps the last deck's). Writes only what changes
--   ClubAir.clear(cs, house)                 -- the session's end: the analyzer back on house, the value destroyed
--   ClubAir.deck(cs) -> (AudioPlayer?, string?)   -- the deck on air under cs and its key (nil, nil off air): ClubRig's
--       parts read it in place of the set's player while it is set
-- The ObjectValue is client-side, so nothing replicates. Names: Names (below), the classes ClubClientNames'.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubAir. Mirror of studio/club/client/ClubAir.luau. Tested through the rave
-- mock (tests/rave_runner.luau's on-air cases).
local ClubClientNames = require("./ClubClientNames")
local ClubRigLevels = require("./ClubRigLevels")

local CLASS = ClubClientNames.Class

local ClubAir = {}

ClubAir.Names = table.freeze({
	Value = "OnAirMusic",
	Track = "OnAirTrack",
})
local NAMES = ClubAir.Names

-- the published value under cs, or nil
local function valueOf(cs: Instance): ObjectValue?
	local found = cs:FindFirstChild(NAMES.Value)
	return if found ~= nil and found:IsA(CLASS.ObjectValue) then found :: ObjectValue else nil
end

-- a string attribute's value, else nil
local function keyOf(x: Instance, name: string): string?
	local value = x:GetAttribute(name)
	return if type(value) == "string" then value else nil
end

-- the analyzer fed from the set's player again; a rig with none (ClubRig warned it at its start) keeps the last deck
local function back(cs: Instance, house: AudioPlayer?)
	if house ~= nil then
		ClubRigLevels.feed(cs, house)
	end
end

function ClubAir.publish(cs: Instance, player: AudioPlayer?, key: string?, house: AudioPlayer?)
	local value = valueOf(cs)
	local air = if player ~= nil and player ~= house then player else nil
	if air == nil then
		if value ~= nil and value.Value ~= nil then
			value.Value = nil
			value:SetAttribute(NAMES.Track, nil)
			back(cs, house)
		end
		return
	end
	if value == nil then
		local made = Instance.new(CLASS.ObjectValue) :: ObjectValue
		made.Name = NAMES.Value
		made.Parent = cs
		value = made
	end
	local v = value :: ObjectValue
	if v.Value ~= air then
		v.Value = air
		ClubRigLevels.feed(cs, air)
	end
	if keyOf(v, NAMES.Track) ~= key then
		v:SetAttribute(NAMES.Track, key)
	end
end

function ClubAir.clear(cs: Instance, house: AudioPlayer?)
	local value = valueOf(cs)
	if value == nil then
		return
	end
	if value.Value ~= nil then
		back(cs, house)
	end
	value:Destroy()
end

function ClubAir.deck(cs: Instance): (AudioPlayer?, string?)
	local value = valueOf(cs)
	local air = if value ~= nil then value.Value else nil
	if value == nil or air == nil or not air:IsA(CLASS.AudioPlayer) then
		return nil, nil
	end
	return air :: AudioPlayer, keyOf(value, NAMES.Track)
end

return table.freeze(ClubAir)
