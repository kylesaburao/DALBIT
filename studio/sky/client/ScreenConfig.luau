--!strict
-- The city screens' values (brief 34, docs/detail-notes/b5-features-design.md section 7, items 17 and 18): pure Luau, no
-- requires but SkyNames, so the client (ReplicatedStorage.DalbitSky.CityScreens) and the offline tests
-- (studio/sky/tests/screens.luau) read one table. The pure rules that turn these and the sky's state into a screen's
-- words are ReplicatedStorage.DalbitSky.ScreenContent.
--   ScreenConfig.Period        -- seconds each slot of the rotation shows, on the server's clock, so every screen and
--                              -- every client turns together
--   ScreenConfig.Refresh       -- seconds between redraws while a screen is streamed in: the clock's minute and the
--                              -- countdown's second move without a change signal
--   ScreenConfig.Rotation      -- the slots in their order (SkyNames.Slot), repeating. A Drones slot while no show is
--                              -- live, and an Event slot while the night count is unknown, shows an ad instead.
--   ScreenConfig.Lines         -- the landscape screens' one row per slot: Clock (string.format with the clock and the
--                              -- weather words), Event (with the countdown's minutes and seconds), EventOn (while an
--                              -- event is on, or the event night is dark), Drones (while a show is live)
--   ScreenConfig.Words         -- the portrait screen's word per slot (stacked one letter a line): Event and Drones;
--                              -- the Clock slot shows the weather word, an ad its own word
--   ScreenConfig.Ads           -- made-up 2100 ads for original brands: each its row and its portrait word, shown in
--                              -- turn by the slots that can show one (ScreenContent.ad)
--   ScreenConfig.MarginUnits   -- inside the screen's edge, all round, in Kit.Display.Unit (px of the SurfaceGui)
--   ScreenConfig.PadUnits      -- inside the text's section, all round, in Kit.Display.Unit
--   ScreenConfig.ShortSide     -- px of the drawing face's short side, by orientation (Landscape, Portrait): the
--                              -- SurfaceGui's PixelsPerStud is this over the short side's studs
--   ScreenConfig.Brightness    -- the SurfaceGui's Brightness: a self-lit screen that reads across the city at night
-- Every text is upper-case English (the portrait's 달빛 is the house's wordmark), one row, never the middle dot.
-- ModuleScript at ReplicatedStorage.DalbitSky.ScreenConfig. Mirror of studio/sky/client/ScreenConfig.luau in the
-- project folder.
local N = require("./SkyNames")
local S = N.Slot

export type Ad = { line: string, word: string }
export type Lines = { Clock: string, Event: string, EventOn: string, Drones: string }
export type Words = { Event: string, Drones: string }
export type Orientations = { Landscape: number, Portrait: number }

local ScreenConfig = {}

ScreenConfig.Period = 10 -- every 10 s (the user's "that rotation")
ScreenConfig.Refresh = 1

ScreenConfig.Rotation = table.freeze({ S.Clock, S.Event, S.Ad, S.Drones, S.Ad })

ScreenConfig.Lines = table.freeze({
	Clock = "SEOUL %s %s",
	Event = "EVENT NIGHT IN %d:%02d",
	EventOn = "EVENT NIGHT AT ECLIPSE NOW",
	Drones = "DRONE SHOW LIVE NOW",
}) :: Lines

ScreenConfig.Words = table.freeze({
	Event = "ECLIPSE",
	Drones = "DRONES",
}) :: Words

ScreenConfig.Ads = table.freeze({
	table.freeze({ line = "HANULGO AIR TAXI EVERY 2 MIN", word = "TAXI" }) :: Ad,
	table.freeze({ line = "GUKSU 9 ROBOT NOODLE BAR", word = "NOODLE" }) :: Ad,
	table.freeze({ line = "GUREUM SKY GARDEN TEA HOUSE", word = "TEA" }) :: Ad,
	table.freeze({ line = "MOONLIGHT 600 M UP", word = "달빛" }) :: Ad,
	table.freeze({ line = "MOONLIGHT KOREAN BBQ", word = "MOONLIGHT" }) :: Ad,
}) :: { Ad }

ScreenConfig.MarginUnits = 3
ScreenConfig.PadUnits = 2

ScreenConfig.ShortSide = table.freeze({
	Landscape = 240,
	Portrait = 120,
}) :: Orientations

ScreenConfig.Brightness = 2

return table.freeze(ScreenConfig)
