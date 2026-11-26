--!strict
-- ECLIPSE's light rig: the wash's par cans and the strobes.
--   ClubRigPars.pars(s)     -- the par cans (item 17) glow and shine in the room's colour, breathing with the swell; with
--       the rave's cones (ClubRigHook's s.cones) each par's level comes from the bus (the room's breath where it leaves
--       one out), white where the bus says so; while the pattern slot's Wash layer plays (s.lamps, CoordVenueLamps), a par
--       it addresses (its model's number the layer's index) takes the layer's level in its role's colour, the lasers'
--       (s.lampAccents, s.lampWhite), on its light and lens, except under "Off", where every par is dark. s.breath is left at the last par's level, as the halo reads it.
--   ClubRigPars.strobes(s)  -- each strobe fires straight down on its own flash (s.strobeLit), at StrobeBrightness
--       (times the rave's beat flash boost, s.raveBoost, and a pattern flash's level, s.strobeLevel); dark under "Off". With reduce motion on they stay dark, and
--       under "Strobe" glow steadily at ClubLife's CalmFlash of their brightness.
--   ClubRigPars.land(s, radius, keyFrom, sink)  -- the landing light's feed (Kit.ShowCoord.Landing, brief 85 item 6;
--       ClubRig calls it after pars, only while the landing light is on): each lit par's landing spot given to sink, keyed
--       keyFrom plus its place in the rig's pars (so it never meets a head's key). A par shines straight down (Build.Club's
--       washPar), so its beam runs from its lens down to the pit's floor (the bottom of s.cfg's pit box); the pool is
--       radius studs, the level its light's Brightness over parBright (at most a full one; the level pars set, whether
--       or not the light is on), the colour its light's.
--   ClubRigPars.landed(s, keyFrom, owns)  -- after the landing light's commit: each par's own SpotLight off where
--       owns(its key) (keyed as land keys it), so one light lights each spot; its Brightness and Color stay the par's.
--       Outside the landing light pars never switch a par's light off.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigPars. Mirror of studio/club/client/ClubRigPars.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local CoordNames = require("./Show/Coord/CoordNames")
local CoordVenueLamps = require("./CoordVenueLamps")

type State = ClubRigState.State

local WASH = CoordNames.Layer.Wash

local ClubRigPars = {}

function ClubRigPars.pars(s: State)
	local c, cones = s.cfg, s.cones
	local breath = s.breath
	local breathAll = breath
	-- the last par's level, which the halo reads
	local lastShown = breath
	local lamps = s.lamps
	local layer = CoordVenueLamps.layerOf(lamps, WASH)
	for _, q in s.fx.pars do
		local washColor, lensColor = s.washColor, s.lensColor
		if cones ~= nil and cones.parWhite[q.lens] then
			washColor, lensColor = c.white, c.lensWhite
		end
		if cones ~= nil then
			breath = cones.pars[q.lens] or breathAll
		end
		local n = q.number
		local level = if layer ~= nil then CoordVenueLamps.level(layer, n) else nil
		local shown = breath
		if lamps ~= nil and layer ~= nil and n ~= nil and level ~= nil and not s.off then
			shown = level
			washColor = CoordVenueLamps.colourOf(lamps, layer.colour[n], s.lampAccents, s.lampWhite)
			lensColor = washColor
		end
		q.lens.Transparency = c.dim * (1 - shown)
		q.lens.Color = lensColor
		local light = q.light
		if light ~= nil then
			light.Brightness = c.parBright * shown
			light.Color = washColor
		end
		lastShown = shown
	end
	s.breath = lastShown
end

function ClubRigPars.strobes(s: State)
	local c, life, off = s.cfg, s.life, s.off
	local strobeBright = c.strobeBright * s.raveBoost
	local glowing = 0
	if s.calm and s.cue == ClubNames.Cue.Strobe and life ~= nil then
		local calmFlash = life:GetAttribute(ClubRigNames.Life.CalmFlash)
		glowing = if type(calmFlash) == "number" then calmFlash else 0
	end
	local strobeLit, strobeLevel = s.strobeLit, s.strobeLevel
	for i, strobe in s.fx.strobes do
		local lit = strobeLit[i] == true and not off
		local light = strobe.light
		if light ~= nil then
			local level = strobeLevel[i]
			local bright = if level ~= nil then strobeBright * level else strobeBright
			light.Brightness = if lit then bright else strobeBright * glowing
		end
		strobe.part.Transparency = if lit then 0 else c.dim * (1 - glowing)
	end
end

-- a landing spot's receiver: its key, the hit, the beam's start at the lens, the pool's radius, its level, colour
export type Sink = (
	key: number,
	hit: Vector3,
	from: Vector3,
	radius: number,
	level: number,
	r: number,
	g: number,
	b: number
) -> ()

function ClubRigPars.land(s: State, radius: number, keyFrom: number, sink: Sink)
	local c = s.cfg
	if c.parBright <= 0 then
		return
	end
	local floorY = c.pitBox.Position.Y - c.pitSize.Y / 2
	for i, q in s.fx.pars do
		local light = q.light
		-- a par's level is its Brightness (its Enabled is the landing light's: landed)
		if light ~= nil and light.Brightness > 0 then
			local from = q.lens.Position
			if from.Y > floorY then
				local colour = light.Color
				sink(
					keyFrom + i,
					Vector3.new(from.X, floorY, from.Z),
					from,
					radius,
					math.min(light.Brightness / c.parBright, 1),
					colour.R,
					colour.G,
					colour.B
				)
			end
		end
	end
end

function ClubRigPars.landed(s: State, keyFrom: number, owns: (key: number) -> boolean)
	for i, q in s.fx.pars do
		local light = q.light
		if light ~= nil then
			light.Enabled = not owns(keyFrom + i)
		end
	end
end

return table.freeze(ClubRigPars)
