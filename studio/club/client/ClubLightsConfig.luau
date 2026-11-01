--!strict
-- ECLIPSE's LIGHTS cues (README "ECLIPSE LIGHTS", b4 features design item 1): their values, owned here (the LIGHTS
-- cues' Config, P1), not Kit. Pure Luau, no Roblox API.
--   ClubLightsConfig.Span[kind]   -- seconds from a cue's At to its Until, which ClubLights publishes: BLACKOUT DROP's
--                                 -- give-up with no drop, STROBE BURST's length, LASER SWEEP's length for a track with
--                                 -- no tempo; AUTO has none (it clears the cue), nor CONFETTI and FOG BLAST (each its
--                                 -- own channel, ConfettiAt and FogAt)
--   ClubLightsConfig.ConfettiWindow -- seconds after a ConfettiAt within which a client fires the burst (one that sees
--                                 -- it later fires nothing)
--   ClubLightsConfig.SweepBars    -- LASER SWEEP's length in bars, for a track with a tempo
--   ClubLightsConfig.DropMargin   -- seconds of track time before a drop's lead (CueLead) that BLACKOUT DROP hands the
--                                 -- rig back to the music, so ClubRig's reader meets the drop's lead under Music
--   ClubLightsConfig.FogSeconds   -- FOG BLAST's puff: seconds from a FogAt that the haze machines blow hard
--   ClubLightsConfig.FogRate      -- particles a second each haze machine's emitter blows through a FOG BLAST
--   ClubLightsConfig.FogSpeed     -- studs a second they leave its nozzle at
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubLightsConfig. Mirror of studio/club/client/ClubLightsConfig.luau in
-- the project folder.
local ClubLightsNames = require("./ClubLightsNames")

local K = ClubLightsNames.Kind

local ClubLightsConfig = table.freeze({
	Span = table.freeze({
		[K.Blackout] = 32,
		[K.Strobe] = 4,
		[K.Sweep] = 15,
	}) :: { [string]: number },
	ConfettiWindow = 1,
	SweepBars = 8,
	DropMargin = 0.15,
	FogSeconds = 6,
	FogRate = 30,
	FogSpeed = 4,
})

export type Config = typeof(ClubLightsConfig)

return ClubLightsConfig
