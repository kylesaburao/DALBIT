--!strict
-- The food models' tableware and devices (FoodModels' split, brief 31 6b3-F): the walnut tray, the table tablet and its
-- note, the gift card. FoodModels re-exports every function here.
--
--   FoodDevices.tray(parent, x, y, z, yaw, opts?)     the walnut tray with its brass edge and corners; opts.seed
--   FoodDevices.tablet(parent, x, y, z, yaw)          the table tablet; .tablet (the slab), .screen for a SurfaceGui
--   FoodDevices.note(screen, name?, parent?) -> SurfaceGui   the tablet's note on its screen (with parent, a client's
--                                                     own, adorned); FoodDevices.setNote(note, lines?)
--   FoodDevices.giftCard(parent, x, y, z, yaw, name, heading?)  a folded paper tent card reading FROM (or `heading`) over <NAME> on both faces
--   FoodDevices.tabletStand(parent, x, y, z, yaw)     the tablet's brass stand where there's no grill table; .z its top
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodDevices. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodDevices.luau in the project folder.
local TextService = game:GetService("TextService")

local K = require("./FoodModelKit")

local Kit = K.Kit
local S = K.state
local PART = K.PART
local props, newModel, seal, rot, disc, block, boxIn, with, fin =
	K.props, K.newModel, K.seal, K.rot, K.disc, K.block, K.boxIn, K.with, K.fin

local FoodDevices = {}

-- ----------------------------------------------------------------------------------------- the walnut tray
-- The walnut tray: inlaid planks with grain lines, a raised border capped in brass with a hand-bar on each short end
-- and a brass corner piece (two arms and a rivet) on each corner.
function FoodDevices.tray(parent: Instance, x: number, y: number, z: number, yaw: number, opts: any?): any
	local D = S.D
	local v = S.V.Tray
	local m = newModel(parent, "Tray", x, y, z, yaw)
	local rng = Random.new(if opts ~= nil and opts.seed ~= nil then opts.seed else 1)
	local wal, brass = fin("Walnut"), fin("Brass")
	local zb = block(m, "Board", x, y, z, v.L, v.W, v.T, yaw, wal)
	-- inlay strips along the board, each a shade off the board
	local inner = v.W - 2 * v.Border
	local pw = inner / v.Planks
	for i = 1, v.Planks do
		local step = (i % 2 == 0 and 1 or -1) * v.PlankStep
		local ox, oy = rot(0, (i - (v.Planks + 1) / 2) * pw, yaw)
		block(
			m,
			"Plank",
			x + ox,
			y + oy,
			zb,
			v.L - 2 * v.Border,
			pw - D.SEAM_W,
			D.COPLANAR_SET,
			yaw,
			with(wal, Kit.tone(wal[2], step))
		)
	end
	-- grain lines along the board, darker than it, lying on the planks
	local g = v.Grain
	for _ = 1, g.Count do
		local len = g.L[1] + rng:NextNumber() * (g.L[2] - g.L[1])
		local dx = (rng:NextNumber() - 0.5) * (v.L - 2 * v.Border - len)
		local dy = (rng:NextNumber() - 0.5) * (inner - g.W)
		local ox, oy = rot(dx, dy, yaw)
		block(
			m,
			"Grain",
			x + ox,
			y + oy,
			zb + D.COPLANAR_SET,
			len,
			g.W,
			D.COPLANAR_SET,
			yaw,
			with(wal, Kit.tone(wal[2], g.Step))
		)
	end
	-- the border: the long strips run the full length, the short ones between them
	local zbt = zb + v.BorderH
	local c = v.Corner
	for _, s in { -1, 1 } do
		local ax, ay = rot(0, s * (v.W / 2 - v.Border / 2), yaw)
		block(m, "BorderLong", x + ax, y + ay, zb, v.L, v.Border, v.BorderH, yaw, wal)
		block(m, "EdgeLong", x + ax, y + ay, zbt, v.L, v.Border, v.Brass, yaw, brass)
		local bx, by = rot(s * (v.L / 2 - v.Border / 2), 0, yaw)
		block(m, "BorderShort", x + bx, y + by, zb, v.Border, v.W - 2 * v.Border, v.BorderH, yaw, wal)
		block(m, "EdgeShort", x + bx, y + by, zbt, v.Border, v.W - 2 * v.Border, v.Brass, yaw, brass)
		-- a brass hand-bar on each short end, across the border
		block(m, "Handle", x + bx, y + by, zbt + v.Brass, v.HandleW, v.HandleL, v.Brass, yaw, brass)
		-- the corner pieces: one arm along the long edge, one along the short edge up to its inner face, a rivet at the corner
		for _, t in { -1, 1 } do
			local zc = zbt + v.Brass
			local ex, ey = rot(s * (v.L / 2 - c.Leg / 2), t * (v.W / 2 - v.Border / 2), yaw)
			block(m, "CornerLong", x + ex, y + ey, zc, c.Leg, c.W, v.Brass, yaw, brass)
			local armLen = c.Leg - v.Border / 2 - c.W / 2
			local fx, fy = rot(s * (v.L / 2 - v.Border / 2), t * (v.W / 2 - v.Border / 2 - c.W / 2 - armLen / 2), yaw)
			block(m, "CornerShort", x + fx, y + fy, zc, c.W, armLen, v.Brass, yaw, brass)
			local rx, ry = rot(s * (v.L / 2 - v.Border / 2), t * (v.W / 2 - v.Border / 2), yaw)
			disc(m, "CornerRivet", x + rx, y + ry, zc + v.Brass, c.Rivet, v.Brass, brass)
		end
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zb }
end

-- ----------------------------------------------------------------------------------------- the table tablet
-- The table's order tablet (decision 39): a slim slab of the house UI kit's black glass leaning back on a small brass
-- stand (a foot plate, a lip under its lower edge and a strut behind), with a faint lit screen and three faint menu
-- rows set in its face. .screen is the lit part, where a SurfaceGui goes. It faces local -y (the diner's side). The
-- Model streams Atomic, so a client gets its Screen part with it (TabletScreenClient draws there).
function FoodDevices.tablet(parent: Instance, x: number, y: number, z: number, yaw: number): any
	local v = S.V.Tablet
	local m = newModel(parent, "Tablet", x, y, z, yaw)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- before its parts: they stream with it from the first
	local brass = S.P.Brass
	local frame = K.frame(x, y, z, yaw)
	local f = v.Foot
	boxIn(m, "TabletFoot", frame, 0, 0, f.T / 2, f.W, f.D, f.T, 0, brass)
	local alpha = math.rad(v.Tilt)
	local ly0 = -f.D / 2 + v.Lip.T * 2 -- the slab's lower edge, set back from the foot's front
	local zLow = f.T + v.Lip.H / 2
	boxIn(m, "TabletLip", frame, 0, ly0 - v.Lip.T / 2, f.T + v.Lip.H / 2, v.W * v.Lip.Share, v.Lip.T, v.Lip.H, 0, brass)
	-- the slab: its lower edge on the lip, leaning back by Tilt from lying flat
	local slabCF = frame
		* CFrame.new(0, zLow + v.D / 2 * math.sin(alpha), -(ly0 + v.D / 2 * math.cos(alpha)))
		* CFrame.Angles(alpha, 0, 0)
	local slab = Kit.boxAt(m, "Tablet", 0, 0, 0, v.W, v.D, v.T, 0, fin("TabletGlass"), props())
	slab.CFrame = slabCF
	-- the strut: from the foot's back to the slab's back, two thirds up it (local -Z runs up the slab)
	local back = frame:PointToObjectSpace((slabCF * CFrame.new(0, -v.T / 2, v.D / 2 - v.D * v.StrutAt)).Position)
	local function atPlan(lx: number, ly: number): (number, number)
		local ox, oy = rot(lx, ly, yaw)
		return x + ox, y + oy
	end
	local x0, y0 = atPlan(0, f.D / 2 - v.Strut / 2)
	local x1, y1 = atPlan(back.X, -back.Z)
	Kit.segment(m, "TabletStrut", x0, y0, z + f.T, x1, y1, z + back.Y, v.Strut, brass, props())
	-- the lit screen and its rows
	local sw, sd = v.W - 2 * v.Bezel, v.D - 2 * v.Bezel
	local screen = Kit.boxAt(m, PART.Screen, 0, 0, 0, sw, sd, v.GlowT, 0, fin("Glow"), props())
	screen.CFrame = slabCF * CFrame.new(0, (v.T + v.GlowT) / 2, 0)
	for i = 1, v.Rows do
		local row = Kit.boxAt(
			m,
			PART.ScreenRow,
			0,
			0,
			0,
			sw * v.RowW[i],
			v.RowH,
			v.GlowT,
			0,
			fin("Glow"),
			props({ Transparency = v.RowTransparency })
		)
		row.CFrame = slabCF * CFrame.new(0, (v.T + v.GlowT) / 2 + v.GlowT, -sd / 2 + v.RowGap * i)
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = zLow + v.D * math.sin(alpha), tablet = slab, screen = screen }
end

-- The tablet's brass stand (brief 22 item 44: the ordering device where there's no grill table): a round foot plate, a
-- short post and a top plate the tablet's own foot stands on. Returns .z, the top plate's top, where FoodDevices.tablet
-- goes (its foot centred, turned as its diners face).
function FoodDevices.tabletStand(parent: Instance, x: number, y: number, z: number, yaw: number): any
	local v = S.V.TabletStand
	local brass = S.P.Brass
	local m = newModel(parent, "TabletStand", x, y, z, yaw)
	local zb = disc(m, "StandFoot", x, y, z, v.BaseR, v.BaseT, brass)
	local zp = disc(m, "StandPost", x, y, zb, v.PostR, v.PostH, brass)
	local zt = block(m, "StandTop", x, y, zp, v.TopW, v.TopD, v.TopT, yaw, brass)
	seal(m, x, y, z, yaw)
	return { model = m, z = zt }
end

-- The tablet's note (Kit.Food.Models.TabletNote): a SurfaceGui on the tablet's screen part (its Top face, the lit face)
-- with a label for each of Lines lines, one row each in the house sign type at Line high (no scaling), Row tall, Gap
-- apart, Margin in from the screen's edges; off until FoodDevices.setNote gives it lines. Returns the SurfaceGui.
-- With `parent` (a client's PlayerGui: the tablet's screen, Kit.Food.Tablet) it is that client's alone, named `name`,
-- shown on the screen through its Adornee; without, it is the screen part's child, seen by everyone.
function FoodDevices.note(screen: BasePart, name: string?, parent: Instance?): SurfaceGui
	local D = S.D
	local v = S.V.TabletNote
	local gui = Instance.new("SurfaceGui")
	gui.Name = if name ~= nil then name else v.Name
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = v.Pps
	gui.Enabled = false
	for i = 1, v.Lines do
		local line = Instance.new("TextLabel")
		line.Name = v.Name .. i
		line.BackgroundTransparency = 1
		line.Font = D.SIGN_FONT
		line.TextColor3 = v.Color
		line.TextScaled = false
		line.TextWrapped = false
		line.TextTruncate = Enum.TextTruncate.AtEnd
		line.TextSize = v.Line * v.Pps
		line.TextXAlignment = Enum.TextXAlignment.Center
		line.AnchorPoint = Vector2.new(0.5, 0)
		line.Size = UDim2.new(1, -2 * v.Margin * v.Pps, 0, v.Row * v.Pps)
		line.Parent = gui
	end
	if parent ~= nil then
		gui.Adornee = screen
		gui.ResetOnSpawn = false
		gui.Parent = parent
	else
		gui.Parent = screen
	end
	return gui
end

-- Shows `lines` (at most TabletNote.Lines) on the note, the block centred on the screen's height, and hides the screen's
-- faint menu rows under it (brief 22 item 39: no text over them); nil turns it off and brings the rows back.
function FoodDevices.setNote(gui: SurfaceGui, lines: { string }?)
	local V = S.V
	local v = V.TabletNote
	local n = if lines ~= nil then #lines else 0
	local span = n * v.Row + math.max(0, n - 1) * v.Gap
	for i = 1, v.Lines do
		local line = gui:FindFirstChild(v.Name .. i) :: TextLabel
		line.Visible = i <= n
		line.Text = if lines ~= nil and i <= n then lines[i] else ""
		line.Position = UDim2.new(0.5, 0, 0.5, (-span / 2 + (i - 1) * (v.Row + v.Gap)) * v.Pps)
	end
	gui.Enabled = n > 0
	local adornee: Instance? = gui.Adornee
	local screen: Instance? = if adornee ~= nil then adornee else gui.Parent
	local tablet: Instance? = if screen ~= nil then screen.Parent else nil
	local rows: { Instance } = if tablet ~= nil then tablet:GetChildren() else {}
	for _, row in rows do
		if row.Name == PART.ScreenRow and row:IsA("BasePart") then
			row.Transparency = if n > 0 then 1 else V.Tablet.RowTransparency
		end
	end
end

-- ----------------------------------------------------------------------------------------- the gift card
-- A folded paper tent card (6c-design 28): two cream panels meeting at a fold Base apart at their feet, each foot edged
-- in a brass strip, FROM over <NAME> in dark lettering (a SurfaceGui, the house sign type as the table numbers') on each
-- panel's outer face so a diner on either side reads it. Its local +x is the way its front faces; yaw turns it.
function FoodDevices.giftCard(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	name: string,
	heading: string?
): any
	local D = S.D
	local v = S.V.GiftCard
	local m = newModel(parent, "GiftCard", x, y, z, yaw)
	local paper, brass = with(v.Paper), with(v.Brass)
	local frame = K.frame(x, y, z, yaw)
	local half = v.Base / 2
	local len = math.sqrt(v.H * v.H + half * half) -- a panel's slope length
	local lean = math.atan2(half, v.H) -- how far a panel tips off vertical
	-- FROM over the name, each one row Row tall, Gap apart, the block centred on the face; the name at Text high, or
	-- smaller when too wide for the face less its margins
	local text = string.upper(name)
	local top = if heading ~= nil then string.upper(heading) else v.From
	local full, room = v.Text * v.Pps, (v.W - 2 * v.Margin) * v.Pps
	local function sizeFor(words: string): number
		local wide = TextService:GetTextSize(words, full, D.SIGN_FONT, Vector2.new(math.huge, full)).X
		return if wide > room then full * room / wide else full
	end
	local nameSize, topSize = sizeFor(text), sizeFor(top)
	local rowPx, gapPx = v.Row * v.Pps, v.Gap * v.Pps
	for _, side in { 1, -1 } do
		-- the panel's centre is a quarter of the base off the fold; its top tips toward the fold
		local panel = Kit.boxAt(m, "CardPanel", 0, 0, 0, v.T, v.W, len, 0, paper, props())
		panel.CFrame = frame * CFrame.new(side * half / 2, v.H / 2, 0) * CFrame.Angles(0, 0, side * lean)
		local strip = Kit.boxAt(m, "CardTrim", 0, 0, 0, v.Trim.T, v.W, v.Trim.H, 0, brass, props())
		strip.CFrame = frame
			* CFrame.new(side * (half - v.Trim.T / 2), v.Trim.H / 2, 0)
			* CFrame.Angles(0, 0, side * lean)
		local gui = Instance.new("SurfaceGui")
		gui.Name = v.GuiName
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = v.Pps
		gui.LightInfluence = D.WORDMARK_LIGHT
		for i, row in { { words = top, size = topSize }, { words = text, size = nameSize } } do
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Text = row.words
			label.Font = D.SIGN_FONT
			label.TextColor3 = v.Ink[2]
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextScaled = false
			label.TextWrapped = false
			label.AnchorPoint = Vector2.new(0.5, 0)
			label.Position = UDim2.new(0.5, 0, 0.5, -(2 * rowPx + gapPx) / 2 + (i - 1) * (rowPx + gapPx))
			label.Size = UDim2.fromOffset(room, rowPx)
			label.TextSize = row.size
			label.Parent = gui
		end
		gui.Parent = panel
	end
	seal(m, x, y, z, yaw)
	return { model = m, z = z + v.H }
end

return FoodDevices
