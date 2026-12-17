--!strict
-- The sky's bought moments (brief 61 item 31) for other server systems: start a drone show and put up a banner for
-- everyone, through the sky's own handles (P4: the sky alone writes SkySync). Pure Luau with no Roblox API: the sky's
-- script registers what it owns, so the offline test (tests/moments.luau) drives it with plain functions.
--   SkyMoments.register(handle)      Sky.server, once at start: the Handle below; replaces any earlier one
--   SkyMoments.noteEnd()             Sky.server, whenever SkySync's DronesEnd moves: arms the end signal for the show
--                                    now in the sky (a stop or a new show re-arms it; a stale one never fires)
--   SkyMoments.startDrones() -> (boolean, string?)
--       true after starting a show from now; false with a reason (SkyMoments.Refusal) while a show is live (the only
--       refusal Sky's own begin has: time of day and weather don't block it) or before the sky has registered. The caller warns
--   SkyMoments.onDronesEnded(fn) -> () -> ()   fn() runs when a show ends (its time passes, or the staff stop it);
--                                    returns the function that removes it
--   SkyMoments.length() -> number?   the show's seconds, nil before the sky registered
--   SkyMoments.banner(text) -> (boolean, string?)   text (already fit to show, filtered by the caller) on every
--                                    client's Banner; false with a reason before the sky registered. The caller warns
-- Types: Handle, Refusal. Owner: mb1. ModuleScript at ServerScriptService.DalbitSky.SkyMoments. Mirror of
-- studio/sky/SkyMoments.luau in the project folder.

export type Handle = {
	now: () -> number, -- the server's clock (workspace:GetServerTimeNow)
	isLive: (number) -> boolean, -- a show is in the sky at this time
	begin: (number) -> (), -- SkyDrones' begin
	length: number, -- SkyDrones' length
	dronesEnd: () -> number?, -- SkySync's DronesEnd
	publishBanner: (string) -> (),
	delay: (number, () -> ()) -> (), -- task.delay
}

local SkyMoments = {}

SkyMoments.Refusal = table.freeze({
	Live = "a drone show is already live",
	NotReady = "the sky has not started",
})

-- the one registered handle and the end listeners (this module's own state, P6)
local state: { handle: Handle?, listeners: { [number]: () -> () }, nextId: number } = {
	handle = nil,
	listeners = {},
	nextId = 0,
}

function SkyMoments.register(handle: Handle)
	state.handle = handle
end

local function fire(handle: Handle, armedFor: number)
	local current = handle.dronesEnd()
	if state.handle ~= handle or current ~= armedFor then
		return -- the show was stopped or replaced since: its own arming speaks for it
	end
	for _, listener in state.listeners do
		listener()
	end
end

function SkyMoments.noteEnd()
	local handle = state.handle
	if handle == nil then
		return
	end
	local endAt = handle.dronesEnd()
	if endAt == nil then
		return
	end
	local armedFor = endAt
	handle.delay(math.max(0, armedFor - handle.now()), function()
		fire(handle, armedFor)
	end)
end

function SkyMoments.startDrones(): (boolean, string?)
	local handle = state.handle
	if handle == nil then
		return false, SkyMoments.Refusal.NotReady
	end
	local now = handle.now()
	if handle.isLive(now) then
		return false, SkyMoments.Refusal.Live
	end
	handle.begin(now)
	return true, nil
end

function SkyMoments.onDronesEnded(fn: () -> ()): () -> ()
	state.nextId += 1
	local id = state.nextId
	state.listeners[id] = fn
	return function()
		state.listeners[id] = nil
	end
end

function SkyMoments.length(): number?
	local handle = state.handle
	return if handle ~= nil then handle.length else nil
end

function SkyMoments.banner(text: string): (boolean, string?)
	local handle = state.handle
	if handle == nil then
		return false, SkyMoments.Refusal.NotReady
	end
	handle.publishBanner(text)
	return true, nil
end

return table.freeze(SkyMoments)
