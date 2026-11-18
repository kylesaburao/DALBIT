--!strict
-- Photo mode (phase 5q, README section 28; studio/player/client/PhotoCamera.client.luau): a free camera for shots. Key
-- or the PHOTO disc (Kit.Display.EdgeButtons' Photo, placed by ReplicatedStorage.DalbitPlayer.EdgeSlot) turns it on;
-- Key again, the overlay's EXIT, a death, a respawn or boarding a lift turns it off. While it is on, the core UI and
-- every ScreenGui but Keep's are hidden, the character stands still and the camera flies within Radius of the
-- character's root. ServerScriptService.DalbitPlayer.PhotoMode publishes this table on ReplicatedStorage.DalbitPlayer.
-- PhotoMode (a Configuration, one attribute per entry). The look is Kit.Display's.
-- Kit.PhotoMode's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.PhotoMode and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitPhotoMode)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitPhotoMode (studio/build/KitPhotoMode.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitPhotoMode. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitPhotoMode.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }

return function(Kit: Kit)
	Kit.PhotoMode = {
		Key = "P", -- the Enum.KeyCode that turns photo mode on and off: no script here and no Roblox
		-- default binds it
		Up = "E", -- held: fly straight up
		Down = "Q", -- held: fly straight down
		Slower = "Z", -- a press steps the speed down
		Faster = "X", -- a press steps it up
		PadUp = "ButtonR1", -- a gamepad's up and down; its left stick flies, its right stick looks
		PadDown = "ButtonL1",
		Radius = 40, -- studs: the camera stays within this of the character's root, read each frame
		Speed = 8, -- studs/s at the start: slow, half the walk, for framing a shot
		SpeedMin = 2,
		SpeedMax = 24,
		SpeedStep = 2, -- per press of Slower, Faster or the overlay's minus and plus
		FovMin = 20, -- degrees of vertical FieldOfView: a long lens ...
		FovMax = 90, -- ... to a wide one; photo mode starts at the camera's own, clamped into this range
		FovStep = 5, -- degrees per wheel notch or press of the overlay's minus and plus
		MouseLook = 0.25, -- degrees of turn per px of mouse drag, at a FieldOfView of LookFov
		TouchLook = 0.3, -- degrees per px of touch drag, at LookFov
		PadLook = 120, -- degrees per second at a full right stick, at LookFov
		LookFov = 70, -- the FieldOfView the look rates are for (Roblox's default camera's); a narrower view
		-- turns slower in proportion, so a long lens stays steady
		PadDeadzone = 0.15, -- a stick's travel under this share is rest
		PitchMax = 80, -- degrees above or below level the camera may look
		TapSlop = 10, -- px: a press on empty screen that moves less than this ...
		TapTime = 0.3, -- seconds: ... and ends within this is a tap, which shows or hides the overlay
		RenderAfter = 2, -- the camera is set at Enum.RenderPriority.Camera plus this: after the lift rumble and
		-- ECLIPSE's shake (both laid on at Camera + 1), so the photo camera holds still
		Attribute = "PhotoMode", -- true on the LocalPlayer (set locally) while photo mode is on; the dance HUD leaves its
		-- ScreenGui as photo mode set it
		Keep = "TeleportFade,TouchGui", -- ScreenGuis never hidden: the staff teleport's fade (clear but for a fade) and
		-- Roblox's touch controls, whose thumbstick flies the camera on a phone
		EdgeSelf = "Photo", -- this disc's name in Kit.Display.EdgeButtons
		ButtonText = "PHOTO", -- the edge disc's hover label
		ExitText = "EXIT",
		SpeedText = "SPEED",
		FovText = "FOV",
		ValueFormat = "%g", -- a group's value (the speed in studs/s, the FieldOfView in whole degrees)
		UpText = "UP",
		DownText = "DOWN",
		-- a hint's text (PhotoRules.hints): lines split at HintLine, units split at HintUnit (drawn with a vertical rule
		-- between), in a unit its key caps each between KeyOpen and KeyClose, then its words; a unit with no keys starts
		-- with its gesture word (full strength), and the rest of a unit is its action (Secondary)
		HintLine = "\n",
		HintUnit = "|",
		KeyOpen = "[",
		KeyClose = "]",
		-- the overlay (docs/ui-spec/moonlight-hud/docs/panels/15-photo.md), px at ReferenceHeight under the HUD scale
		-- (MinScale on a phone), on the spacing system's grid: one plate in the Solid plate role (Kit.Display.PlateSolid)
		-- ScreenMargin under the screen's top middle, SectionGap inside and between its rows: the controls row (EXIT in the
		-- cancel fill; SPEED and FOV, each a group on the track fill holding its label, a minus, its value (SpeedValueWidth
		-- or FovValueWidth wide) and a plus; vertical rules ControlRuleLength tall between them, SectionGap apart), a rule, then the hint's lines RowGap apart
		-- (units SectionGap apart with a rule between, a unit's parts RowGap apart). On touch, UP over DOWN (FlyKeyWidth
		-- wide, each with its key cap) on a plate at the bottom right, over the touch hint's plate. Controls are KeyHeight
		-- tall with their words at HudText's Control size; hints are at its Label size
		KeyHeight = 12 * Kit.Display.Unit, -- every control: Control text with room above and below (ChipHeight is for Chip
		-- text); a minus or plus button is square at it; a thumb's target at MinScale
		GroupPaddingX = Kit.Display.PanelPadding, -- a group's label in from its round left end, and EXIT's word from its
		-- sides
		ControlRuleLength = 8 * Kit.Display.Unit, -- the vertical rules between the controls row's groups
		SpeedValueWidth = 10 * Kit.Display.Unit, -- the SPEED group's value, its words centred: the narrower readout
		FovValueWidth = 14 * Kit.Display.Unit, -- the FOV group's value, its words centred
		FlyKeyWidth = 42 * Kit.Display.Unit, -- UP and DOWN: room for the word and its key cap at Control size
		-- the extras (brief 61 item 33): the FILTER row, the FRAME row and the STAMP chip in the top plate, each a Control tall
		-- row of chips with its label, for the PHOTO EXTRAS pass. PassAttribute is a player attribute the store sets true
		-- on the server for a holder (staff, StaffAttribute, count as holders); without it the rows are dimmed and a tap
		-- asks for the pass. The attribute PassRobuxName holds the pass's price (PhotoMode.server publishes it from
		-- Kit.Store when there is one; unset, no price shows); PriceFormat writes it.
		PassAttribute = "Pass_PhotoExtras",
		PassRobuxName = "PassRobux", -- the attribute PhotoMode.server publishes the price under
		PassText = "PHOTO EXTRAS",
		PassKey = "PhotoExtras", -- the pass's key in Kit.Store.Passes: the BuyRobux request's key
		PriceFormat = "R$ %d",
		FilterText = "FILTER",
		FrameText = "FRAME",
		StampText = "STAMP",
		LabelWidth = 22 * Kit.Display.Unit, -- the rows' labels, one width so their chips line up
		-- the filters, each a client-local ColorCorrectionEffect under the photographing client's camera (Lighting is
		-- frozen) with a BloomEffect only where Bloom* is set: Brightness, Contrast and Saturation as Roblox's effect takes
		-- them, Tint a Color3. Order places a look's chip in its row. Published as child Configurations of PhotoMode.
		Filters = {
			Film = {
				Chip = "FILM",
				Order = 1,
				Brightness = 0,
				Contrast = 0.12,
				Saturation = -0.15,
				Tint = Color3.fromRGB(255, 244, 228),
			},
			Noir = {
				Chip = "NOIR",
				Order = 2,
				Brightness = -0.02,
				Contrast = 0.3,
				Saturation = -1,
				Tint = Color3.fromRGB(255, 255, 255),
			},
			NeonNight = {
				Chip = "NEON NIGHT",
				Order = 3,
				Brightness = -0.05,
				Contrast = 0.18,
				Saturation = 0.4,
				Tint = Color3.fromRGB(214, 190, 255),
				BloomIntensity = 0.5,
				BloomSize = 28,
				BloomThreshold = 0.9,
			},
			WarmHanji = {
				Chip = "WARM HANJI",
				Order = 4,
				Brightness = 0.05,
				Contrast = -0.02,
				Saturation = -0.05,
				Tint = Color3.fromRGB(255, 236, 206),
			},
			CityCyan = {
				Chip = "CITY CYAN",
				Order = 5,
				Brightness = -0.02,
				Contrast = 0.1,
				Saturation = 0.1,
				Tint = Color3.fromRGB(190, 236, 255),
			},
			SoftGlow = {
				Chip = "SOFT GLOW",
				Order = 6,
				Brightness = 0.04,
				Contrast = -0.1,
				Saturation = 0.05,
				Tint = Color3.fromRGB(255, 246, 250),
				BloomIntensity = 0.6,
				BloomSize = 36,
				BloomThreshold = 0.7,
			},
		},
		-- the frames, screen overlays kept in the shot: Frames/UIStroke/UICorner, sized in shares of the screen (the
		-- Frame* values below), never images. Keys are PhotoNames.Frame's.
		Frames = {
			Photocard = { Chip = "PHOTOCARD", Order = 1 },
			Filmstrip = { Chip = "FILMSTRIP", Order = 2 },
			Instant = { Chip = "INSTANT", Order = 3 },
			BlackBorder = { Chip = "BLACK BORDER", Order = 4 },
		},
		FrameInk = Color3.fromRGB(8, 8, 10), -- a strip, a border: near black
		FramePaper = Color3.fromRGB(244, 240, 232), -- a card's edge, an instant print's border
		FrameCardInset = 0.035, -- PHOTOCARD: the card's outline in from each screen edge (a share of the height)
		FrameCardStroke = 3, -- its line, px at ReferenceHeight
		FrameCardRadius = 5 * Kit.Display.Unit, -- its corners, px at ReferenceHeight
		FrameStrip = 0.09, -- FILMSTRIP: each strip's height (a share of the height)
		FrameHoles = 20, -- the sprocket holes along each strip
		FrameHoleHeight = 0.4, -- a hole's height, a share of its strip
		FrameHoleWidth = 0.022, -- a hole's width (a share of the width)
		FrameHoleRadius = 0.25, -- a hole's corners, a share of its height
		FrameInstantSide = 0.04, -- INSTANT: the print's border at the sides and top (a share of the height) ...
		FrameInstantBottom = 0.16, -- ... and its deeper one below
		FrameBorder = 0.05, -- BLACK BORDER: the border on every side (a share of the height)
		-- the STAMP: the wordmark (the loading screen's, Kit.Loading's two lines) in a corner of the shot, at StampMargin
		-- from the edges, its lines StampGap apart, px at ReferenceHeight under the HUD scale
		StampMargin = 5 * Kit.Display.Unit,
		StampGap = Kit.Display.Unit,
		StampKoreanSize = "Title", -- the Korean line's HudText.Size
		StampLatinSize = "Label", -- the Latin line's
	}
end
