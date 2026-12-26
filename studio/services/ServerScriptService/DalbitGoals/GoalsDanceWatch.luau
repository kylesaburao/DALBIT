--!strict
-- GoalsDanceWatch: the runtime glue that turns a player's dancing in ECLIPSE into song events. The rule is GoalsDance; this
-- reads the signals and calls onSong. ModuleScript at ServerScriptService.DalbitGoals.GoalsDanceWatch.
--
--   GoalsDanceWatch.new(deps) -> Watch
--   watch.add(player)              starts watching: the character's dancing attribute (now and after each respawn) and the
--                                  ECLIPSE track. Idempotent
--   watch.area(player, area)       the player's current area, from an Enter or Visit grant
--   watch.remove(player)           stops watching and disconnects everything the player held
--   watch.destroy()                disconnects the track signal and every player's connections
-- Signals: the track change is the SoundSync configuration's attribute signal for deps.trackAttribute (one connection for all
-- players); the dancing flag is each character's attribute signal (deps.dancingAttribute). Every connection is held in a
-- Scope: the player's own, cleaned on remove, and the watch's, cleaned on destroy. A track attribute that never changes
-- (a zone with one track) makes no song.
-- Types: Deps, Watch.
local GoalsDance = require("./GoalsDance")

type Scope = any -- a DalbitShared Scope (add, clean); the shared module is not requirable from here

export type Deps = {
	sync: Instance,
	trackAttribute: string,
	dancingAttribute: string,
	eclipse: string,
	newScope: () -> Scope,
	now: () -> number,
	session: (player: Player) -> string?,
	onSong: (player: Player, source: { token: string, at: number }?) -> (),
}

export type Watch = {
	add: (player: Player) -> (),
	area: (player: Player, area: string?) -> (),
	remove: (player: Player) -> (),
	destroy: () -> (),
}

type Entry = { tracker: GoalsDance.Tracker, scope: Scope }

local GoalsDanceWatch = {}

function GoalsDanceWatch.new(deps: Deps): Watch
	local entries: { [Player]: Entry } = {}
	local own = deps.newScope()

	local function watchCharacter(entry: Entry, character: Model)
		entry.tracker.setDancing(character:GetAttribute(deps.dancingAttribute) == true)
		entry.scope:add(character:GetAttributeChangedSignal(deps.dancingAttribute):Connect(function()
			entry.tracker.setDancing(character:GetAttribute(deps.dancingAttribute) == true)
		end))
	end

	local boundary = 0
	local current = deps.sync:GetAttribute(deps.trackAttribute)
	own:add(deps.sync:GetAttributeChangedSignal(deps.trackAttribute):Connect(function()
		local track = deps.sync:GetAttribute(deps.trackAttribute)
		if current == track then
			return
		end
		current = track
		boundary += 1
		local at = deps.now()
		for player, entry in entries do
			if entry.tracker.trackChanged() then
				local session = deps.session(player)
				if session == nil then
					deps.onSong(player, nil)
				else
					deps.onSong(
						player,
						table.freeze({ token = string.format("%s:song:%d", session, boundary), at = at })
					)
				end
			end
		end
	end))

	local watch = {} :: Watch

	function watch.add(player: Player)
		if entries[player] ~= nil then
			return
		end
		local entry: Entry = { tracker = GoalsDance.new(deps.eclipse), scope = deps.newScope() }
		entries[player] = entry
		entry.scope:add(player.CharacterAdded:Connect(function(character: Model)
			watchCharacter(entry, character)
		end))
		if player.Character ~= nil then
			watchCharacter(entry, player.Character)
		end
	end

	function watch.area(player: Player, area: string?)
		local entry = entries[player]
		if entry ~= nil then
			entry.tracker.setArea(area)
		end
	end

	function watch.remove(player: Player)
		local entry = entries[player]
		if entry ~= nil then
			entry.scope:clean()
			entries[player] = nil
		end
	end

	function watch.destroy()
		for player in entries do
			watch.remove(player)
		end
		own:clean()
	end

	return watch
end

return table.freeze(GoalsDanceWatch)
