--!strict
-- ECLIPSE's light rig: the halo's glow and the corona, while they are ClubRig's (while RaveRig asks for the loop, under
-- Rave_OwnLoop or Rave_OwnAll, they are RaveRig's).
--   ClubRigHalo.step(s)  -- the halo's glow lines (the parts named Glow in the rig's Halo model) follow the swell: from
--       GlowMin of full to full as it runs from LevelLo to LevelHi (s.breath: dark under "Off", full under "Hold"); the
--       corona (the rig's Corona model: its Glow parts and its lights) glows at CoronaGlow of the halo's glow, its lights
--       at CoronaBrightness scaled the same
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigHalo. Mirror of studio/club/client/ClubRigHalo.luau in the
-- project folder.
local ClubRigState = require("./ClubRigState")

type State = ClubRigState.State

local ClubRigHalo = {}

function ClubRigHalo.step(s: State)
	if s.looping then
		return
	end
	local c, fx = s.cfg, s.fx
	-- the halo's glow: from glowMin of full to full as the swell runs from levelLo to levelHi
	local haloGlow = s.breath
	for _, p in fx.glows do
		p.Transparency = c.dim * (1 - haloGlow)
	end
	-- the corona: coronaGlow of the halo's glow, its lights scaled the same
	local coronaOn = c.coronaGlow * haloGlow
	for _, p in fx.coronaGlows do
		p.Transparency = c.dim * (1 - coronaOn)
	end
	for _, l in fx.coronaLights do
		l.Brightness = c.coronaBright * coronaOn
	end
end

return table.freeze(ClubRigHalo)
