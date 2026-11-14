--!strict
-- The house world marker (design-system 5.17; the party HUD's YOUR TABLE marker, brief 29): a brass label with a glyph
-- before its words and the brass chevron under it pointing down, standing over a point or an Instance in the world. One
-- builder for every marker, so the party's and the sky car's (brief 69 item 9) look alike. PartyHud's marker is the
-- party's use; SkyCarMarker is the sky car's.
--   PartyMarker.show(scope, deps) -> Marker   a BillboardGui over `deps.adornee` in deps.gui, made once and added to `scope`
--       (its parts and its photo mode watch go when the scope is cleaned): MarkerWidth studs wide, the label MarkerHeight
--       tall (the chevron adds its share below), the brass frame and the chevron's line drawing at least RingWidth screen
--       px at any distance (PartyLook.weigh, on every change of the board's size); hidden while photo mode is on
--       deps.player      the LocalPlayer (its photo mode attribute is watched)
--       deps.gui         the ScreenGui-like parent the BillboardGui stands in (PlayerGui)
--       deps.adornee     the Attachment or BasePart the marker stands over
--       deps.words       the label's words
--       deps.icon        the HudIcons glyph before the words
--       deps.photo       the attribute name that is true while photo mode is on (Kit.PhotoMode.Attribute)
--   marker.setWords(words)   the label's words, changed in place
-- Types: Deps, Marker.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.PartyMarker. Mirror of studio/npc/client/PartyMarker.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)
local PartyLook = require("./PartyLook")
local PartyNames = require("./PartyNames")

export type Deps = {
	player: Player,
	gui: Instance,
	adornee: Instance,
	words: string,
	icon: string?, -- nil: the words alone
	photo: string,
}
export type Marker = { setWords: (words: string) -> () }

local D, P = Kit.Display, Kit.Party
local INST = PartyNames.Inst

local PartyMarker = {}

function PartyMarker.show(scope: Scope.Scope, deps: Deps): Marker
	local designH = D.ChipHeight
	local designW = designH * P.MarkerWidth / P.MarkerHeight
	local tallH = designH + P.ChevronHeight
	local board = scope:add(Instance.new("BillboardGui"))
	board.Name = INST.Marker
	board.Adornee = deps.adornee
	board.Size = UDim2.fromScale(P.MarkerWidth, P.MarkerHeight * tallH / designH)
	board.LightInfluence = 0
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	-- hidden while photo mode is on
	local function photo()
		board.Enabled = deps.player:GetAttribute(deps.photo) ~= true
	end
	photo()
	scope:add(deps.player:GetAttributeChangedSignal(deps.photo):Connect(photo))
	board.Parent = deps.gui
	local holder = Instance.new("Frame")
	holder.Name = INST.Canvas
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(designW, tallH)
	holder.Parent = board
	local label = PartyLook.brassLabel(holder, deps.words, deps.icon, designH)
	local chevron = PartyLook.chevron(holder, D.LabelFrame)
	chevron.root.AnchorPoint = Vector2.new(0.5, 0)
	chevron.root.Position = UDim2.new(0.5, 0, 0, designH)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function fit()
		local now = board.AbsoluteSize.X / designW
		if now == scale.Scale then
			return
		end
		scale.Scale = now
		PartyLook.weigh(label, chevron, now)
	end
	scope:add(board:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	fit()
	return {
		setWords = function(words: string)
			HudText.text(label.text, words)
			label.text.Size =
				UDim2.new(0, math.ceil(HudText.width(words, HudText.Size.Chip, nil, HudText.Face.World)), 1, 0)
		end,
	}
end

return table.freeze(PartyMarker)
