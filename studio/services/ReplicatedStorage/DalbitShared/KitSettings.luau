--!strict
-- Player settings (phase 5q, docs/prompts/18-qol.md item 1; README section 29): each player's volume for three sound
-- groups, reduce motion and left-handed (6b3-A). ServerScriptService.DalbitPlayer.Settings keeps them per player in the
-- DataStore Store (key KeyPrefix .. UserId, the value { v = Version, music, ambience, effects, reduceMotion,
-- leftHanded }: each name with its first
-- letter lower-cased) and carries them as the player attributes Client.Prefix .. name (Setting_Music and so on); a
-- client asks to change one through the RemoteEvent ReplicatedStorage.DalbitPlayer.<Client.Remote> (name, value).
-- ServerScriptService.DalbitPlayer.Sprint publishes Client as the attributes of ReplicatedStorage.DalbitPlayer.Config.
-- Settings, and the Mixer's groups by asset as its child Groups. Read on each client by the panel
-- (ReplicatedStorage.DalbitPlayer.Settings), the Mixer beside it, LiftClient, ClubShake and ClubRig.
-- Kit.Settings's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.Settings and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitSettings)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitSettings (studio/build/KitSettings.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitSettings. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }

return function(Kit: Kit)
	Kit.Settings = {
		Store = "DalbitSettings",
		KeyPrefix = "u",
		Version = 1, -- the stored table's v: this format
		LoadTries = 2, -- a load's tries: the first and one retry
		LoadRetry = 2, -- seconds before the retry: a DataStore hiccup has usually passed, and the player has the
		-- defaults only that much longer
		SaveDelay = 10, -- seconds after a player's last change before it is saved: a drag's changes make one write,
		-- clear of the DataStore's limit of one write to a key each 6 s
		-- each setting's default: a number is a group's volume (Client.Min..Client.Max, its faders' Volume on the client),
		-- a boolean a switch; a new player hears every group as built and sees every motion
		Defaults = { Music = 1, Ambience = 1, Effects = 1, ReduceMotion = false, LeftHanded = false },
		Sliders = { "Music", "Ambience", "Effects" }, -- the panel's sliders in order, each also its sound group's name
		-- its switches, under the sliders (LeftHanded: the hand reaches with the left arm, Kit.Food.Hand)
		Toggles = { "ReduceMotion", "LeftHanded" },
		-- a setting's label where its name's words in capitals are not its words (SettingsRules.labelOf)
		Labels = { LeftHanded = "LEFT-HANDED" },
		-- the flashing-lights notice (brief 46 item 61; FlashNotice): shown on a player's first entry to each show venue,
		-- its own hidden flag in this store for each venue (Client.Flags: stored and carried as a setting, no panel row)
		FlashNotice = {
			Words = "Flashing lights: REDUCE MOTION in Settings", -- in its own case: the toast keeps it
			TightWords = "Flashing lights: REDUCE MOTION", -- where Words' pill exceeds its row (FlashNoticeRules.pick)
			Seconds = 7, -- its time on screen: a warning and a pointer to a setting, read once, longer than a points toast
			SeenPrefix = "FlashSeen_", -- a venue's flag: SeenPrefix .. its Kit.ShowVenues id
			Seen = {}, -- a venue's id -> its flag's name, filled below
		},
		Client = {
			Prefix = "Setting_", -- a setting's player attribute: Prefix .. its name
			Remote = "SettingsChange", -- the RemoteEvent under ReplicatedStorage.DalbitPlayer
			Min = 0, -- a volume's range: silent
			Max = 1, -- up to the group as built (the mix's own levels)
			Step = 0.05, -- a volume's step: twenty steps, fine enough to set by ear and landing on round
			-- percentages
			ChangeGap = 0.25, -- seconds between a player's applied changes at least: the server holds a faster
			-- one and applies the latest at the gap's end, and the panel sends no faster, so a
			-- drag reaches the server in a few steps and always ends on its last value
			Title = "Settings", -- the panel's heading and the disc's hover label (in capitals, as every screen word)
			ReadoutFormat = "%d%%", -- a slider's readout from its whole percent (SettingsRules.readout): "80%"
			-- the gear disc's name in Kit.Display.EdgeButtons, which places it among the right-edge discs (EdgeSlot)
			EdgeSelf = "Settings",
			-- the panel (docs/ui-spec/moonlight-hud/docs/panels/03-settings.md): PanelWidth of glass, PanelPadding inside,
			-- SectionGap between the heading, each slider (HudInputs.slider: its label and readout over the rail), the
			-- rule and each switch row (its label at the left, HudInputs.switch at the right)
			PanelWidth = 60 * Kit.Display.Unit, -- a slider's comfortable throw on a phone
			-- the groups (the Mixer): a player tagged MusicTag (the zone playlists, Kit.Sound.Sync) or playing a
			-- playlist's track is MusicGroup; one in a character or an NPC (a model with a Humanoid: the footsteps) is
			-- CharacterGroup; one playing an asset in Groups is that group; anything else is DefaultGroup
			MusicTag = Kit.Sound.Sync.tag,
			MusicTailTag = Kit.Sound.Sync.tailTag, -- a crossfade's tail (MusicFade): music too, and no playlist player
			MusicGroup = "Music",
			CharacterGroup = "Effects",
			DefaultGroup = "Ambience",
			LegacyGroup = "Effects", -- the local SoundGroup of every legacy Sound (the classic character sounds)
		},
	}
	do
		local S, C = Kit.Settings, Kit.Settings.Client
		for name, value in S.Defaults do
			C["Default_" .. name] = value
		end
		C.Sliders = table.concat(S.Sliders, ",")
		C.Toggles = table.concat(S.Toggles, ",")
		local notice, flags = S.FlashNotice, {}
		for id in Kit.ShowVenues do
			notice.Seen[id] = notice.SeenPrefix .. id
			table.insert(flags, notice.Seen[id])
		end
		table.sort(flags)
		C.Flags = table.concat(flags, ",")
		for name, label in S.Labels do
			C["Label_" .. name] = label
		end
		-- the house spacing system (Kit.Display): every HUD sits on one grid and scales by the viewport's height
		-- together; it fades and draws in order as the dance HUD
		Kit.displaySpacing(C)
		C.FadeTime, C.DisplayOrder = Kit.ClubLife.Client.FadeTime, Kit.House.HudDisplayOrder
		-- the assets each group plays by name (the rest are DefaultGroup): the playlists' tracks are Music; Effects are the
		-- grills' sizzle, the kitchen's bustle, the lobby's lift ding, the doors, and the cars' hum and chime. There are no
		-- UI sounds.
		local D = Kit.Sound.Doors
		S.Groups = { [C.MusicGroup] = {}, Effects = {} }
		local music = S.Groups[C.MusicGroup]
		for _, list in Kit.Sound.Playlists do
			table.move(list, 1, #list, #music + 1, music)
		end
		for _, list in
			{
				Kit.Sound.Sizzle.loops,
				Kit.Sound.Zones.Kitchen.sounds,
				Kit.Sound.Zones.Lift.sounds,
				{ D.Flush.open, D.Flush.close, D.Bookcase.open, D.Bookcase.close, Kit.Lifts.Hum, Kit.Lifts.Chime },
				{ "HypeCheer" },
			}
		do
			table.move(list, 1, #list, #S.Groups.Effects + 1, S.Groups.Effects)
		end
		for group, keys in S.Groups do
			assert(table.find(S.Sliders, group), "Kit.Settings.Groups." .. group .. ": not a slider")
			for _, key in keys do
				assert(Kit.Sound.Assets[key], "Kit.Settings.Groups." .. group .. ": no asset " .. key)
			end
		end
		assert(
			table.find(string.split(Kit.Display.EdgeButtons, ","), C.EdgeSelf),
			"Kit.Settings.Client: no edge disc " .. C.EdgeSelf
		)
		for _, name in { C.MusicGroup, C.CharacterGroup, C.DefaultGroup, C.LegacyGroup } do
			assert(table.find(S.Sliders, name), "Kit.Settings.Client: " .. name .. " is not a slider")
		end
	end
end
