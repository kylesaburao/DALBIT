--!strict
-- The house NPCs' names that servers and clients share: the instances Life makes or finds by name (its folders and
-- the staff's line remote), the attributes the NPC scripts publish for the clients, and the CollectionService tag on
-- every NPC body. It owns the names only; each instance, attribute and tag is made by its own script (LifeSetup,
-- SeatPrompts, LifeBodies), which uses the same name. Plain data that requires nothing, so servers, clients and the
-- offline tests (studio/npc/tests/npcnames.luau) read it alike.
--   NpcNames.Inst.<i>  -- DalbitNpcs (the NPC scripts' folders: ServerScriptService's and ReplicatedStorage's),
--                      -- DalbitHouse (ReplicatedStorage's client Configuration and the Workspace's body folder),
--                      -- HostLine (the RemoteEvent in that Configuration the staff's lines fire on)
--   NpcNames.Attr.<a>  -- HostLine (the host's greeting on the DalbitHouse Configuration, a Kit.Npc.Client key),
--                      -- SitPromptName (ReplicatedStorage.DalbitNpcs' attribute naming the seats' prompt tag), and
--                      -- the VIP booths' hold values VipBoothClient reads off the same folder: VipHeldName (the
--                      -- booth Seat attribute true while held), VipPassName and StaffPassName (the Player attributes
--                      -- of a VIP holder and of staff), ReservedText (a held seat's prompt text)
--   NpcNames.Tag.Npc   -- the CollectionService tag on every NPC body (house, club crowd, street)
--   NpcNames.Module.<m> -- modules in ServerScriptService.DalbitNpcs that other systems find by name: Crowd (the crowd
--                       -- level's owner)
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcNames. Mirror of studio/npc/client/NpcNames.luau in the project
-- folder.

export type NpcNames = {
	Inst: {
		DalbitNpcs: string,
		DalbitHouse: string,
		HostLine: string,
	},
	Attr: {
		HostLine: string,
		SitPromptName: string,
		VipHeldName: string,
		VipPassName: string,
		StaffPassName: string,
		ReservedText: string,
	},
	Tag: {
		Npc: string,
	},
	Module: {
		Crowd: string,
	},
}

local NpcNames: NpcNames = table.freeze({
	Inst = table.freeze({
		DalbitNpcs = "DalbitNpcs",
		DalbitHouse = "DalbitHouse",
		HostLine = "HostLine",
	}),
	Attr = table.freeze({
		HostLine = "HostLine",
		SitPromptName = "SitPromptName",
		VipHeldName = "VipHeldName",
		VipPassName = "VipPassName",
		StaffPassName = "StaffPassName",
		ReservedText = "ReservedText",
	}),
	Tag = table.freeze({
		Npc = "DalbitNpc",
	}),
	Module = table.freeze({
		Crowd = "Crowd",
	}),
})

return NpcNames
