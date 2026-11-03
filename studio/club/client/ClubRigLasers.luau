--!strict
-- ECLIPSE's light rig: the lasers, while they are ClubRig's (under the rave's Rave_OwnAll they are RaveRig's).
--   ClubRigLasers.step(s)  -- the fan (s.fan, ClubRigLook) shown through a cosine ease as the beams' transparency (from
--       dark at rest to LaserT at full); it sweeps LaserSweep either way of its aim over LaserPeriod, opens its LaserFan
--       with the motion's spread and tilts between LaserRise and LaserTilt above level over LaserTiltPeriod, never down
--       (no beam toward the crowd); each beam ends where a ray along it hits (characters and the lasers excluded), at
--       most LaserMax; an emitter whose lens stands under LaserMinY stays dark; under "Hold" they stop where they are.
--       While the fan is fully dark its beams are disabled and nothing is raycast. Each lens follows its beams (brief 19
--       item 12): lit as far as the fan shows them, at Dim (as the rig's other LED parts) while they are off.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigLasers. Mirror of studio/club/client/ClubRigLasers.luau in the
-- project folder.
local Players = game:GetService("Players")

local ClubRigFixtures = require("./ClubRigFixtures")
local ClubRigState = require("./ClubRigState")
local BuildNames = require("../DalbitShared/BuildNames")

type State = ClubRigState.State
type Lamp = ClubRigFixtures.Lamp

local TURN = 2 * math.pi -- a full turn, in radians

local ClubRigLasers = {}

-- the rays exclude the lasers and every character
local function exclude(s: State)
	local list = s.exclude
	table.clear(list)
	table.insert(list, s.rig:FindFirstChild(BuildNames.Rig.Lasers) or s.script)
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character ~= nil then
			table.insert(list, character)
		end
	end
	s.rays.FilterDescendantsInstances = list
end

-- laser l's beams aimed and cut where they hit, its beams and lens at the fan's level (tr its transparency, fade its
-- NumberSequence when it moved)
local function laser(s: State, l: Lamp, tr: number, fade: NumberSequence?, pitch: number)
	local c, t, fan = s.cfg, s.t, s.fan
	local n = #l.targets
	local origin = l.origin
	local o = if origin ~= nil then origin.Position else Vector3.zero
	local from = l.part.CFrame * o
	local safe = from.Y >= c.laserMinY
	if not s.hold and safe and fan > 0 then
		local sweep = c.laserSweep * math.sin(TURN * t / c.laserPeriod)
		for k, target in l.targets do
			local phi = s.spread * (c.laserFan * (k - 1) / math.max(n - 1, 1) - c.laserFan / 2) + sweep
			local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
			local hit = workspace:Raycast(from, l.part.CFrame:VectorToWorldSpace(dir) * c.laserMax, s.rays)
			target.Position = o + dir * (if hit ~= nil then (hit.Position - from).Magnitude else c.laserMax)
		end
	end
	for _, b in l.beams do
		b.Enabled = safe and fan > 0
		b.Brightness = c.headMin + (1 - c.headMin) * s.glow
		if fade then
			b.Transparency = fade
		end
	end
	l.part.Transparency = c.dim * (1 - (if safe and fan > 0 then (1 - tr) / (1 - c.laserT) else 0))
end

function ClubRigLasers.step(s: State)
	if s.raving then
		s.fanT = nil
		return
	end
	local c, t = s.cfg, s.t
	local tr = 1 - (1 - c.laserT) * (1 - math.cos(TURN / 2 * s.fan)) / 2
	local fade = if tr ~= s.fanT then NumberSequence.new(tr) else nil
	s.fanT = tr
	local pitch = c.laserRise + (c.laserTilt - c.laserRise) * (1 - math.cos(TURN * t / c.laserTiltPeriod)) / 2
	exclude(s)
	for _, l in s.fx.lasers do
		laser(s, l, tr, fade, pitch)
	end
end

return table.freeze(ClubRigLasers)
