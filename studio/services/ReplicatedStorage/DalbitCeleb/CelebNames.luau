--!strict
-- The photocards' shared names (the living photocards, docs/DIRECTOR-HANDOFF.md "Next session's scope" answers 1-15):
-- the instances the card's paint, the server's portrait templates and the living card make or find by name, and the
-- attributes on a template. Plain data that requires nothing, so the server, the clients and the offline tests read it
-- alike. The folder these live in is Kit.Celeb.State.folder (ReplicatedStorage.DalbitCeleb), Kit's name.
--
--   CelebNames.Face.<f>   -- a card's two faces: Front, Back (the SurfaceGuis on the card Part, and LivingCard's sides);
--                         -- each is also its Enum.NormalId's name
--   CelebNames.Inst.<i>   -- Card (the card Part in CelebCard.model), Portraits (the folder of the stars' portrait
--                         -- templates in ReplicatedStorage.DalbitCeleb, each a Model named by its star id), Face (the
--                         -- living card's painted face Frame where it paints its own), View (the screen's
--                         -- ViewportFrame), World (its WorldModel), Camera, Shimmer (the glass shimmer over the screen),
--                         -- Animation (the portrait's Animation on the clone's Animator)
--   CelebNames.Node.<n>   -- the painted shapes the living card looks for: Screen (the front's glass screen, where the
--                         -- 3D portrait goes)
--   CelebNames.Attr.<a>   -- ClosedFace (on a template: the closed-eye face decal's texture for the blink, absent when
--                         -- the look has none)
--   CelebNames.Class.<c>  -- Roblox class names the cards find children by (FindFirstChildOfClass): Humanoid,
--                         -- Animator (the portrait's), Decal (its face), UIStroke (a painted ring)
--   CelebNames.Prop.<p>   -- Roblox property names the living card watches: AbsoluteSize (its holder's size)
--   CelebNames.AssetPrefix -- an asset id's content prefix (an Animation's AnimationId)
-- ModuleScript at ReplicatedStorage.DalbitCeleb.CelebNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/CelebNames.luau in the project folder.

export type Side = "Front" | "Back"

export type CelebNames = {
	Face: { Front: Side, Back: Side },
	Inst: {
		Card: string,
		Portraits: string,
		Face: string,
		View: string,
		World: string,
		Camera: string,
		Shimmer: string,
		Animation: string,
	},
	Node: { Screen: string },
	Attr: { ClosedFace: string },
	Class: { Humanoid: string, Animator: string, Decal: string, UIStroke: string },
	Prop: { AbsoluteSize: string },
	AssetPrefix: string,
}

local CelebNames: CelebNames = table.freeze({
	Face = table.freeze({ Front = "Front" :: Side, Back = "Back" :: Side }),
	Inst = table.freeze({
		Card = "Card",
		Portraits = "Portraits",
		Face = "LivingFace",
		View = "LivingView",
		World = "LivingWorld",
		Camera = "LivingCamera",
		Shimmer = "LivingShimmer",
		Animation = "Portrait",
	}),
	Node = table.freeze({ Screen = "Screen" }),
	Attr = table.freeze({ ClosedFace = "ClosedFace" }),
	Class = table.freeze({ Humanoid = "Humanoid", Animator = "Animator", Decal = "Decal", UIStroke = "UIStroke" }),
	Prop = table.freeze({ AbsoluteSize = "AbsoluteSize" }),
	AssetPrefix = "rbxassetid://",
})

return CelebNames
