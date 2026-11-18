--!strict
-- ToolAnim: which gesture and sound a food or drink tool's use plays on the player's own screen, and for how long a
-- second press is ignored (brief 37 answers 5, 25, 28, 33, 54, 82, 84). Pure Luau with no Roblox API: Kit's names and
-- times are passed in, so the offline tests (tests/tool_anim.luau) drive it. ToolAnimPlayer plays what it picks.
--   A use (useFor): a sip from a glass or a cup, a swig from a soju or beer bottle (the game's Swig, answers 5, 148), a
-- grimace for a burnt piece (answer 28), a bite for any other food. The toast is a use too (Toast). At a toast's cue a
-- player raises with the Toast use (ToastRaise, ToastRaiseL LEFT-HANDED) when the cue carries the house toast's gesture
-- or none (raisesOwn); a cue with a gesture of its own (a visit's, the tower's) plays that one as sent. NPCs play the
-- cue's on the server.
--   The animation (animKey): Kit.Food.Tools.UseAnims' Kit.Npc.Anim key for the use; LEFT-HANDED takes the use's Left key
-- where one is named (answer 82), else the right-handed one.
--   The pace (window): a press is ignored until the gesture ends, or the server's gap for that act if that is longer
-- (Kit.Food.Eat.Gaps), so one bite, sip or swig lands per gesture (answer 25).
--   The sounds (answers 33, 54): a bite's or a sip's own (soundFor; a swig's is the sip's; none for the toast); a put back
-- or a pick-up clinks for a drink (a glass, a cup, a bottle) and taps for food (placeSound); a switch plays nothing.
--
--   ToolAnim.USE                              the uses by name: Bite, Sip, Grimace, Swig, Toast
--   ToolAnim.useFor(kind, burnt) -> Use        kind a Hand.ITEM tool kind
--   ToolAnim.animKey(use, left, anims) -> string?   anims: Kit.Food.Tools.UseAnims
--   ToolAnim.clipKey(key, left, clips) -> string   a clip played by key (a Kit.Food.Eat.React.Clips Key): its Left key
--       when `left` and the clips name one for that Key, else the key as given (clips: Kit.Food.Eat.React.Clips)
--   ToolAnim.gapFor(use, gaps) -> number       gaps: Kit.Food.Eat.Gaps (bite, sip)
--   ToolAnim.window(length, gap) -> number     seconds a press stays ignored: the gesture's length or the gap, longer
--   ToolAnim.soundFor(use, sounds) -> string?  sounds: Kit.Food.Tools.Sounds (Bite, Sip, Clink, Tap)
--   ToolAnim.placeSound(kind, sounds) -> string
--   ToolAnim.raisesOwn(cueAnim, houseAnim) -> boolean   cueAnim: the ToastCue's anim id (nil: none); houseAnim: the house
--                                              toast's (Kit.Npc.Anim of Kit.Food.Eat.Anims.toast)
-- Types: Use, Anims, Clips, Sounds, Gaps.
-- ModuleScript at ReplicatedStorage.DalbitFood.ToolAnim. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ToolAnim.luau.

local Hand = require("./Hand")
local HandTarget = require("./HandTarget")
local ToolRules = require("./ToolRules")

local ToolAnim = {}

export type Use = "Bite" | "Sip" | "Grimace" | "Swig" | "Toast"

-- Kit.Food.Tools.UseAnims: Kit.Npc.Anim keys by use, and the LEFT-HANDED ones where uploaded
export type Anims = {
	Bite: string,
	Sip: string,
	Grimace: string,
	Swig: string,
	SwigLeft: string?,
	Toast: string,
	ToastLeft: string?,
}
export type Clips = { [string]: { Key: string, Left: string } }
export type Sounds = { Bite: string, Sip: string, Clink: string, Tap: string }
export type Gaps = { bite: number, sip: number }

ToolAnim.USE = table.freeze({
	Bite = "Bite" :: Use,
	Sip = "Sip" :: Use,
	Grimace = "Grimace" :: Use,
	Swig = "Swig" :: Use,
	Toast = "Toast" :: Use,
})

local U = ToolAnim.USE

function ToolAnim.useFor(kind: string, burnt: boolean): Use
	if HandTarget.GLASSES[kind] == true then
		return U.Sip
	elseif ToolRules.isBottle(kind) then
		return U.Swig
	elseif burnt and kind == Hand.ITEM.Piece then
		return U.Grimace
	end
	return U.Bite
end

function ToolAnim.animKey(use: Use, left: boolean, anims: Anims): string?
	if use == U.Swig then
		return if left and anims.SwigLeft ~= nil then anims.SwigLeft else anims.Swig
	elseif use == U.Toast then
		return if left and anims.ToastLeft ~= nil then anims.ToastLeft else anims.Toast
	elseif use == U.Sip then
		return anims.Sip
	elseif use == U.Grimace then
		return anims.Grimace
	end
	return anims.Bite
end

function ToolAnim.clipKey(key: string, left: boolean, clips: Clips): string
	if left then
		for _, clip in clips do
			if clip.Key == key then
				return clip.Left
			end
		end
	end
	return key
end

function ToolAnim.gapFor(use: Use, gaps: Gaps): number
	return if use == U.Sip or use == U.Swig then gaps.sip else gaps.bite
end

function ToolAnim.window(length: number, gap: number): number
	return math.max(length, gap)
end

function ToolAnim.soundFor(use: Use, sounds: Sounds): string?
	if use == U.Toast then
		return nil
	end
	return if use == U.Sip or use == U.Swig then sounds.Sip else sounds.Bite
end

function ToolAnim.placeSound(kind: string, sounds: Sounds): string
	return if ToolRules.isDrink(kind) then sounds.Clink else sounds.Tap
end

function ToolAnim.raisesOwn(cueAnim: number?, houseAnim: number?): boolean
	return cueAnim == nil or cueAnim == houseAnim
end

return table.freeze(ToolAnim)
