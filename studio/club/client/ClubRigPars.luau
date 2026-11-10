--!strict
-- ECLIPSE's light rig: the wash's par cans and the strobes.
--   ClubRigPars.pars(s)     -- the par cans (item 17) glow and shine in the room's colour, breathing with the swell; with
--       the rave's cones (ClubRigHook's s.cones) each par's level comes from the bus (the room's breath where it leaves
--       one out), white where the bus says so. s.breath is left at the last par's level, as the halo reads it.
--   ClubRigPars.strobes(s)  -- each strobe fires straight down on its own flash (s.strobeLit), at StrobeBrightness
--       (times the rave's beat flash boost, s.raveBoost); dark under "Off". With reduce motion on they stay dark, and
--       under "Strobe" glow steadily at ClubLife's CalmFlash of their brightness.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigPars. Mirror of studio/club/client/ClubRigPars.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")

type State = ClubRigState.State

local ClubRigPars = {}

function ClubRigPars.pars(s: State)
	local c, cones = s.cfg, s.cones
	local breath = s.breath
	local breathAll = breath
	for _, q in s.fx.pars do
		local washColor, lensColor = s.washColor, s.lensColor
		if cones ~= nil and cones.parWhite[q.lens] then
			washColor, lensColor = c.white, c.lensWhite
		end
		if cones ~= nil then
			breath = cones.pars[q.lens] or breathAll
		end
		q.lens.Transparency = c.dim * (1 - breath)
		q.lens.Color = lensColor
		local light = q.light
		if light ~= nil then
			light.Brightness = c.parBright * breath
			light.Color = washColor
		end
	end
	s.breath = breath
end

function ClubRigPars.strobes(s: State)
	local c, life, off = s.cfg, s.life, s.off
	local strobeBright = c.strobeBright * s.raveBoost
	local glowing = 0
	if s.calm and s.cue == ClubNames.Cue.Strobe and life ~= nil then
		local calmFlash = life:GetAttribute(ClubRigNames.Life.CalmFlash)
		glowing = if type(calmFlash) == "number" then calmFlash else 0
	end
	local strobeLit = s.strobeLit
	for i, strobe in s.fx.strobes do
		local lit = strobeLit[i] == true and not off
		local light = strobe.light
		if light ~= nil then
			light.Brightness = if lit then strobeBright else strobeBright * glowing
		end
		strobe.part.Transparency = if lit then 0 else c.dim * (1 - glowing)
	end
end

return table.freeze(ClubRigPars)
