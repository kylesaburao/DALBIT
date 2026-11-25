--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): RaveRig's overhead loop, the halo's two glow lines and the corona, on each
-- client. HaloShow gives each segment's glow and its accent share; this module writes them.
--   RaveRigLoop.write(ctx, c, params, halo, accent, haloAccent, room?, tints?)
--                               -- the loop this frame (ctx.state): each Glow part's transparency and each corona
--                               -- light's brightness, and each one's colour, its built Color lerped toward the accent's
--                               -- lens colour (ctx.accentLens) by HaloShow's share in params.ColorSteps steps (StepTint's
--                               -- rule: each colour made once, written only on a step change; no accent where the halo
--                               -- takes none).
--                               -- With room (RaveRigRoom's loop, brief 41 item 20) each segment's glow and share are
--                               -- its ring frame's sample (its place i in its ring) and each corona light's its
--                               -- sample in the corona's frame, in place of HaloShow's.
--                               -- With tints (the pattern slot's, brief 85: the lasers' colours by room accent, while a
--                               -- pattern drives the loop) accent names a key of tints and the tint goes toward its
--                               -- colour, in place of ctx.accentLens'
--   RaveRigLoop.handBack(c)     -- the loop's and the corona lights' built colours, on the frame RaveRig stops writing
--   RaveRigLoop.dark(c)         -- the loop dark in its built colours, as ClubRig's Off cue leaves it: each Glow part at
--                               -- the rig's Dim, each corona light at 0 (the Off lease, RaveLevel)
-- No state of its own: the colours made are kept on each cache entry (its ramp, step and accent).
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigLoop. Mirror of studio/club/client/RaveRigLoop.luau in the
-- project folder.
local ClubRave = require("./ClubRave")
local HaloShow = require("./HaloShow")
local RigCache = require("./RigCache")
local RaveRigState = require("./RaveRigState")
local RaveRigRoom = require("./RaveRigRoom")
local StepTint = require("./StepTint")

type Cache = RigCache.Cache
type Ctx = RaveRigState.State

-- the corona's ring name in HaloShow.RINGS (its last)
local CORONA = HaloShow.RINGS[#HaloShow.RINGS]

local RaveRigLoop = {}

-- one segment's glow and accent share: its sample k of the room's ring frame, or HaloShow's at (u, i)
local function glowOf(
	state: ClubRave.State,
	halo: HaloShow.Params,
	room: RaveRigRoom.Loop?,
	ring: string,
	u: number,
	i: number,
	k: number
): (number, number)
	local f = if room ~= nil then room.byRing[ring] else nil
	if f ~= nil and f.levels[k] ~= nil then
		return f.levels[k], f.accentShares[k]
	end
	return HaloShow.glow(state, halo, u, i, ring)
end

-- the loop: HaloShow's glow (or the room's frames), its accent share toward the room's accent (none where the halo
-- takes no accent)
function RaveRigLoop.write(
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	halo: HaloShow.Params,
	accent: string?,
	haloAccent: boolean,
	room: RaveRigRoom.Loop?,
	tints: { [string]: Color3 }?
)
	local state = ctx.state
	local steps = params.ColorSteps
	local lens = if tints ~= nil then tints else ctx.accentLens
	local tintAccent = if haloAccent then accent else nil
	for _, e in c.loop do
		local g, share = glowOf(state, halo, room, e.ring, e.u, e.i, e.i)
		e.part.Transparency = c.dim * (1 - g * e.scale)
		local col = StepTint.next(e, tintAccent, share, steps, lens)
		if col ~= nil then
			e.part.Color = col
		end
	end
	for _, e in c.lights do
		local sample = if room ~= nil then room.lightSample[e.i] else nil
		local g, share = glowOf(state, halo, room, CORONA, e.u, e.i, if sample ~= nil then sample else 0)
		e.light.Brightness = c.coronaBright * c.coronaGlow * g
		local col = StepTint.next(e, tintAccent, share, steps, lens)
		if col ~= nil then
			e.light.Color = col
		end
	end
end

-- the loop's built colours
function RaveRigLoop.handBack(c: Cache)
	for _, e in c.loop do
		local col = StepTint.handBack(e)
		if col ~= nil then
			e.part.Color = col
		end
	end
	for _, e in c.lights do
		local col = StepTint.handBack(e)
		if col ~= nil then
			e.light.Color = col
		end
	end
end

-- the loop dark, in its built colours
function RaveRigLoop.dark(c: Cache)
	RaveRigLoop.handBack(c)
	for _, e in c.loop do
		e.part.Transparency = c.dim
	end
	for _, e in c.lights do
		e.light.Brightness = 0
	end
end

return table.freeze(RaveRigLoop)
