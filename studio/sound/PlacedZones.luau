--!strict
-- The placed zones' start (brief 42 answers 25, 30, 35, 40; README section 14): which zones the playlists start from
-- the Building and which they find by tag, and the finding. Pure Luau: the instances, their tag's signal, the delay and
-- the warning come in through a Source, so the server's Playlists and the offline tests
-- (studio/sound/tests/placedzones.luau) run one rule.
--   PlacedZones.house(playlists, placed)  -- the house zones: the keys of `playlists` (Kit.Sound.Playlists) that aren't
--                                         -- keys of `placed` (Kit.Sound.Placed), in the order `playlists` iterates
--   PlacedZones.watch(zone, source, found) -- finds zone `zone`'s player: the first of the source's tagged instances
--                                         -- that is a player of that zone, now or as one is tagged later; calls
--                                         -- found(player) once, then stops listening. Never yields. When none has
--                                         -- appeared source.wait seconds on, warns once and keeps listening. Returns
--                                         -- a Watch: stop() (disconnects; found is never called after it) and found()
--   PlacedZones.start(playlists, placed, hooks) -- every zone's start: first a watch per placed zone (hooks.source
--                                         -- gives its Source, hooks.placed(zone, player) starts it once found), then
--                                         -- hooks.house(zone) for each house zone in turn (which may yield: the
--                                         -- Building's players); hooks.warn(message) for a placed zone with no
--                                         -- playlist, which isn't started. A placed zone's player that never appears
--                                         -- holds up no house zone, and a house zone's wait holds up no placed zone.
--                                         -- Returns the watches by zone, for the caller to keep for the zones' lifetime
-- A Source: tagged() the instances carrying the placed tag now; added(callback) connects callback to each instance
-- tagged later and returns its disconnect; zoneOf(instance) its zone attribute (nil unless a string); isPlayer(instance)
-- whether it is an AudioPlayer; delay(seconds, callback) and warn(message); wait, the seconds before the warning.
-- ModuleScript at ServerScriptService.DalbitSound.PlacedZones. Mirror of studio/sound/PlacedZones.luau in the project
-- folder.
local MODULE = "DalbitSound.PlacedZones"

local PlacedZones = {}

export type Source<T> = {
	tagged: () -> { T },
	added: (callback: (T) -> ()) -> () -> (),
	zoneOf: (instance: T) -> string?,
	isPlayer: (instance: T) -> boolean,
	delay: (seconds: number, callback: () -> ()) -> (),
	warn: (message: string) -> (),
	wait: number,
}

export type Watch = {
	stop: () -> (),
	found: () -> boolean,
}

export type Hooks<T> = {
	source: (zone: string) -> Source<T>,
	placed: (zone: string, player: T) -> (),
	house: (zone: string) -> (),
	warn: (message: string) -> (),
}

function PlacedZones.house(playlists: { [string]: { string } }, placed: { [string]: unknown }): { string }
	local out = {}
	for zone in playlists do
		if placed[zone] == nil then
			table.insert(out, zone)
		end
	end
	return out
end

function PlacedZones.watch<T>(zone: string, source: Source<T>, found: (player: T) -> ()): Watch
	local live, done = true, false
	local disconnect: (() -> ())? = nil
	local function stop()
		live = false
		if disconnect ~= nil then
			disconnect()
			disconnect = nil
		end
	end
	local function consider(instance: T)
		if not live or done or not source.isPlayer(instance) or source.zoneOf(instance) ~= zone then
			return
		end
		done = true
		stop()
		found(instance)
	end
	-- listening first, so a player tagged between the scan and the connection isn't missed
	disconnect = source.added(consider)
	for _, instance in source.tagged() do
		consider(instance)
	end
	if not done then
		source.delay(source.wait, function()
			if live and not done then
				source.warn(MODULE .. ": " .. zone .. ": no placed music player has appeared yet; still looking")
			end
		end)
	end
	return table.freeze({
		stop = stop,
		found = function(): boolean
			return done
		end,
	})
end

function PlacedZones.start<T>(
	playlists: { [string]: { string } },
	placed: { [string]: unknown },
	hooks: Hooks<T>
): { [string]: Watch }
	local watches: { [string]: Watch } = {}
	for zone in placed do
		if playlists[zone] == nil then
			hooks.warn(MODULE .. ": " .. zone .. ": a placed zone with no playlist; not started")
			continue
		end
		watches[zone] = PlacedZones.watch(zone, hooks.source(zone), function(player: T)
			hooks.placed(zone, player)
		end)
	end
	for _, zone in PlacedZones.house(playlists, placed) do
		hooks.house(zone)
	end
	return watches
end

return table.freeze(PlacedZones)
