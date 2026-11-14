--!strict
-- The names of the client-played NPC animation (brief 61 item 242): the slots a body's server publishes, the
-- attribute each slot is on (on the NPC model), the switch's attribute, the CollectionService tag on every NPC body,
-- the two clocks a record is timed on and the animation priorities a record may name. It owns the names only: the
-- slot attributes are written by the server's slot model and read by each client's runner, the switch by
-- NpcAnimSwitch, the tag by the code that spawns a body. Plain data that requires nothing, so servers, clients and the offline tests
-- read it alike.
--   NpcAnimNames.Slot.<s>     -- the slots: Act (a whole-body action: a dance, a DJ loop, a strum, a keeper's work),
--                             -- Over (an upper-body overlay or seated pose: a held umbrella, a glass held up), Shot (a
--                             -- one-shot: a react, a drop move, a throw, a bow, a toast, a bite, a sip, a hiccup), Walk
--                             -- (the walk loop's override: a wobble, an anchored body's stride along its Path), Pose (a looped hold beside the base and Over: a star's
--                             -- photo hold or plating; it never stops the gait, as Act does), Path (an anchored body's
--                             -- walk), Seed (the dancer's lag seed name, a plain string)
--   NpcAnimNames.SlotAttr.<s> -- the string attribute on the NPC model each slot is published on: Act, Over, Shot,
--                             -- Walk and Pose hold an NpcAnimRecord record, Path an NpcAnimRecord path, Seed the plain name
--   NpcAnimNames.Attr.ClientAnim -- the boolean on ReplicatedStorage.DalbitNpcs that says the clients play the NPCs'
--                             -- animation (NpcAnimSwitch, mirroring Kit.Npc.ClientAnim)
--   NpcAnimNames.Attr.Venue   -- the string attribute on a club or stadium NPC model naming the venue (a VenueNames id:
--                             -- VenueNames.Default for ECLIPSE, else its Kit.ShowVenues id) whose song its Music
--                             -- records are on; set by the venue's server code, read by each client's runner
--   NpcAnimNames.Tag.Body     -- the CollectionService tag for every NPC body (house, club, stadium, street), which
--                             -- the client runner finds bodies by; no body carries it until the spawn adds it (NpcNames.Tag.Npc is the house's and
--                             -- the streets' own, read by the food and bar scripts)
--   NpcAnimNames.Clock.<c>    -- Music (song seconds on the listener's clock) and Server (workspace:GetServerTimeNow())
--   NpcAnimNames.Priority.<p> -- the Enum.AnimationPriority names a record may carry
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcAnimNames and, through the symlink
-- studio/npc/client/NpcAnimNames.luau, at ReplicatedStorage.DalbitNpcs.NpcAnimNames (one source). Tested by
-- studio/npc/tests/npcanim.luau.

export type NpcAnimNames = {
	Slot: { Act: string, Over: string, Shot: string, Walk: string, Pose: string, Path: string, Seed: string },
	SlotAttr: { [string]: string },
	Attr: { ClientAnim: string, Venue: string },
	Tag: { Body: string },
	Clock: { Music: string, Server: string },
	Priority: { [string]: string },
}

local NpcAnimNames: NpcAnimNames = table.freeze({
	Slot = table.freeze({
		Act = "Act",
		Over = "Over",
		Shot = "Shot",
		Walk = "Walk",
		Pose = "Pose",
		Path = "Path",
		Seed = "Seed",
	}),
	SlotAttr = table.freeze({
		Act = "NpcAnimAct",
		Over = "NpcAnimOver",
		Shot = "NpcAnimShot",
		Walk = "NpcAnimWalk",
		Pose = "NpcAnimPose",
		Path = "NpcAnimPath",
		Seed = "NpcAnimSeed",
	}),
	Attr = table.freeze({ ClientAnim = "NpcClientAnim", Venue = "NpcAnimVenue" }),
	Tag = table.freeze({ Body = "DalbitNpcBody" }),
	Clock = table.freeze({ Music = "music", Server = "server" }),
	Priority = table.freeze({
		Core = "Core",
		Idle = "Idle",
		Movement = "Movement",
		Action = "Action",
		Action2 = "Action2",
		Action3 = "Action3",
		Action4 = "Action4",
	}),
})

return NpcAnimNames
