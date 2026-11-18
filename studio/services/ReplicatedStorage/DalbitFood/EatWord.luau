--!strict
-- The PERFECT word over an eater (brief 74 item 2): a world BillboardGui, a Fusion component, standing Lift studs over
-- the eater's head, its words in the house sign type (HudText's World face, as a SurfaceGui's text is) in capitals. It
-- is seen up to Distance studs away, the billboard's own MaxDistance. EatFxClient decides when it shows and for how
-- long; this only builds it and fades it.
--
--   EatWord.Word(scope, props) -> Word   the billboard, cleaned with scope, parented to props.head and hidden until
--       word:show(true). props: head (the eater's Head, which it stands over), text (Kit.Food.Eat.Word.Text), cfg
--       (Kit.Food.Eat.Word: Lift, Width, Height, Distance, Fade).
--   word.gui                  the BillboardGui
--   word:show(shown)          fades the words in or out over cfg.Fade seconds
-- Types: Props, Word.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatWord. Mirror of studio/services/ReplicatedStorage/DalbitFood/EatWord.luau.
local Fusion = require("../Packages/Fusion")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")

type Scope = HudProps.Scope
export type Cfg = { Lift: number, Width: number, Height: number, Distance: number, Fade: number }
export type Props = { head: BasePart, text: string, cfg: Cfg }
export type Word = { gui: BillboardGui, show: (self: Word, shown: boolean) -> () }

local EatWord = {}

local Children = Fusion.Children
local NAME = "PerfectWord"

function EatWord.Word(scope: Scope, props: Props): Word
	local cfg = props.cfg
	local label: TextLabel = HudText.new("TextLabel", nil, {
		text = props.text,
		role = HudText.Role.Primary,
		face = HudText.Face.World,
		scaled = true,
	})
	label.Size = UDim2.fromScale(1, 1)
	HudText.show(label, false)
	local gui = scope:New("BillboardGui")({
		Name = NAME,
		Adornee = props.head,
		Size = UDim2.fromOffset(cfg.Width, cfg.Height),
		StudsOffsetWorldSpace = Vector3.new(0, cfg.Lift, 0),
		MaxDistance = cfg.Distance,
		LightInfluence = 0,
		ResetOnSpawn = false,
		Active = false,
		Parent = props.head,
		[Children] = { label },
	}) :: BillboardGui
	local fade = TweenInfo.new(cfg.Fade)
	local word = {} :: Word
	word.gui = gui
	function word.show(_self: Word, shown: boolean)
		HudText.show(label, shown, fade)
	end
	return word
end

return table.freeze(EatWord)
