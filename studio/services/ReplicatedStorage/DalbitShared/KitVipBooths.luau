--!strict
-- The two ECLIPSE VIP booths' hold (brief 61 item 32; script-only: no Build reads it). A booth with nobody seated in it
-- is held while at least one VIP holder (a Player whose VipAttribute is true) is in ECLIPSE (Kit.clubBox): its seats are
-- held in Claims as a player hold (NPC parties skip them), a non-VIP, non-staff player's press is refused and their
-- prompt reads Reserved. VIP holders and staff (Kit.Atmosphere.Staff.attribute) sit freely. The booths are the chunk
-- Models whose name starts with ChunkPrefix (Build names them ChunkPrefix .. Plan.VIP_BOOTH_X); their Seats are found
-- by their sit prompts (Kit.Seats.Name).
-- Kit sets Kit.VipBooths to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitVipBooths)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitVipBooths (studio/build/KitVipBooths.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitVipBooths. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitVipBooths.luau in the project folder.

return function()
	-- Kit.VipBooths's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.VipBooths = {
		VipAttribute = "Pass_Vip", -- true on a Player holding the VIP pass (the store core sets it)
		ChunkPrefix = "VipBooth_",
		HeldAttribute = "VipHeld", -- true on a booth Seat while its booth is held
		HoldKind = "Vip", -- the kind of the hold record the seats are claimed with (HostRules.hold)
		Reserved = "RESERVED", -- a held seat's prompt text for a player who may not sit there
	}
	return Kit.VipBooths
end
