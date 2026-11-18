--!strict
-- Steam on a hot piece (brief 74 item 1): one ParticleEmitter on an Attachment, looking as Kit.Food.Eat.Hot.Steam says.
-- Thin Roblox glue; EatFxClient decides where and until when.
--
--   SteamFx.attach(parent, cfg) -> Steam   an Attachment under `parent` (a BasePart, or Terrain for a point in the
--       world: place it with steam:moveTo) holding the emitter, steaming at once. cfg is Kit.Food.Eat.Hot.Steam.
--   steam:moveTo(position)   the Attachment's world position (a point on Terrain), Lift studs above it
--   steam:stop()             stops new steam; the last particles finish rising, then it is gone
--   steam:destroy()          gone at once
-- Types: Cfg, Steam. Values: Kit.Food.Eat.Hot.Steam (Rate, LifeMin, LifeMax, Rise, SizeFrom, SizeTo, TransparencyFrom,
-- TransparencyTo, Spread, Lift, Colour).
-- ModuleScript at ReplicatedStorage.DalbitFood.SteamFx. Mirror of studio/services/ReplicatedStorage/DalbitFood/SteamFx.luau.

export type Cfg = {
	Rate: number,
	LifeMin: number,
	LifeMax: number,
	Rise: number,
	SizeFrom: number,
	SizeTo: number,
	TransparencyFrom: number,
	TransparencyTo: number,
	Spread: number,
	Lift: number,
	Colour: Color3,
}
local SteamFx = {}

local ATTACHMENT, EMITTER = "Steam", "SteamEmitter"

type Fields = { attachment: Attachment, emitter: ParticleEmitter, lift: number, life: number }
local Steam = {}
Steam.__index = Steam
export type Steam = typeof(setmetatable({} :: Fields, Steam))

function Steam.moveTo(self: Steam, position: Vector3)
	self.attachment.WorldPosition = position + Vector3.new(0, self.lift, 0)
end

function Steam.stop(self: Steam)
	self.emitter.Enabled = false
	local attachment = self.attachment
	task.delay(self.life, function()
		attachment:Destroy()
	end)
end

function Steam.destroy(self: Steam)
	self.attachment:Destroy()
end

function SteamFx.attach(parent: Instance, cfg: Cfg): Steam
	local attachment = Instance.new("Attachment")
	attachment.Name = ATTACHMENT
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = EMITTER
	emitter.Rate = cfg.Rate
	emitter.Lifetime = NumberRange.new(cfg.LifeMin, cfg.LifeMax)
	emitter.Speed = NumberRange.new(cfg.Rise)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(cfg.Spread, cfg.Spread)
	emitter.Size = NumberSequence.new(cfg.SizeFrom, cfg.SizeTo)
	emitter.Transparency = NumberSequence.new(cfg.TransparencyFrom, cfg.TransparencyTo)
	emitter.Color = ColorSequence.new(cfg.Colour)
	emitter.LightEmission = 0
	emitter.Acceleration = Vector3.zero
	emitter.Parent = attachment
	attachment.Parent = parent
	local self: Fields = { attachment = attachment, emitter = emitter, lift = cfg.Lift, life = cfg.LifeMax }
	return setmetatable(self, Steam)
end

return table.freeze(SteamFx)
