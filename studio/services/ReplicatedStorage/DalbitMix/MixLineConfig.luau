--!strict
-- MixLineConfig: the numbers of the DJ line's server wiring that MixConfig does not hold, each with its reason (the line's rules
-- numbers, the rate limits of join, leave and invite, and the stand radius are MixConfig's). Pure Luau, no Roblox API; requires
-- nothing.
--   Tick    Seconds (how often the line's clock, the hall's presence and the on-air stand check run)
--   Prompt  Distance (studs the console prompt shows from), PartSize (the invisible part the prompt hangs on, a cube's side),
--           HoldSeconds (0: a press)
--   Notice  Seconds (how long a refusal's words, such as UNLOCK, show to the player)
--   SetWord Seconds (how long a finished turn's set word, with its REJOIN LINE button, shows to the DJ)
--   Rate    ActSeconds (the gap between one player's takes, votes, accepts, declines and leaves of the decks)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineConfig. Tested through the server's tests/mix_line.luau.
export type MixLineConfig = {
	Tick: { Seconds: number },
	Prompt: { Distance: number, PartSize: number, HoldSeconds: number },
	Notice: { Seconds: number },
	SetWord: { Seconds: number },
	Rate: { ActSeconds: number },
}

local MixLineConfig: MixLineConfig = {
	Tick = table.freeze({ Seconds = 1 }), -- the 30 s on-air clock and the 45 s call-up are read to the second
	Prompt = table.freeze({
		Distance = 10, -- the console is 20 studs wide; a guest at the front reaches the prompt from a stride away
		PartSize = 1,
		HoldSeconds = 0, -- JOIN, LEAVE and TAKE THE DECKS are single presses
	}),
	Notice = table.freeze({ Seconds = 3 }), -- as long as the vote's result words (MixConfig.Vote.ResultSeconds)
	SetWord = table.freeze({ Seconds = 15 }), -- long enough to read the word and decide to rejoin
	Rate = table.freeze({ ActSeconds = 0.5 }), -- a deliberate press, well under a double click, and no flood
}

return table.freeze(MixLineConfig)
