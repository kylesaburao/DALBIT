--!strict
-- MixLineConfig: the numbers of the DJ line's server wiring that MixConfig does not hold, each with its reason (the line's rules
-- numbers, the rate limits of join, leave and invite, and the stand radius are MixConfig's). Pure Luau, no Roblox API; requires
-- nothing.
--   Tick    Seconds (how often the line's clock, the hall's presence and the on-air stand check run)
--   Prompt  Distance (studs the console prompt shows from), PartSize (the invisible part the prompt hangs on, a cube's side),
--           HoldSeconds (0: a press), FrontGap (studs the prompt's part stands out from the console's hall-facing edge,
--           Plan.DJ_CONSOLE's high plan y edge, into the hall: MixLineSpot)
--   Notice  Seconds (how long a refusal's words, such as UNLOCK, show to the player)
--   SetWord Seconds (how long a finished turn's card, with its REJOIN DJ LINE button, shows to the DJ, from the turn's end:
--           brief 61 item 169.1)
--   Panel   MaxCount (the DJ LINE panel's line count reads MaxCount+ past it), PendingSeconds (how long a press waits on the
--           server before its button dims and pulses), AnswerSeconds (how long a JOIN or LEAVE waits for the line to take it
--           before the panel reads COULDN'T JOIN: MixLinePress)
--   Rate    ActSeconds (the gap between one player's takes, votes, accepts, declines and leaves of the decks)
--   Place   FreeSeconds (how long a player the line places is given to come free of what holds them: MixLineFree)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineConfig. Tested through the server's tests/mix_line.luau.
export type MixLineConfig = {
	Tick: { Seconds: number },
	Prompt: { Distance: number, PartSize: number, HoldSeconds: number, FrontGap: number },
	Notice: { Seconds: number },
	SetWord: { Seconds: number },
	Panel: { MaxCount: number, PendingSeconds: number, AnswerSeconds: number },
	Rate: { ActSeconds: number },
	Place: { FreeSeconds: number },
}

local MixLineConfig: MixLineConfig = {
	Tick = table.freeze({ Seconds = 1 }), -- the 30 s on-air clock and the 45 s call-up are read to the second
	Prompt = table.freeze({
		-- the prompt's part sits on the console's hall side: the line at Plan.DJ_FRONT and against the console reaches it, and
		-- the DJ at Plan.DJ_SPOT reaches it across the console's depth (tests/mix_line_spot.luau)
		Distance = 10,
		PartSize = 1,
		HoldSeconds = 0, -- JOIN, LEAVE and TAKE THE DECKS are single presses
		FrontGap = 1, -- one part's side: the part stands clear of the console's brass edge, in the hall
	}),
	Notice = table.freeze({ Seconds = 3 }), -- as long as the vote's result words (MixConfig.Vote.ResultSeconds)
	SetWord = table.freeze({ Seconds = 15 }), -- long enough to read the word and decide to rejoin
	Panel = table.freeze({
		MaxCount = 99, -- two digits keep the header's tag one width (the DjLine board's 99+ IN LINE)
		PendingSeconds = 0.3, -- the DjLine board's state 15: a quick answer never flickers the button
		AnswerSeconds = 2, -- the line publishes a JOIN or LEAVE it took at once, so a round trip with slack: none came
	}),
	Rate = table.freeze({ ActSeconds = 0.5 }), -- a deliberate press, well under a double click, and no flood
	-- a seat's let-go replicates from the player's own client within a few frames; a second is never felt at a take and ends a
	-- hold that will not let go
	Place = table.freeze({ FreeSeconds = 1 }),
}

return table.freeze(MixLineConfig)
