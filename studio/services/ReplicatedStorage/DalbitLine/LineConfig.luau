--!strict
-- LineConfig: THE LINE's own values (brief 61 item 52, docs/detail-notes/61/phase2-design.md), each with its reason.
-- Pure data over LineNames; requires nothing else. ReplicatedStorage.DalbitLine.LineConfig. LineRules and LineRush read it.
-- A band's times are seconds on the server's clock; a ring's bands are shares 0..1 of the cycle, 1 being the closing
-- moment. Values marked "proposed" are new and wait for the user's look.
local LineNames = require("./LineNames")

local Step, Kind = LineNames.Step, LineNames.Kind

export type HoldBand = { greenFrom: number, greenTo: number, amberTo: number, capTo: number }
export type RingBand = { period: number, greenFrom: number, greenTo: number, amberFrom: number }
export type FlipShares = {
	BrowningAt: number,
	DoneAt: number,
	DoneWindow: number,
	CharDelay: number,
	BurntDeepen: number,
	BrowningGoodFrom: number,
}
-- the cook's HUD (studio/player/client/LineHud*): sizes are multiples of Kit.Display.Unit, so they sit on the spacing grid
export type HudConfig = {
	RingUnits: number, -- the ring's diameter
	BarUnits: number, -- FLIP's bar's width
	LiftStuds: number, -- how far above the station part's centre the HUD floats
	MaxStuds: number, -- the farthest from the camera it shows
	TickUnits: number, -- the band ticks' length across the ring's thickness
	GlintSeconds: number, -- how long a Perfect dish's sheen takes to fade
	GlintFill: number, -- the sheen's starting transparency (1 is none)
}
export type Config = {
	Hud: HudConfig,
	Kinds: { [string]: string },
	Holds: { [string]: HoldBand },
	Rings: { [string]: RingBand },
	FlipShares: FlipShares,
	FlipClass: string,
	Points: { [string]: number },
	Rush: { On: number, Off: number },
}

local LineConfig: Config = {
	-- every timed step and how it is judged; a step not listed is a plain tap and carries no mark
	Kinds = {
		[Step.Simmer] = Kind.Hold,
		[Step.Steam] = Kind.Hold,
		[Step.Brew] = Kind.Hold,
		[Step.Flip] = Kind.Gap,
		[Step.Plate] = Kind.Ring,
		[Step.Assemble] = Kind.Ring,
		[Step.Scoop] = Kind.Ring,
	},
	-- a held step's bands in seconds: released before greenFrom cancels silently, green to greenTo is PERFECT, amber to
	-- amberTo is GOOD, later is PLAIN (it still completes). capTo is the hold at which the prompt completes on its own,
	-- the end of the PLAIN tail: amberTo plus one more amber band (amberTo - greenTo), so a full hold is PLAIN and still
	-- completes. SIMMER's bands are the user's (3.0 to 3.8, amber to 5); STEAM, BREW and every capTo are proposed
	Holds = {
		[Step.Simmer] = { greenFrom = 3.0, greenTo = 3.8, amberTo = 5.0, capTo = 6.2 },
		[Step.Steam] = { greenFrom = 2.5, greenTo = 3.3, amberTo = 4.5, capTo = 5.7 }, -- proposed
		[Step.Brew] = { greenFrom = 4.0, greenTo = 4.8, amberTo = 6.0, capTo = 7.2 }, -- proposed
	},
	-- a cycling ring's period in seconds and its bands as shares of the cycle (it closes at 1): a tap from amberFrom
	-- is GOOD, from greenFrom to greenTo PERFECT, earlier PLAIN. All proposed
	Rings = {
		[Step.Plate] = { period = 1.6, greenFrom = 0.85, greenTo = 1.0, amberFrom = 0.7 },
		[Step.Assemble] = { period = 1.6, greenFrom = 0.85, greenTo = 1.0, amberFrom = 0.7 },
		[Step.Scoop] = { period = 1.4, greenFrom = 0.85, greenTo = 1.0, amberFrom = 0.7 },
	},
	-- FLIP's one-sided grill class (GrillPiece.Config.Classes entry, built by LineRules.flipConfig): its stage times
	-- are these shares of the dish's kitchen cook seconds (Kit.Food.Kitchen.Classes[class].cook), so Kit.Food.Grill is
	-- untouched. DONE is PERFECT; a browning side from BrowningGoodFrom of its stage on, or a done side already charring,
	-- is GOOD; raw, early browning or burnt is PLAIN. All proposed
	FlipShares = {
		BrowningAt = 0.25,
		DoneAt = 0.4,
		DoneWindow = 0.2,
		CharDelay = 0.1,
		BurntDeepen = 0.4,
		BrowningGoodFrom = 0.5,
	},
	FlipClass = "Fry", -- the synthetic class's key in that config
	-- a step's points; a dish is graded from its steps' marks (LineRules.dishMark)
	Points = { [LineNames.Mark.Perfect] = 2, [LineNames.Mark.Good] = 1, [LineNames.Mark.Plain] = 0 },
	-- the cook's HUD over the station and the Perfect dish's sheen. All proposed
	Hud = {
		RingUnits = 20,
		BarUnits = 32,
		LiftStuds = 3,
		MaxStuds = 40,
		TickUnits = 1,
		GlintSeconds = 3,
		GlintFill = 0.75,
	},
	-- ORDER RUSH: tickets on the rail that switch the light on, and the count at or under which it goes off
	Rush = { On = 6, Off = 3 },
}

table.freeze(LineConfig.Kinds)
for _, band in LineConfig.Holds do
	table.freeze(band)
end
for _, band in LineConfig.Rings do
	table.freeze(band)
end
table.freeze(LineConfig.Holds)
table.freeze(LineConfig.Rings)
table.freeze(LineConfig.FlipShares)
table.freeze(LineConfig.Points)
table.freeze(LineConfig.Rush)
table.freeze(LineConfig.Hud)

return table.freeze(LineConfig)
