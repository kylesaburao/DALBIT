--!strict
-- The food models' meat (FoodModels' split, brief 31 6b3-F): the cooking ramp (FoodTone's data from Kit.Food.Models),
-- the marbled meat piece and its one-part slab. FoodModels re-exports every function here.
--
--   FoodMeat.tones()                                   the ramp as FoodTone's data (cached in FoodModelKit.state)
--   FoodMeat.publishTones(parent)                      a Configuration "Tones" under parent holding the ramp as attributes
--   FoodMeat.tone(cutKind, stage, fraction, class?)    the side's Color3, material name (FoodTone.tone)
--   FoodMeat.fatTone(cutKind, stage, fraction, class?) the same side's fat (FoodTone.fatTone)
--   FoodMeat.recolour(meat, side, stage, fraction)     recolours one side's parts by role (FoodTone.part)
--   FoodMeat.meat(parent, x, y, z, yaw, cutKind, opts?) -> Meat   cutKind "thin" or "thick"; opts: class, seed, name,
--                                                      sear (default true), glaze (a marinade's gloss), share (the
--                                                      share 0..1 of the cut's length the piece is: a cut bite)
--   FoodMeat.slab(parent, name, cutKind, class?, cf, share?)   a grill piece as one Part (its far look, the server's),
--                                                      share of the cut's length long (1 when nil)
--   FoodMeat.slabLength(cutKind, share) -> number      that slab's length along its X
-- Every meat part that belongs to a side carries Kit.Food.Models.SideAttribute (FoodSide 1, the Grill side that is down
-- when the piece is placed, or 2) and RoleAttribute ("tone", "fat", "sear" or "glaze").
-- ModuleScript at ReplicatedStorage.DalbitFood.FoodMeat. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodMeat.luau in the project folder.
local K = require("./FoodModelKit")

local Kit = K.Kit
local state = K.state
local FoodTone = K.FoodTone
local PROP = K.PROP
local newModel, seal, boxIn, discIn, with = K.newModel, K.seal, K.boxIn, K.discIn, K.with

local FoodMeat = {}

-- the Enum.Material a ramp's material name names; a name that names none is a broken Kit.Food.Models ramp, an error
local function materialOf(name: string): Enum.Material
	local material = Enum.Material:FromName(name)
	if material == nil then
		error("FoodMeat: no Enum.Material named " .. name)
	end
	return material
end

-- a side's parts by role ("tone", "fat", "sear", "glaze")
export type Side = { [string]: { BasePart } }
-- a built meat piece: its model, cut and class, each side's parts, and its top
export type Meat = { model: Model, cutKind: string, class: string, top: Side, bottom: Side, z: number }

-- ----------------------------------------------------------------------------------------- the cooking ramp
-- The ramp as FoodTone's data, from Kit.Food.Models. The clients get the same table from the Configuration that
-- publishTones makes.
function FoodMeat.tones(): any
	if state.tones ~= nil then
		return state.tones
	end
	local V = state.V
	assert(
		table.concat(V.Stages, ",") == table.concat(FoodTone.STAGES, ","),
		"FoodModels: the stages differ from FoodTone's"
	)
	local classes = {}
	for class, list in V.Tones do
		classes[class] = {}
		for i, stage in V.Stages do
			classes[class][stage] = { Color = list[i][2], Material = list[i][1].Name }
		end
	end
	local fat, sear, glaze = with(V.Fat), with(V.Sear), with(V.Glaze)
	state.tones = {
		Classes = classes,
		Fat = { Color = fat[2], Material = fat[1].Name },
		MarbleMix = V.MarbleMix,
		FatPull = V.FatPull,
		Sear = { Color = sear[2], Material = sear[1].Name, Mix = V.Sear.Mix, From = V.Sear.From, To = V.Sear.To },
		Glaze = { Color = glaze[2], Material = glaze[1].Name, Mix = V.Glaze.Mix },
	}
	return state.tones
end

-- A Configuration "Tones" under `parent` (ReplicatedStorage.DalbitFood) with the ramp as attributes.
function FoodMeat.publishTones(parent: Instance): Configuration
	local config: any = parent:FindFirstChild(K.PART.Tones) or Instance.new("Configuration")
	config.Name = K.PART.Tones
	for name, value in FoodTone.publish(FoodMeat.tones()) do
		config:SetAttribute(name, value)
	end
	config.Parent = parent
	return config
end

-- A side's tone: `stage`'s Palette tone blended `fraction` (0..1) of the way to the next stage's; burnt holds.
function FoodMeat.tone(cutKind: string, stage: string, fraction: number, class: string?): (Color3, string)
	local V = state.V
	return FoodTone.tone(FoodMeat.tones(), class or V.Cuts[cutKind].Class, stage, fraction)
end

-- The same side's fat: pale when raw, pulled FatPull of the way to the side's tone as it cooks to burnt.
function FoodMeat.fatTone(cutKind: string, stage: string, fraction: number, class: string?): Color3
	local V = state.V
	return FoodTone.fatTone(FoodMeat.tones(), class or V.Cuts[cutKind].Class, stage, fraction)
end

-- Recolour one side ("top" or "bottom") of a meat piece built by FoodMeat.meat, each part by its role.
function FoodMeat.recolour(meat: any, side: string, stage: string, fraction: number)
	local tones = FoodMeat.tones()
	for role, parts in meat[side] do
		local color, material, transparency = FoodTone.part(tones, meat.class, role, stage, fraction)
		local enum = materialOf(material)
		for _, p in parts do
			p.Color = color
			p.Material = enum
			p.Transparency = transparency
		end
	end
end

-- ----------------------------------------------------------------------------------------- marbled meat
-- A piece of meat: Segments pieces side by side along its length, each a stack of layers (the bottom crust, the
-- interior bands, the top crust) with its own width, offset, turn, roll and pitch, so the outline is ragged, the sheet
-- waves and its ends curl. Interior bands stand in from the edge a step further each, so the cut face reads as
-- stripes. The crusts, fat, sear marks and glaze are in per-side, per-role tables so a client can recolour a side.
-- opts: class (Beef/Pork), seed, name, sear (false for a raw plate piece), glaze (a marinade's gloss), share (a cut
-- bite: the piece is that share of the cut's length, with the segments and waves in proportion, at least one segment).
local function shareOf(cut: any, share: number?): any
	if share == nil or share >= 1 then
		return cut
	end
	local out = table.clone(cut)
	out.L = cut.L * share
	out.Segments = math.max(1, math.floor(cut.Segments * share + 0.5))
	out.Wave = { Amp = cut.Wave.Amp, Cycles = cut.Wave.Cycles * share }
	return out
end

function FoodMeat.meat(
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	cutKind: string,
	options: any?
): Meat
	local V = state.V
	local opts: any = options or {}
	local whole = V.Cuts[cutKind]
	assert(whole, "FoodMeat.meat: no cut " .. tostring(cutKind))
	local cut = shareOf(whole, opts.share)
	local class = opts.class or cut.Class
	local raw = V.Tones[class][1]
	local m = newModel(parent, opts.name or ("Meat_" .. cutKind), x, y, z, yaw)
	local rng = Random.new(opts.seed or 1)
	local r: any = {
		model = m,
		cutKind = cutKind,
		class = class,
		top = { tone = {}, fat = {}, sear = {}, glaze = {} },
		bottom = { tone = {}, fat = {}, sear = {}, glaze = {} },
	}
	local function between(range: { number }): number
		return range[1] + rng:NextNumber() * (range[2] - range[1])
	end
	local function jitter(amount: number): number
		return (rng:NextNumber() - 0.5) * 2 * amount
	end
	local function mark(p: BasePart, side: string, role: string): BasePart
		p:SetAttribute(V.SideAttribute, side == "bottom" and V.SideDown or V.SideUp)
		p:SetAttribute(V.RoleAttribute, role)
		table.insert(r[side][role], p)
		return p
	end

	local base = CFrame.new(Kit.world(x, y, z)) * Kit.yaw(yaw)
	local glazeT = opts.glaze and V.Glaze.T or 0
	local T = 2 * cut.SideT -- the layers' total thickness
	for _, band in cut.Bands do
		T += band[2]
	end
	local face = T / 2 + glazeT -- a face's height from the stack's middle
	local S, capW = cut.Segments, cut.FatCap or 0
	local leanW = cut.W - capW -- the lean's width; the fat cap takes the rest
	local oy = -capW / 2 -- the lean's centre across the piece
	local segLen = cut.L / S * cut.Overlap
	local phase = rng:NextNumber() * 2 * math.pi
	local fatFinish = with(V.Fat, (FoodMeat.fatTone(cutKind, "raw", 0, class)))

	local segs, top = {}, 0
	for i = 1, S do
		local t = (i - 0.5) / S
		local angle = 2 * math.pi * cut.Wave.Cycles * t + phase
		local rise = cut.Wave.Amp * (1 + math.sin(angle))
		local pitch = math.deg(math.atan(cut.Wave.Amp * 2 * math.pi * cut.Wave.Cycles / cut.L * math.cos(angle)))
		if i == 1 then
			pitch -= cut.Curl
		elseif i == S then
			pitch += cut.Curl
		end
		local roll = jitter(cut.Roll)
		local w = leanW
			* (
				1
				+ cut.WidthJitter
					* (cut.OutlineSwell * math.sin(2 * math.pi * t * cut.OutlineWaves + phase) + jitter(
						1 - cut.OutlineSwell
					))
			)
		local dy = oy + jitter(cut.AcrossJitter) * cut.W
		-- an end segment curls up about its inner edge: lift its middle so the curled end's low edge stays on z; the
		-- others follow the wave, so neighbours meet along it
		local lift = (i == 1 or i == S) and math.sin(math.rad(cut.Curl)) * segLen / 2 or 0
		local cz = rise + lift + face
		local frame = base
			* CFrame.new((t - 0.5) * cut.L, cz, -dy)
			* CFrame.Angles(0, math.rad(jitter(cut.YawJitter)), 0)
			* CFrame.Angles(math.rad(roll), 0, math.rad(pitch))
		segs[i] = { frame = frame, w = w, len = segLen }
		top = math.max(top, cz + face + lift)

		local lz = -T / 2
		local function layer(name: string, thick: number, finish: any, k: number, side: string?)
			local inset = k * V.BandStep
			local p = boxIn(m, name, frame, 0, 0, lz + thick / 2, segLen - 2 * inset, w - 2 * inset, thick, 0, finish)
			lz += thick
			if side then
				mark(p, side, "tone")
			end
		end
		layer("BottomCrust", cut.SideT, with(raw), 0, "bottom")
		for k, band in cut.Bands do
			layer(
				band[1] == "fat" and "Fat" or "Lean",
				band[2],
				band[1] == "fat" and with(V.Fat) or with(V.Lean[class]),
				k
			)
		end
		layer("TopCrust", cut.SideT, with(raw), 0, "top")

		-- the fat cap along one side, in two halves so each side recolours its half
		if capW > 0 then
			local cw = capW * (1 + jitter(cut.CapJitter))
			local cy = w / 2 + cw / 2 - V.BandStep / 2
			mark(boxIn(m, "FatCapLower", frame, 0, cy, -T / 4, segLen, cw, T / 2, 0, fatFinish), "bottom", "fat")
			mark(boxIn(m, "FatCapUpper", frame, 0, cy, T / 4, segLen, cw, T / 2, 0, fatFinish), "top", "fat")
		end

		-- a marinade's gloss over both faces
		if opts.glaze then
			local gv = V.Glaze
			local gloss = with(V.Glaze, (FoodTone.glaze(FoodMeat.tones(), class, "raw", 0)))
			mark(
				boxIn(
					m,
					"GlazeTop",
					frame,
					0,
					0,
					T / 2 + glazeT / 2,
					segLen - 2 * gv.Inset,
					w - 2 * gv.Inset,
					glazeT,
					0,
					gloss
				),
				"top",
				"glaze"
			)
			mark(
				boxIn(
					m,
					"GlazeBottom",
					frame,
					0,
					0,
					-T / 2 - glazeT / 2,
					segLen - 2 * gv.Inset,
					w - 2 * gv.Inset,
					glazeT,
					0,
					gloss
				),
				"bottom",
				"glaze"
			)
		end
	end

	-- pale fat seams through the top: a run of one piece per segment, each turned a little off the line
	if cut.Seams then
		local fl, sm = cut.Flecks, cut.Seams
		for s = 1, sm.Count do
			local line = ((s - 0.5) / sm.Count - 0.5) * sm.Spread
			for i = 1, S do
				local sg = segs[i]
				local len = sg.len / cut.Overlap * sm.Run
				local zb = face + fl.Proud - fl.T
				mark(
					boxIn(
						m,
						"Seam",
						sg.frame,
						jitter(sm.Wobble),
						line * sg.w + jitter(sm.Drift),
						zb + fl.T / 2,
						len,
						between(sm.W),
						fl.T,
						jitter(sm.Yaw),
						fatFinish
					),
					"top",
					"fat"
				)
			end
		end
	end

	-- fat flecks on the faces: round ones and short blocks, mostly sunk into the crust
	local fl = cut.Flecks
	local function fleck(side: string)
		local sg = segs[rng:NextInteger(1, S)]
		local lx, ly = jitter(fl.Along * sg.len / cut.Overlap), jitter(fl.Across * sg.w)
		local up = side == "top"
		local zb = up and (face + fl.Proud - fl.T) or (-face - fl.Proud)
		local p
		if rng:NextNumber() < fl.BlockShare then
			local len = between(fl.BlockL)
			p = boxIn(
				m,
				"Fleck",
				sg.frame,
				lx,
				ly,
				zb + fl.T / 2,
				len,
				len * fl.BlockAspect,
				fl.T,
				rng:NextNumber() * 180,
				fatFinish
			)
		else
			p = discIn(m, "Fleck", sg.frame, lx, ly, zb, between(fl.R), fl.T, fatFinish)
		end
		mark(p, side, "fat")
	end
	for _ = 1, fl.Top do
		fleck("top")
	end
	for _ = 1, fl.Bottom do
		fleck("bottom")
	end

	-- grill-bar sear marks on each face: short dashes of different lengths, off the middle and clear of the edges,
	-- shown by the client once the side browns
	if opts.sear ~= false then
		local sv = V.Sear
		local bar = with(V.Sear)
		for i = 1, S do
			local sg = segs[i]
			local n = cut.Sear[i]
			for j = 1, n do
				local lx = n == 1 and jitter(sv.Wobble) or ((j - 1) / (n - 1) - 0.5) * sv.Spread * sg.len / cut.Overlap
				for _, side in { "top", "bottom" } do
					local zc = (side == "top" and 1 or -1) * (face + sv.T * sv.Proud)
					local reach = between(sv.Reach)
					local ly = jitter((1 - reach) / 2 * sv.Slack) * sg.w
					mark(
						boxIn(m, "Sear", sg.frame, lx, ly, zc, sv.W, sg.w * reach, sv.T, jitter(sv.Yaw), bar),
						side,
						"sear"
					)
				end
			end
		end
	end

	seal(m, x, y, z, yaw)
	FoodMeat.recolour(r, "bottom", "raw", 0)
	FoodMeat.recolour(r, "top", "raw", 0)
	r.z = z + top
	return r
end

-- ----------------------------------------------------------------------------------------- a piece's slab
-- A grill piece as one Part (the server's on the grill, and the far recipe's): the cut's L (times the piece's share of
-- the strip's length, a cut bite) along cf's X, W across and
-- its own thickness (Kit.Food.Detail.SlabT) up, centred on cf, in the class's raw tone; decor, and queryable so a click
-- finds it.
function FoodMeat.slabLength(cutKind: string, share: number?): number
	local cut = state.V.Cuts[cutKind]
	return if share ~= nil and share < 1 then cut.L * share else cut.L
end

function FoodMeat.slab(
	parent: Instance,
	name: string,
	cutKind: string,
	class: string?,
	cf: CFrame,
	share: number?
): BasePart
	local V = state.V
	local cut = V.Cuts[cutKind]
	local color, material = FoodMeat.tone(cutKind, "raw", 0, class)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(FoodMeat.slabLength(cutKind, share), Kit.Food.Detail.SlabT[cutKind], cut.W)
	p.CFrame = cf
	local finish: { Enum.Material | Color3 } = { materialOf(material), color }
	Kit.finish(p, finish, PROP)
	p.Parent = parent
	return p
end

return FoodMeat
