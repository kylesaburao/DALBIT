--!strict
-- The weather's particle carriers (phase 5d; brief 34), shared by the cloud deck (Weather) and the rain (StreetRain):
-- client-made parts that nothing replicates, and the rain's three looks on their emitters.
--   RainParts.carrier(folder, c, name)  -- an invisible, anchored, non-colliding part at c.CFrame of c.Size under
--                                       -- `folder`, with a Box ParticleEmitter filling it that flies its particles
--                                       -- along the part's look vector (EmissionDirection Front) and emits nothing yet
--   RainParts.streaks(e, streak)        -- a rain streak's look on emitter e (Kit.Atmosphere.Rain.Streak's texture,
--                                       -- size, squash, transparency, light and colour), stretched along its fall
--   RainParts.splashes(e, splash, streak)
--                                       -- a splash's look: small drops (splash.Texture, Rain.Drop's) rising
--                                       -- splash.speed and growing from splash.size.min to .max as they fade out from
--                                       -- the streak's transparency, in the streak's light and colour
--   RainParts.drops(e, drop)            -- a drop on glass (Kit.Atmosphere.Rain.Drop): it lands and sits (Speed 0),
--                                       -- then slides down the glass under drop.fall (world up is +Y, Kit.world),
--                                       -- slowed by drop.Drag, stretched by drop.squash over its life of drop.life
--   RainParts.range(r)                  -- a { min, max } as a NumberRange
--   RainParts.spread(r)                 -- a { min, max } as a size that varies between them per particle
-- ModuleScript at ReplicatedStorage.DalbitSky.RainParts. Mirror of studio/sky/client/RainParts.luau in the project
-- folder.
local RainParts = {}

export type Range = { min: number, max: number }
export type Frame = { CFrame: CFrame, Size: Vector3 }
export type Streak = {
	Texture: string,
	size: Range,
	squash: number,
	Transparency: number,
	LightInfluence: number,
	Color: Color3,
}
export type Splash = { Texture: string, speed: number, size: Range }
export type Drop = {
	Texture: string,
	size: Range,
	life: Range,
	fall: number,
	Drag: number,
	squash: number,
	Transparency: number,
	LightInfluence: number,
	Color: Color3,
}

function RainParts.range(r: Range): NumberRange
	return NumberRange.new(r.min, r.max)
end

function RainParts.spread(r: Range): NumberSequence
	local mid, half = (r.min + r.max) / 2, (r.max - r.min) / 2
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, mid, half), NumberSequenceKeypoint.new(1, mid, half) })
end

function RainParts.carrier(folder: Instance, c: Frame, name: string): (Part, ParticleEmitter)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1 -- invisible: only its particles show
	p.Size = c.Size
	p.CFrame = c.CFrame
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	e.Parent = p
	p.Parent = folder
	return p, e
end

function RainParts.streaks(e: ParticleEmitter, streak: Streak)
	e.Texture = streak.Texture
	e.Size = RainParts.spread(streak.size)
	e.Squash = NumberSequence.new(streak.squash)
	e.Transparency = NumberSequence.new(streak.Transparency)
	e.LightInfluence = streak.LightInfluence
	e.Color = ColorSequence.new(streak.Color)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
end

function RainParts.splashes(e: ParticleEmitter, splash: Splash, streak: Streak)
	e.Texture = splash.Texture
	e.Speed = NumberRange.new(splash.speed)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, splash.size.min),
		NumberSequenceKeypoint.new(1, splash.size.max),
	})
	e.Transparency = NumberSequence.new(streak.Transparency, 1)
	e.LightInfluence = streak.LightInfluence
	e.Color = ColorSequence.new(streak.Color)
end

function RainParts.drops(e: ParticleEmitter, drop: Drop)
	e.Texture = drop.Texture
	e.Size = RainParts.spread(drop.size)
	e.Lifetime = RainParts.range(drop.life)
	e.Speed = NumberRange.new(0) -- a drop lands and sits; only the fall moves it
	e.Acceleration = Vector3.new(0, -drop.fall, 0) -- down the glass: world up is +Y (Kit.world)
	e.Drag = drop.Drag
	e.Squash = NumberSequence.new(0, drop.squash) -- round when it lands, stretched as it slides
	e.Transparency = NumberSequence.new(drop.Transparency)
	e.LightInfluence = drop.LightInfluence
	e.Color = ColorSequence.new(drop.Color)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
end

return table.freeze(RainParts)
