--!strict
-- A placed zone's level chain on the server (brief 61 item 182): PlacedLevel's rule on the zone's instances. Playlists
-- calls apply once, when PlacedZones finds the zone's player and before the zone starts, so every client receives
-- the chain with the player (the instances are the server's and replicate in the player's Model).
--   PlacedChain.apply(zone, player, sound) -> boolean  sound: Kit.Sound. Reads the zone's Kit.Sound.PlacedLevel row,
--     its tracks' volume (its Placed sounds[1]'s Assets entry) and the hall zone's (its Zones row's sounds[1] at its
--     built fader), then puts PlacedLevel's chain between the player and the wires leaving it, in the player's parent.
--     Returns whether it did; a zone with no row, an unknown hall zone or a player with no parent or no wires leaving
--     it warns, naming the reason, and plays unchanged.
-- ModuleScript at ServerScriptService.DalbitSound.PlacedChain. Mirror of studio/sound/PlacedChain.luau in the project
-- folder.
local PlacedLevel = require("./PlacedLevel")

local MODULE = "DalbitSound.PlacedChain"
local Names = PlacedLevel.Names

local PlacedChain = {}

type Asset = { volume: number }
type Zone = { sounds: { string }, faded: { [string]: number }?, near: number, far: number }
type Placed = { sounds: { string } }
export type SoundView = {
	PlacedLevel: { [string]: PlacedLevel.Row },
	Placed: { [string]: Placed },
	Zones: { [string]: Zone },
	Assets: { [string]: Asset },
}

local function warnOf(zone: string, reason: string)
	warn(`{MODULE}: {zone}: {reason}; it plays at its built level, unlimited`)
end

-- the hall zone's tracks' volume at its built fader, or nil
local function overVolume(sound: SoundView, over: Zone): number?
	local key = over.sounds[1]
	local asset = if key ~= nil then sound.Assets[key] else nil
	if asset == nil then
		return nil
	end
	local faded = if over.faded ~= nil then over.faded[key] else nil
	return asset.volume * (if faded ~= nil then faded else 1)
end

-- the instance calls, in `home` (the player's parent)
local function api(home: Instance): PlacedLevel.Api<Instance, Wire>
	return {
		wiresFrom = function(source: Instance): { Wire }
			local out = {}
			for _, child in home:GetChildren() do
				if child:IsA(Names.Class.Wire) and (child :: Wire).SourceInstance == source then
					table.insert(out, child :: Wire)
				end
			end
			return out
		end,
		target = function(w: Wire): Instance
			return w.TargetInstance :: Instance
		end,
		fader = function(name: string, volume: number): Instance
			local f = Instance.new("AudioFader")
			f.Name = name
			f.Volume = volume
			f.Parent = home
			return f
		end,
		limiter = function(name: string, maxLevel: number): Instance
			local l = Instance.new("AudioLimiter")
			l.Name = name
			l.MaxLevel = maxLevel
			l.Parent = home
			return l
		end,
		wire = function(from: Instance, to: Instance): Wire
			local w = Instance.new("Wire")
			w.SourceInstance = from
			w.TargetInstance = to
			w.Parent = home
			return w
		end,
		unwire = function(w: Wire)
			w:Destroy()
		end,
	}
end

function PlacedChain.apply(zone: string, player: AudioPlayer, sound: SoundView): boolean
	local row = sound.PlacedLevel[zone]
	if row == nil then
		warnOf(zone, "no Kit.Sound.PlacedLevel row")
		return false
	end
	local over = sound.Zones[row.over]
	local overLevel = if over ~= nil then overVolume(sound, over) else nil
	local placed = sound.Placed[zone]
	local asset = if placed ~= nil then sound.Assets[placed.sounds[1]] else nil
	if over == nil or overLevel == nil or asset == nil then
		warnOf(zone, `no hall zone {row.over} with a track, or no track of its own`)
		return false
	end
	local home = player.Parent
	if home == nil then
		warnOf(zone, "its player has no parent")
		return false
	end
	local levels = PlacedLevel.levels(row, asset.volume, overLevel, over)
	if PlacedLevel.insert(api(home), player :: Instance, levels) == nil then
		warnOf(zone, "no wire leaves its player")
		return false
	end
	return true
end

return table.freeze(PlacedChain)
