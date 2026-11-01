--!strict
-- The emotes' names (Kit.Emotes; Emotes.server, EmoteWheel): every string the emote and dance scripts use as a name,
-- so none writes one as a literal. Pure Luau, no Roblox API.
--   EmoteNames.Config          -- Emotes.server's Configuration under ReplicatedStorage.DalbitPlayer
--   EmoteNames.Attr.<a>        -- its JSON attributes: List, Groups, DanceTabs (the rest are Kit.Emotes' own keys)
--   EmoteNames.Module.<m>      -- the player system's modules they require by name
--   EmoteNames.Character.<c>   -- a character's parts they find (Roblox's names; Humanoid is its class name too)
--   EmoteNames.Gui.<g>         -- the instances EmoteWheel makes
--   EmoteNames.Sticks.<v>      -- the Sticks remote's verbs besides the boolean toggle: Throw (then the aim, a Vector3)
-- A script finds this module by its own name (and a server script the folder it is in), written once in that script.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.EmoteNames. Mirror of studio/player/client/EmoteNames.luau in the
-- project folder.

local EmoteNames = table.freeze({
	Config = "Emotes",
	Attr = table.freeze({
		List = "List",
		Groups = "Groups",
		DanceTabs = "DanceTabs",
	}),
	Module = table.freeze({
		EmoteList = "EmoteList",
		DanceSession = "DanceSession",
		Wheel = "Wheel",
		EmotePages = "EmotePages",
		DancePlay = "DancePlay",
		EdgeSlot = "EdgeSlot",
		HudText = "HudText",
		ProfileState = "ProfileState",
	}),
	Character = table.freeze({
		Humanoid = "Humanoid",
		RootPart = "HumanoidRootPart",
		Animator = "Animator",
		Animate = "Animate",
		PlayerGui = "PlayerGui",
	}),
	Gui = table.freeze({
		Screen = "EmoteWheel",
		Sheet = "Sheet",
		Wheel = "Wheel",
		Hub = "Hub",
		Button = "Button",
	}),
	Sticks = table.freeze({
		Throw = "Throw",
	}),
})

return EmoteNames
