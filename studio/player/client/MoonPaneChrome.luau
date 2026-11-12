--!strict
-- The MOON item pane's preview overlay (brief 61 items 170, 179 and 188; the item states of the approved boards Shop,
-- PhoneItem and Tablet): what stands on the item's preview frame (MoonItemPane's preview slot), each a house component
-- on the preview's Overlay layer (MoonPreviewRules.Layer), so the item never draws over a control:
--   - the views' track (HudTracks, through MoonLook.track) at the preview's foot, TrackPadding in, laid out by
--     MoonItemPaneRules.views for the preview's width (across, tighter, or stacked: never cut at the preview's edge),
--     and made anew when the preview's width calls for another layout; each fit hands the band it takes at the
--     preview's foot (MoonItemPaneRules.views' `clear`) to opts.onClear, so the item's scene is framed above it;
--   - a gift's GIFT FROM Tag (HudChips.tag) at its top left.
-- Sizes are Kit.Display's and Kit.MoonPanel's by name (draw.D, draw.V); the preview's width in reference px is its
-- AbsoluteSize over the panel's scale (draw.state.p).
--   MoonPaneChrome.overlay(look, draw, frame, opts) -> Overlay   on the preview `frame`: the views' track when there is
--       more than one view (opts.labels; opts.onView(index) on a pick; opts.onClear(px) with the band the track takes at
--       the preview's foot, px in the preview's own units, on each fit), unless opts.extras (STORE's own track stands
--       there: MoonPaneExtras.top); the tag (opts.tag, the sender's name kept as typed). overlay.track
--       (HudTracks.Track?) is the track shown now; overlay.held the frame's connection that refits it (the frame's
--       Destroy ends it too)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneChrome. Mirror of studio/player/client/MoonPaneChrome.luau in
-- the project folder.
local HudChips = require("./HudChips")
local HudNames = require("./HudNames")
local HudTracks = require("./HudTracks")
local MoonItemPaneRules = require("./MoonItemPaneRules")
local MoonLook = require("./MoonLook")
local MoonPreviewRules = require("./MoonPreviewRules")
local MoonTabFit = require("./MoonTabFit")

export type OverlayOptions = {
	labels: { string },
	onView: (index: number) -> (),
	onClear: (px: number) -> (),
	extras: boolean,
	tag: string?,
}
export type Overlay = { track: HudTracks.Track?, held: { RBXScriptConnection } }

local TOP_LEFT = Vector2.new(0, 0)
local OVER = MoonPreviewRules.Layer.Overlay
local SIZE = "AbsoluteSize"

local MoonPaneChrome = {}

-- `inst` at a corner of the preview, `inset` px in from both its edges
local function corner(inst: GuiObject, at: Vector2, inset: number)
	inst.AnchorPoint = at
	inst.Position = UDim2.new(at.X, if at.X == 0 then inset else -inset, at.Y, if at.Y == 0 then inset else -inset)
end

-- the views' track for the preview's width now, made anew when its layout changes
local function views(look: MoonLook.Look, draw: MoonLook.Draw, frame: Frame, opts: OverlayOptions, out: Overlay)
	local D, V = draw.D, draw.V
	local measure = MoonTabFit.measure(D)
	local texts: { number } = {}
	for i, label in opts.labels do
		texts[i] = measure(label, HudNames.Tier.Heading)
	end
	local shown: MoonItemPaneRules.Views? = nil
	local function fit()
		local p = if draw.state.p > 0 then draw.state.p else 1
		local w, h = frame.AbsoluteSize.X / p, frame.AbsoluteSize.Y / p
		if w <= 0 then
			return -- not laid out yet: the size's change fits it
		end
		local f = MoonItemPaneRules.views(w, h, texts, D, V)
		opts.onClear(f.clear)
		if shown ~= nil and shown.padX == f.padX and shown.vertical == f.vertical then
			return
		end
		shown = f
		local old = out.track
		local selected = if old ~= nil and old.selected ~= nil then old.selected else 1
		if old ~= nil then
			old.root:Destroy()
		end
		local track = look.track(frame, opts.labels, {
			selected = selected,
			onSelect = opts.onView,
			padX = f.padX,
			vertical = f.vertical,
		})
		track.root.ZIndex = OVER
		track.root.AnchorPoint = Vector2.new(0, 1)
		track.root.Position = UDim2.new(0, f.box.x, 1, -D.TrackPadding)
		if f.vertical then
			track.root.Size = UDim2.fromOffset(f.box.width, f.box.height)
		end
		out.track = track
	end
	table.insert(out.held, frame:GetPropertyChangedSignal(SIZE):Connect(fit))
	fit()
end

function MoonPaneChrome.overlay(look: MoonLook.Look, draw: MoonLook.Draw, frame: Frame, opts: OverlayOptions): Overlay
	local out: Overlay = { track = nil, held = {} }
	if #opts.labels > 1 and not opts.extras then
		views(look, draw, frame, opts, out)
	end
	local tag = opts.tag
	if tag ~= nil then
		local made = HudChips.tag(frame, tag, { keep = look.nameKeep })
		made.root.ZIndex = OVER
		corner(made.root, TOP_LEFT, draw.D.RowGap)
	end
	return out
end

return table.freeze(MoonPaneChrome)
