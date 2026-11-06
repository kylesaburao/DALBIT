--!strict
-- ECLIPSE's blasts (README "ECLIPSE blasts"): the values of the CO2 jets and the confetti, in one frozen table. Pure
-- Luau with no requires, so the offline test (studio/club/tests/blasts.luau) reads it. Distances are studs, times
-- seconds, speeds studs a second, a range { min, max }. Where the booth and the pit stand is Plan's (ClubBlastsLayout
-- places them); the colours are the club's own (Kit.LightColorLed's white, the rig's wash), read by ClubBlasts.
--   Co2.<v>       -- the jets: Nozzles along the DJ console's pit face, EndInset in from its ends, FrontGap out from
--                 -- it, Height above the lower floor; each blast Seconds long at Rate puffs a second a nozzle
--   Confetti.<v>  -- the confetti: falling from BelowRig under the rig's underside over the pit less Inset each side,
--                 -- Seconds long at Rate pieces a second in each of its two colours, vanishing before the pit floor
--   ReduceShare   -- the share of every rate (and the jets' speed) kept while the player's reduce motion is on
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBlastsConfig. Mirror of studio/club/client/ClubBlastsConfig.luau in
-- the project folder.
local ClubBlastsConfig = table.freeze({
	Co2 = table.freeze({
		Nozzles = 4, -- spaced evenly across the console's face (Plan.DJ_CLUB)
		EndInset = 2, -- from each end of the console's face to the outer nozzle
		FrontGap = 0.6, -- out from the console's face toward the pit, so a jet clears it
		Height = 0.3, -- the nozzle's emit point above the lower floor
		PartSize = 0.4, -- the invisible part each nozzle's emitter sits on
		Seconds = 1.2, -- a blast's length: a real jet's short hiss
		Rate = 90, -- puffs a second from each nozzle while it blasts
		Speed = table.freeze({ 26, 34 }), -- straight up, slowed by Drag to a column about ten studs high
		Drag = 2.5,
		Spread = 6, -- degrees off vertical
		Life = table.freeze({ 0.9, 1.4 }),
		Size = table.freeze({ 1.2, 5 }), -- across, at the nozzle and at the end of its life
		Transparency = table.freeze({ 0.15, 1 }), -- at the nozzle and at the end of its life
		LightInfluence = 0.6, -- lit partly by the room, so it takes the wash without glowing
		Brightness = 1,
	}),
	Confetti = table.freeze({
		Inset = 2, -- in from the pit's edge on each side
		BelowRig = 1, -- the emit plane under the rig's underside (Plan.CLUB_RIG_MIN_Z)
		Depth = 0.2, -- the emit box's thickness
		Seconds = 3, -- a fall's length
		Rate = 140, -- pieces a second in each colour
		Speed = table.freeze({ 4, 6 }), -- straight down; the fastest piece vanishes as it reaches the pit floor
		Spread = 25, -- degrees off vertical: a drift as it falls
		Size = 0.25, -- across
		RotSpeed = 240, -- degrees a second either way: the pieces tumble
		Fade = 0.15, -- the share of its life over which a piece fades out at the end
		LightInfluence = 0.6,
		Brightness = 1,
		Texture = "rbxasset://textures/particles/SquareParticle.png", -- the engine's plain square, a confetti piece
	}),
	ReduceShare = 0.4,
})

export type Co2 = typeof(ClubBlastsConfig.Co2)
export type Confetti = typeof(ClubBlastsConfig.Confetti)

return ClubBlastsConfig
