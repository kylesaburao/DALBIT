--!strict
-- The trim's dressing and placement, a chunk studio/build/tests/sky_car_harness.luau runs on its mock once it has
-- built the template (not a suite: studio/build/tests/sky_car.luau runs it, and passes this file in its command). It
-- gets the harness's context in one table and checks, each through the harness's check:
-- (n) each lamp's Head and Tail and the landing Lens built unlit (Transparency 1, its swatch's transparency in
--     LitTransparency, no shadow) carrying its named light (Head's and the Lens's a SpotLight on the Right side,
--     Tail's a PointLight) at Kit.SkyCar.Lamps' and .Landing's look, disabled; each plate's Face carrying its disabled
--     SurfaceGui (Right side, Kit.SkyCar.Plate's Pps, self-lit) with WordRow and PilotRow Frames, each holding its
--     empty TextLabel (Word in TextBrass, Pilot in Led) and its named size cap; and, from the built CFrames against
--     the recipes' own trim (not the entries' numbers): every plate and lamp piece faces out of its end on its Right
--     side (the plate reclined, its text's up leaning in), the Lens faces down, each lamp sits on its side (R on
--     Root's +X), inside the car's length, outside the sensor pane's width and under the running light, and each
--     plate's bezel stands over the belt line.
-- Prints the trim's classes per car. Errors on the first failure.
local h = ...
local check = h.check
local Kit = h.Kit
local Enum = h.Enum
local P = h.P
local ATTR = h.ATTR
local ALL_PARTS = h.ALL_PARTS
local R = h.R
local one = h.one
local swatch = h.swatch
local near = h.near
local nearV = h.nearV
local SkyCarNames = h.SkyCarNames

do
	local K, D = Kit.SkyCar, Kit.Display
	local RIGHT = Enum.NormalId.Right
	local TRIM_CLASS = {
		Spot = "SpotLight",
		Point = "PointLight",
		Gui = "SurfaceGui",
		Frame = "Frame",
		Label = "TextLabel",
		Fit = "UITextSizeConstraint",
	}
	local function parentIs(x, parent)
		return x ~= nil and parent ~= nil and x.__props.Parent == parent
	end
	local function entryOf(name)
		for _, e in ALL_PARTS do
			if e.name == name then
				return e
			end
		end
		return nil
	end
	local function unlitOk(name)
		local p, e = one(name), entryOf(name)
		local lit = if e ~= nil then swatch(e.palette).Transparency or 0 else nil
		return p ~= nil and p.Transparency == 1 and p.__attr[ATTR.LitTransparency] == lit and p.CastShadow == false
	end
	local function lightOk(partName, name, class, spec)
		local l = one(name)
		return parentIs(l, one(partName))
			and l.ClassName == class
			and l.Enabled == false
			and l.Color == spec.Color
			and l.Brightness == spec.Brightness
			and l.Range == spec.Range
			and l.Shadows == spec.Shadows
			and (class ~= TRIM_CLASS.Spot or (l.Angle == spec.Angle and l.Face == RIGHT))
	end
	local okLit = unlitOk(P.Landing.Lens) and lightOk(P.Landing.Lens, P.Landing.Light, TRIM_CLASS.Spot, K.Landing.Light)
	for _, lamp in P.Lamps do
		okLit = okLit
			and unlitOk(lamp.Head)
			and unlitOk(lamp.Tail)
			and lightOk(lamp.Head, lamp.HeadLight, TRIM_CLASS.Spot, K.Lamps.Head)
			and lightOk(lamp.Tail, lamp.TailLight, TRIM_CLASS.Point, K.Lamps.Tail)
	end
	check(okLit, "(n) each Head, Tail and Lens built unlit, carrying its named light at Kit's look, disabled")

	local okPlate = true
	for _, n in P.Plates do
		local gui = one(n.Gui)
		okPlate = okPlate
			and parentIs(gui, one(n.Face))
			and gui.ClassName == TRIM_CLASS.Gui
			and gui.Enabled == false
			and gui.Face == RIGHT
			and gui.PixelsPerStud == K.Plate.Pps
			and gui.LightInfluence == 0
		for _, row in { { n.WordRow, n.Word, n.WordFit, D.TextBrass }, { n.PilotRow, n.Pilot, n.PilotFit, D.Led } } do
			local f, label, fit = one(row[1]), one(row[2]), one(row[3])
			okPlate = okPlate
				and parentIs(f, gui)
				and f.ClassName == TRIM_CLASS.Frame
				and parentIs(label, f)
				and label.ClassName == TRIM_CLASS.Label
				and label.Text == ""
				and label.TextColor3 == row[4]
				and parentIs(fit, label)
				and fit.ClassName == TRIM_CLASS.Fit
		end
	end
	check(
		okPlate,
		"(n) each plate's Face carries its disabled SurfaceGui: two sections, each an empty label and its cap"
	)

	-- the recipes' own trim, in Root's height: a union's negate Block's face (its top, or bottom, by side), and its
	-- negate Block's inner edge across
	local function negateBlock(name, pick)
		for _, u in R.unions do
			if u.name == name then
				for _, pr in u.prims do
					if pr.op == "negate" and pr.shape == "Block" and pick(pr.pos) then
						return pr
					end
				end
			end
		end
		error("sky_car_harness: no negate Block in " .. name)
	end
	local beltTop = (function()
		local b = negateBlock("BeltLine", function(pos)
			return pos[2] > 0
		end)
		return b.pos[2] - b.size[2] / 2 - R.ground
	end)()
	local runningBottom = (function()
		local b = negateBlock("RunningLightA", function(pos)
			return pos[2] < 0
		end)
		return b.pos[2] + b.size[2] / 2 - R.ground
	end)()
	local paneEdge = (function()
		local b = negateBlock("SensorWindowA", function(pos)
			return pos[3] > 0
		end)
		return b.pos[3] - b.size[3] / 2
	end)()
	local halfLength = R.size[1] / 2

	local okFaces = true
	for i, n in P.Plates do
		local ends = SkyCarNames.thrusterEnd(i)
		for _, name in { n.Bezel, n.Face } do
			local c = one(name).CFrame
			okFaces = okFaces
				and near(c.RightVector.X, 0)
				and c.RightVector.Y > 0
				and c.RightVector.Z * ends < 0
				and c.UpVector.Y > 0
				and c.UpVector.Z * ends > 0
		end
		local b = one(n.Bezel)
		local c = b.CFrame
		local low = c.Position.Y - (math.abs(c.UpVector.Y) * b.Size.Y + math.abs(c.RightVector.Y) * b.Size.X) / 2
		okFaces = okFaces and low > beltTop
	end
	check(okFaces, "(n) each plate faces out of its end, reclined, its text leaning in, its bezel over the belt line")

	local okLamps = true
	for _, lamp in P.Lamps do
		local side = if string.sub(lamp.name, -1) == "R" then 1 else -1
		local bezel = one(lamp.Bezel)
		local r = bezel.Size.Y / 2
		for _, name in { lamp.Housing, lamp.Bezel, lamp.Tail, lamp.Head } do
			local e = one(name)
			local c = e.CFrame
			okLamps = okLamps
				and nearV(c.RightVector, 0, 0, -lamp.End)
				and c.Position.X * side > 0
				and math.abs(c.Position.Z) + e.Size.X / 2 < halfLength
		end
		local at = bezel.CFrame.Position
		okLamps = okLamps and math.abs(at.X) - r > paneEdge and at.Y + r < runningBottom
	end
	for _, name in { P.Landing.Housing, P.Landing.Bezel, P.Landing.Lens } do
		okLamps = okLamps and nearV(one(name).CFrame.RightVector, 0, -1, 0)
	end
	check(
		okLamps,
		"(n) each lamp faces out of its end on its side, inside the car's length, clear of the sensor pane and under the"
			.. " running light; the landing light faces down"
	)

	local byClass = {}
	for _, name in SkyCarNames.Trim do
		local cls = one(name).ClassName
		byClass[cls] = (byClass[cls] or 0) + 1
	end
	local classes = {}
	for cls, n in byClass do
		table.insert(classes, cls .. " " .. n)
	end
	table.sort(classes)
	print("Trim per car: " .. table.concat(classes, ", "))
end
