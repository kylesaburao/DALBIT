--!strict
-- The entrance hall booth's gear (brief 61 item 118; docs/detail-notes/61/cdj-booth.md): two players and a two-channel
-- mixer drawn at PlanScale times real size across the console and HeightScale times real height, from the units' real
-- sizes in millimetres. StudsPerMetre is the avatar's: Plan.AVATAR_H over the adult it stands for. Build/HallGearLayout
-- places the pieces and Build/HallGear builds them; a client (the booth's live screens) finds each part, model and
-- gui by Names. Every unit is a Model of its own (Names.Model) so a fingerprint covers one unit.
-- Kit sets Kit.HallGear to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitHallGear)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitHallGear (studio/build/KitHallGear.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitHallGear. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitHallGear.luau in the project folder.

return function()
	-- Kit.HallGear's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.HallGear = {
		AvatarMetres = 1.75, -- the adult the avatar's height stands for
		PlanScale = 2, -- plan size over real
		HeightScale = 1.4, -- height over real: low enough for the hall DJ's DjDecks hands loop
		-- real sizes, millimetres (the units' spec sheets, cdj-research.md): a player, a jog wheel and a two-channel mixer
		Mm = { PlayerW = 329, PlayerD = 453, PlayerH = 118, JogD = 206, MixerW = 254, MixerD = 458, MixerH = 108 },
		RowGap = 0.2, -- between a player and the mixer
		FootS = 0.06, -- a foot's side and height
		LipDepth = 0.3, -- the near edge's sloped lip: its run
		PlateInset = 0.04, -- the top plate in from the body's edges
		PlateT = 0.03, -- and proud of the body
		ScreenW = 1.25,
		ScreenH = 0.70,
		ScreenT = 0.03,
		ScreenLean = 25, -- degrees toward the DJ
		RiserH = 0.12, -- the screen's riser over the plate
		JogBaseT = 0.06,
		JogRimGrow = 0.02,
		JogRimT = 0.02,
		JogPlatterT = 0.04,
		JogCentreD = 0.62,
		JogCentreT = 0.02,
		CapD = 0.20,
		CapH = 0.04, -- a round transport cap; PadS a square loop pad's side
		PadS = 0.18,
		GridCols = 2,
		GridRows = 3,
		GridPitch = 0.24,
		TempoSlotW = 0.08,
		TempoSlotL = 1.1,
		TempoSlotT = 0.02,
		TempoCapW = 0.16,
		TempoCapL = 0.1,
		TempoCapH = 0.05,
		TempoTickW = 0.12,
		TempoTickL = 0.02,
		TempoTickT = 0.02,
		BrowseR = 0.10,
		BrowseH = 0.06,
		JackW = 0.2,
		JackD = 0.1,
		JackH = 0.12,
		JackIn = 0.5, -- a rear jack block; its centre in from the unit's middle
		CableT = 0.06,
		CableRun = 1.0, -- the cables' section; the mixer's mains cable's length behind it
		RiserD = 0.12, -- the screen's riser, front to back
		DisplayW = 1.0,
		DisplayH = 0.30,
		DisplayT = 0.03,
		DisplayLean = 20,
		Channels = 2,
		KnobR = 0.09,
		KnobH = 0.08,
		PointerW = 0.02,
		PointerL = 0.08,
		PointerT = 0.02,
		KnobCols = 2,
		KnobPitch = 0.36,
		FaderSlotW = 0.06,
		FaderSlotL = 0.7,
		FaderSlotT = 0.02,
		FaderCapW = 0.14,
		FaderCapL = 0.08,
		FaderCapH = 0.05,
		MeterW = 0.10,
		MeterL = 0.5,
		MeterT = 0.02,
		MeterPitch = 0.2, -- the two meters side by side in the middle
		CrossSlotL = 1.0,
		InlayT = 0.03, -- the brass house line on the mixer's lip
		-- a mixer knob's name from its cell: the far row left and right, then the near row
		KnobSlots = { "High", "Mid", "Low", "Filter" },
		-- the mixer's rows from its near edge, as shares of its depth
		Rows = { Cross = 0.19, Fader = 0.35, Cue = 0.55, KnobNear = 0.68, KnobFar = 0.78 },
		-- the headphones lying on the console beside the row
		PhonesGap = 1.0,
		BandL = 0.9,
		BandW = 0.12,
		BandT = 0.04,
		CupR = 0.28,
		CupH = 0.18,
		PhonesCableL = 0.8,
		-- the console volumes nothing here may enter: the DJ's standing space at Plan.DJ_SPOT, and the console's front out to
		-- Plan.DJ_FRONT (the line prompt and the walkway), each up to Plan.AVATAR_H
		StandHalf = 1.5,
		FrontHalf = 3,
		GuiPPS = 40,
		GuiLightInfluence = 0, -- the screens' pixels per stud; lit by themselves, never by the room
		Names = {
			Model = {
				PlayerA = "HallGearPlayerA",
				PlayerB = "HallGearPlayerB",
				Mixer = "HallGearMixer",
				Cables = "HallGearCables",
				Phones = "HallGearPhones",
			},
			Part = {
				Foot = "Foot",
				Body = "Body",
				Front = "Front",
				Lip = "Lip",
				Plate = "Plate",
				Riser = "Riser",
				Screen = "Screen",
				JogBase = "JogBase",
				JogRim = "JogRim",
				JogPlatter = "JogPlatter",
				JogCentre = "JogCentre",
				Load = "Load",
				Cue = "Cue",
				Play = "Play",
				Sync = "Sync",
				Loop4 = "Loop4",
				Loop8 = "Loop8",
				TempoSlot = "TempoSlot",
				TempoCap = "TempoCap",
				TempoTick = "TempoTick",
				Browse = "Browse",
				Jack = "Jack",
				Display = "Display",
				Knob = "Knob",
				Pointer = "Pointer",
				MixCue = "MixCue",
				FaderSlot = "FaderSlot",
				FaderCap = "FaderCap",
				Meter = "Meter",
				CrossSlot = "CrossSlot",
				CrossCap = "CrossCap",
				PhonesKnob = "PhonesKnob",
				PhonesPointer = "PhonesPointer",
				Inlay = "Inlay",
				Cable = "Cable",
				Mains = "Mains",
				Band = "Band",
				Cup = "Cup",
				PhonesCable = "PhonesCable",
			},
			-- the self-lit screens' SurfaceGuis, on the part named beside each
			Gui = {
				Screen = "PlayerScreen",
				Jog = "JogCentre",
				Plate = "TopPlate",
				Display = "MixerDisplay",
				Meter = "Meter",
			},
			Backing = "Backing", -- the black Frame filling each gui; a client draws over it
		},
	}
	return Kit.HallGear
end
