--!strict
-- GoalsStore: the player's latest goals payload on this client (the DalbitGoals View remote's argument, decoded
-- nowhere: it arrives as a table), with a signal fired after each one. One store is made by GoalsHud and handed to the
-- GOALS tab and the FIRST NIGHT pill, so neither keeps its own copy. Pure of the remote itself: the listener calls set.
--   GoalsStore.new() -> Store
--   store.set(payload) -> boolean   keeps the payload and fires changed; false (nothing kept) for one that is not a payload:
--                                   a table with a view table holding the draw day and sections, and a pill that is text
--   store.get() -> Payload?          the latest payload; nil until one arrives
--   store.changed                    a signal fired after each kept payload
-- ModuleScript at ReplicatedStorage.DalbitPlayer.GoalsStore. Mirror of studio/player/client/GoalsStore.luau in the
-- project folder.
export type Row = {
	words: string,
	have: number,
	need: number,
	points: number,
	done: boolean,
	slot: string?,
	swap: boolean?,
}
export type Section = { id: string, words: string, rows: { Row }, bonus: number? }
export type Payload = { view: { day: number, sections: { Section } }, pill: string }
export type Store = {
	set: (payload: unknown) -> boolean,
	get: () -> Payload?,
	changed: RBXScriptSignal,
}

local GoalsStore = {}

local function isPayload(payload: unknown): boolean
	if type(payload) ~= "table" then
		return false
	end
	local t = payload :: { [string]: unknown }
	local view = t.view
	return type(t.pill) == "string"
		and type(view) == "table"
		and type((view :: { [string]: unknown }).day) == "number"
		and type((view :: { [string]: unknown }).sections) == "table"
end

function GoalsStore.new(): Store
	local latest: Payload? = nil
	local event = Instance.new("BindableEvent")
	local store = { changed = event.Event } :: Store
	function store.set(payload: unknown): boolean
		if not isPayload(payload) then
			return false
		end
		latest = payload :: Payload
		event:Fire()
		return true
	end
	function store.get(): Payload?
		return latest
	end
	return store
end

return table.freeze(GoalsStore)
