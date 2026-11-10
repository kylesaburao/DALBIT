--!strict
-- A show venue's crowd bodies built off its clock (brief 59 item 1): wraps a VenueCrowd adapter whose spawn builds a
-- body on the calling thread (the stadium's floor, VenueFloor: a HumanoidDescription build that yields on its asset
-- loads) into one whose spawn returns a handle at once and builds on a thread of its own, so the venue's shared tick
-- (VenueSignals.clock: the runner, the dance step, the music tick) never waits on a build. Pure Luau: the thread
-- starter, the runner's lost and the warner are passed in, so the offline test (studio/club/tests/venuebuilds.luau)
-- drives it. Owns no module state: each wrap holds its own failure count.
--
--   VenueBuilds.wrap(inner, o) -> VenueCrowd.Adapter
--       -- the runner's adapter over inner (o: Opts below). Its bodies are handles:
--       --   spawn: a handle at once, counted by the runner as staying while its build runs (so it admits no more than
--       --   its flow gives); inner.spawn runs on o.spawn's thread, in a pcall;
--       --   walkTo, the first (the arrival): held for the build and handed to inner once the body is in; once built,
--       --   every walk goes straight to inner;
--       --   walkTo, the next while building (sent out before it stood): its done at once, so the runner retires it,
--       --   never seen;
--       --   retire: inner's retire, at once when built, else as the build lands, so no model outlives its handle;
--       --   look: inner's; at: inner's once built (nil before: the runner takes the arrival's spot);
--       --   a failed build (nil or an error): o.lost(handle) (at its arrival walk when it fails before the runner
--       --   holds it), so the runner drops it and frees its spot, and its next tick admits another; warned with the
--       --   count of failed builds so far on the 1st, 2nd, 4th, 8th and so on
--
-- Opts:
--   spawn  -- (fn) -> (): task.spawn
--   lost   -- (handle) -> (): the runner's lost (VenueCrowd runner:lost), bound once the runner is made
--   warn   -- (reason, detail?) -> (): the venue's warner (ClubWarn, each reason and detail once: the detail carries
--          -- the count, so each warned failure says its own line)
-- Mirror of studio/club/VenueBuilds.luau in the project folder.
local VenueCrowd = require("./VenueCrowd")

local VenueBuilds = {}

export type Body = VenueCrowd.Body
export type Point = VenueCrowd.Point
export type Opts = {
	spawn: (fn: () -> ()) -> (),
	lost: (handle: Body) -> (),
	warn: (reason: string, detail: string?) -> (),
}

VenueBuilds.Reason = table.freeze({
	BuildFailed = "a crowd body's build failed: the runner admits another",
})
local REASON = VenueBuilds.Reason

-- the warning's detail: the failed builds so far, then the build's error
local DETAIL_FORMAT = "%d failed: %s"
local NO_ERROR = "no body"

type Walk = { point: Point, done: () -> () }
type Handle = {
	body: Body?, -- inner's body once built
	failed: boolean, -- its build failed
	retired: boolean,
	walks: number,
	held: Walk?, -- the arrival walk, held while it builds
}

-- whether n is a power of two: the failure counts that are warned
local function isPowerOfTwo(n: number): boolean
	return n > 0 and bit32.band(n, n - 1) == 0
end

function VenueBuilds.wrap(inner: VenueCrowd.Adapter, o: Opts): VenueCrowd.Adapter
	local failures = 0

	local function failed(h: Handle, err: unknown)
		failures += 1
		if isPowerOfTwo(failures) then
			o.warn(REASON.BuildFailed, string.format(DETAIL_FORMAT, failures, tostring(err)))
		end
		h.failed = true
		h.held = nil
		-- a build that fails before its arrival walk (one that never yields) is lost at that walk, once the runner holds it
		if h.walks > 0 and not h.retired then
			o.lost(h)
		end
	end

	-- the build landed: a retired handle's body goes at once, a held arrival walks on
	local function landed(h: Handle, body: Body)
		h.body = body
		if h.retired then
			inner.retire(body)
			return
		end
		local held = h.held
		if held ~= nil then
			h.held = nil
			inner.walkTo(body, held.point, held.done)
		end
	end

	local function build(h: Handle, lookIndex: number, at: Point)
		local ok, body = pcall(inner.spawn, lookIndex, at)
		if not ok then
			failed(h, body)
		elseif body == nil then
			failed(h, NO_ERROR)
		else
			landed(h, body)
		end
	end

	return table.freeze({
		spawn = function(lookIndex: number, at: Point): Body?
			local h: Handle = { body = nil, failed = false, retired = false, walks = 0, held = nil }
			o.spawn(function()
				build(h, lookIndex, at)
			end)
			return h
		end,
		walkTo = function(handle: Body, point: Point, done: () -> ())
			local h = handle :: Handle
			h.walks += 1
			local body = h.body
			if body ~= nil then
				inner.walkTo(body, point, done)
			elseif h.failed then
				if not h.retired then
					o.lost(h)
				end
			elseif h.walks == 1 then
				h.held = { point = point, done = done }
			else
				h.held = nil
				done()
			end
		end,
		retire = function(handle: Body)
			local h = handle :: Handle
			h.retired = true
			h.held = nil
			local body = h.body
			if body ~= nil then
				inner.retire(body)
			end
		end,
		look = inner.look,
		at = function(handle: Body): Point?
			local body = (handle :: Handle).body
			local at = inner.at
			if body == nil or at == nil then
				return nil
			end
			return at(body)
		end,
	})
end

return table.freeze(VenueBuilds)
