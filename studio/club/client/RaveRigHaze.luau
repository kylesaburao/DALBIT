--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the haze machines' puff on a drop (brief 18 item 50; ClubLife's RaveHaze_
-- values, Kit.ClubLife.Rave.Haze), for RaveRig on each client.
--   RaveRigHaze.new() -> Haze   -- no machines yet, no puffs made
--   RaveRigHaze.add(h, machine) -- a haze machine's nozzle emitter (Club.hazeMachine's Haze, in the club's Haze chunk,
--                               -- streamed by part, ClubFixtures.machineOf) as it streams in
--   RaveRigHaze.puff(h, ctx, peak)
--                               -- each machine streamed in blows ClubLife's RaveHaze_Burst puffs (PeakBurst times as
--                               -- many on a peak drop) from a copy of the pit's haze emitter (ctx.cache.haze) on its
--                               -- nozzle, made on its first puff, out along its aim, in the haze's colour now (the
--                               -- room's accent toned toward white, as ClubRig's hook shows it) at the haze's brightness
--                               -- and LightEmission now; a machine streamed out is dropped
-- State: the handle's machines and their puffs, written here only.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigHaze. Mirror of studio/club/client/RaveRigHaze.luau in the
-- project folder.
local N = require("./RaveRigNames")
local RaveRigState = require("./RaveRigState")

type Ctx = RaveRigState.State

export type Haze = {
	machines: { [ParticleEmitter]: true },
	puffs: { [ParticleEmitter]: ParticleEmitter },
}

local RaveRigHaze = {}

function RaveRigHaze.new(): Haze
	return { machines = {}, puffs = {} }
end

function RaveRigHaze.add(h: Haze, machine: ParticleEmitter)
	h.machines[machine] = true
end

-- the puff made for a machine, from the pit's haze emitter
local function newPuff(h: Haze, src: ParticleEmitter, haze: ParticleEmitter): ParticleEmitter
	local e = haze:Clone()
	e.Name, e.Rate = N.Made.Puff, 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.EmissionDirection = src.EmissionDirection
	e.Parent = src.Parent
	h.puffs[src] = e
	return e
end

function RaveRigHaze.puff(h: Haze, ctx: Ctx, peak: boolean)
	local c, lf = ctx.cache, ctx.life
	local haze = if c ~= nil then c.haze else nil
	if c == nil or haze == nil or lf == nil then
		return
	end
	-- a haze value: any, as attributes are dynamic (each is a number by Kit.ClubLife.Rave.Haze)
	local function value(name: string): any
		return lf:GetAttribute(N.Haze.Prefix .. name)
	end
	local H = N.Haze
	local count = value(H.Burst) * (if peak then value(H.PeakBurst) else 1)
	local state = ctx.state
	local accent = if state.accent ~= nil then ctx.accentLight[state.accent] else nil
	local color =
		ColorSequence.new(if accent ~= nil then c.white:Lerp(accent, value(H.Tone)) else haze.Color.Keypoints[1].Value)
	for src in h.machines do
		if not src:IsDescendantOf(workspace) then
			h.machines[src], h.puffs[src] = nil, nil
			continue
		end
		local made: ParticleEmitter? = h.puffs[src]
		local e = if made ~= nil then made else newPuff(h, src, haze)
		local size = haze.Size.Keypoints[1].Value
		e.Speed = NumberRange.new(value(H.PuffSpeed) / 2, value(H.PuffSpeed))
		e.Drag = value(H.PuffDrag)
		e.SpreadAngle = Vector2.new(value(H.PuffSpread), value(H.PuffSpread))
		e.Size = NumberSequence.new(size, size * value(H.PuffGrow))
		e.Color, e.Brightness, e.LightEmission = color, haze.Brightness, value(H.Emission)
		e:Emit(count)
	end
end

return table.freeze(RaveRigHaze)
