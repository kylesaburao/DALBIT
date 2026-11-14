--!strict
-- The player-flown sky cars' server glue names (brief 69): the pilot remote, its verbs and replies, the attributes on a
-- player car and the prompts' names, so no module writes one as a literal. Pure Luau, no Roblox API. The car's own names
-- (its parts, State, RestAt, Piloted) are SkyCarNames'; the flight's are SkyCarFlightNames'.
--   SkyCarPilotNames.Remote          the pilot RemoteEvent's name, in ReplicatedStorage.DalbitSkyCar (SkyCarPilotRemotes
--                                    makes it; its protocol is in SkyCarPilotRemotes' header)
--   SkyCarPilotNames.Verb.<v>        the client's verbs: Summon, SendAway, Lock, Unlock, Exit, Flew, Touchdown, Section,
--                                    Rows (each a Kit.SkyCar.Pilot.Limits key)
--   SkyCarPilotNames.Reply.<r>       the server's replies to one client: Section, Rows, Failed
--   SkyCarPilotNames.Attr.<a>        on a player car Model: Owner (the owner's UserId, on every player car from its spawn
--                                    or adoption until it is gone), Plate (the plate's word, Kit.SkyCar.Pilot.Plates),
--                                    Locked (the pilot's LOCK, item 13), Outside (true while a car summoned from indoors
--                                    waits outside for its owner, the on-screen marker's cue, item 9)
--   SkyCarPilotNames.Prompt.<p>      the prompts' Names: Fly (on every takeable car's boarding points) and Ride (a player
--                                    car's own RIDE)
-- Test: tests/skycar_pilot_names.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames.luau.

export type Verb = "Summon" | "SendAway" | "Lock" | "Unlock" | "Exit" | "Flew" | "Touchdown" | "Section" | "Rows"
export type Reply = "Section" | "Rows" | "Failed"

return table.freeze({
	Remote = "SkyCarPilot",
	Verb = table.freeze({
		Summon = "Summon" :: Verb,
		SendAway = "SendAway" :: Verb,
		Lock = "Lock" :: Verb,
		Unlock = "Unlock" :: Verb,
		Exit = "Exit" :: Verb,
		Flew = "Flew" :: Verb,
		Touchdown = "Touchdown" :: Verb,
		Section = "Section" :: Verb,
		Rows = "Rows" :: Verb,
	}),
	Reply = table.freeze({
		Section = "Section" :: Reply,
		Rows = "Rows" :: Reply,
		Failed = "Failed" :: Reply,
	}),
	Attr = table.freeze({
		Owner = "Owner",
		Plate = "Plate",
		Locked = "Locked",
		Outside = "Outside",
	}),
	Prompt = table.freeze({
		Fly = "SkyCarFly",
		Ride = "SkyCarPilotRide",
	}),
})
