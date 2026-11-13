--!strict
-- ECLIPSE's light rig: the wash's haze, the white mist and the silhouette haze's field.
--   ClubRigHaze.step(s)  -- this frame's haze, mist and field
-- The wash's haze (item 17; the Wash model's emitters named Haze): on but under "Off", breathing with the swell in the
-- room's colour; a burst lifts its glow and its puffs by HazeBurst at full.
-- The silhouette haze (brief 18 item 50, README "ECLIPSE rave"; ClubLife's RaveHaze_ values, Kit.ClubLife.Rave.Haze,
-- read each frame so they tune live): the pit's own emitters run at Base of their build rate, and a field of emitters
-- over the whole club carries the rest, so the haze in all is Density times the pit's build rate. Every puff glows at
-- Glow of the haze's brightness with LightEmission Emission, low, so overlapping puffs blend their colour instead of
-- adding up to white. While RaveRig hands the wash the room's accent, the haze takes the accent toned Tone of the way
-- from white, and AccentShare of the field drifts in the accent's patches at the full accent: white and one accent,
-- never two accents. With no accent (Normal) it is the wash's colour, with no patches. The bus's haze (RaveBus.haze,
-- while the room's families are set and the RaveHaze_ values are here): each zone's rate a multiple of its build rate,
-- its colour by role, its burst's lift.
-- The white mist over the rest of the club (17o), steady: at MistShare of its build rate, Glow of its brightness and
-- LightEmission Emission, so it never stacks to white; with an accent in the haze's colour (one accent only), else its
-- own white. Written only when one of those changes.
-- The field (ClubRave.hazeField): the club's plan (ClubLife's ClubMin..ClubMax, less the vestibule's VestibuleMin..
-- VestibuleMax: plate boxes, laid out in construction terms, Kit.world's X = plan x and Z = -plan y, and each column
-- set on the building frame, BuildingFrame.cframe with Kit.Building) in columns about Cell across, floor to ceiling, densest over the pit and thinning into the room over
-- Spread studs with no edge; each column a box with a copy of the pit column's emitter, its rate its share of the
-- field's by weight times plan area. The accent's patches: Patches more, each PatchSize across and as tall as the pit's
-- column, drifting over it on the shared clock at about PatchDrift times Billow studs a second, each on its own path;
-- their puffs stay where they rise, so a patch trails a soft billow. The field's and the patches' puffs are
-- ParticleSize across at Opacity (fading in and out over Fade of their life). Made again when those values change.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigHaze. Mirror of studio/club/client/ClubRigHaze.luau in the
-- project folder.
local ClubNames = require("./ClubNames")
local ClubRave = require("./ClubRave")
local ClubRigHook = require("./ClubRigHook")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local Kit = require("../DalbitShared/Kit")

type State = ClubRigState.State

local TURN = 2 * math.pi -- a full turn, in radians
local GOLDEN = (1 + math.sqrt(5)) / 2 -- the golden ratio: the haze patches' second axis, so a path never repeats
local SIGNS = { -1, 1 } -- a box's corners: each half-size taken either way
local H = ClubRigNames.Haze
local G = ClubNames.Geometry

type Look = ClubRigState.HazeFrame

local ClubRigHaze = {}

-- ClubLife's attribute name, or nil without ClubLife: any, as each holds its own kind
local function h(s: State, name: string): any
	local life = s.life
	return if life ~= nil then life:GetAttribute(name) else nil
end

-- the frame's haze: each pit emitter's rate, the field's rate and the accent's share of it, the brightness, the colour
-- (its ColorSequence when it changed) and the burst's opening
local function look(s: State, into: Look)
	local c, room, accent = s.cfg, s.room, s.raveAccent
	local hazeOn = h(s, H.Density) ~= nil
	local hz = if hazeOn and room ~= nil then room.haze else nil
	if room ~= nil and room.haze ~= nil and not hazeOn then
		ClubRigHook.warnOnce(s, "the bus's haze waits for ClubLife's RaveHaze_ values; the haze stays its own")
	end
	local accentShare = if hazeOn and accent ~= nil then h(s, H.AccentShare) or 0 else 0
	local hazeBuilt = 0
	for _, q in s.fx.hazes do
		q.rate = q.built * (if hazeOn then h(s, H.Base) or 1 else 1)
		if hz ~= nil then
			q.rate = q.built * hz.pit
		end
		hazeBuilt += q.built
	end
	local fieldRate = if hazeOn then hazeBuilt * math.max(h(s, H.Density) - h(s, H.Base), 0) else 0
	if hz ~= nil then
		-- the field's and the patches' rates, of the pit's whole build rate, as the field shares them out below
		local both = math.max(hz.field, 0) + math.max(hz.patch, 0)
		fieldRate = hazeBuilt * both
		accentShare = if both > 0 then math.max(hz.patch, 0) / both else 0
	end
	local hazeColor = if accent ~= nil then c.white:Lerp(accent, h(s, H.Tone) or 1) else s.washColor
	if hz ~= nil then
		local toned = if accent ~= nil then c.white:Lerp(accent, h(s, H.Tone) or 1) else nil
		hazeColor = ClubRigHook.roleColor(s, hz.role, s.washColor, nil, toned, nil) or hazeColor
	end
	-- the burst's lift on the pit and the field
	into.open = s.open
	if hz ~= nil and hz.burst ~= nil then
		into.open = math.clamp(hz.burst, 0, 1)
	end
	into.hazeSeq = nil
	if hazeColor ~= s.hazeLast then
		s.hazeLast, into.hazeSeq = hazeColor, ColorSequence.new(hazeColor)
	end
	into.hazeOn, into.accentShare, into.fieldRate, into.hazeColor = hazeOn, accentShare, fieldRate, hazeColor
	into.hazeBright = c.hazeBright * (if hazeOn then h(s, H.Glow) or 1 else 1)
	into.emission = if hazeOn then h(s, H.Emission) else nil
	into.busMist = if hz ~= nil then hz.mist else nil
end

-- the pit's emitters' LightEmission, and the white mist, each written only when its look changes
local function mist(s: State, lk: Look)
	local emission = lk.emission
	if emission and emission ~= s.hazeEmission then
		s.hazeEmission = emission
		for _, q in s.fx.hazes do
			q.e.LightEmission = emission
		end
	end
	local mistColor = if s.raveAccent ~= nil then lk.hazeColor else nil
	local mistShare = if lk.busMist ~= nil then lk.busMist else h(s, H.MistShare)
	local mistLook = if lk.hazeOn
		then table.concat({ mistShare, h(s, H.Glow), emission, tostring(mistColor) }, " ")
		else nil
	if mistLook and mistLook ~= s.mistLast then
		s.mistLast = mistLook
		local seq = if mistColor ~= nil then ColorSequence.new(mistColor) else nil
		for _, m in s.fx.mists do
			m.e.Rate, m.e.Brightness, m.e.LightEmission = m.rate * mistShare, m.bright * h(s, H.Glow), emission
			m.e.Color = seq or m.color
		end
	end
end

-- the wash's haze: on but under "Off", breathing with the swell in the room's colour
local function pit(s: State, lk: Look)
	local c, off = s.cfg, s.off
	for _, q in s.fx.hazes do
		local haze = q.e
		if off and haze.Enabled then
			haze:Clear()
		end
		haze.Enabled = not off
		haze.Brightness = lk.hazeBright * s.breath * (1 + c.hazeBurst * lk.open)
		haze.Rate = q.rate * (1 + c.hazeBurst * lk.open)
		if lk.hazeSeq then
			haze.Color = lk.hazeSeq
		end
	end
end

-- a plate box's plan rect in construction terms { X0, Z0, X1, Z1 } (Kit.world's X = plan x, Z = -plan y), min to max
local function constructionRect(lo: Vector3, hi: Vector3): { number }
	return { lo.X, -hi.Y, hi.X, -lo.Y }
end

-- the pit's footprint in construction terms { X0, Z0, X1, Z1 }, min to max: the extent of its box's corners (PitBox on
-- the building frame, PitSize along its axes) taken back off the frame (onFrame, nil at the identity frame), so it lies
-- in the field's grid as the club's and the vestibule's rects do
local function pitFootprint(box: CFrame, size: Vector3, onFrame: CFrame?): { number }
	local half = size / 2
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, sx in SIGNS do
		for _, sz in SIGNS do
			local world = box * Vector3.new(sx * half.X, 0, sz * half.Z)
			local p = if onFrame ~= nil then onFrame:PointToObjectSpace(world) else world
			x0, z0, x1, z1 = math.min(x0, p.X), math.min(z0, p.Z), math.max(x1, p.X), math.max(z1, p.Z)
		end
	end
	return { x0, z0, x1, z1 }
end

-- the field's columns and the accent's patches, made again from the values (shape) over the band's column; lo and hi
-- the club's plate box (ClubLife's ClubMin..ClubMax)
local function make(s: State, shape: string, band: BasePart, lo: Vector3, hi: Vector3)
	local c, life, wash = s.cfg, s.life, s.fx.wash
	local source = band:FindFirstChildOfClass(ClubRigNames.Class.ParticleEmitter)
	if life == nil or source == nil or not source:IsA("ParticleEmitter") then
		ClubRigHook.warnOnce(
			s,
			"the haze field has no ClubLife or no emitter to copy; it stays empty (" .. shape .. ")"
		)
		return
	end
	local vlo: Vector3?, vhi: Vector3? = h(s, G.VestibuleMin), h(s, G.VestibuleMax)
	local skip = if vlo ~= nil and vhi ~= nil then constructionRect(vlo, vhi) else nil
	local frame = Kit.Building
	local onFrame = if BuildingFrame.isIdentity(frame) then nil else BuildingFrame.cframe(frame, Kit.Y0)
	local pitBox = pitFootprint(c.pitBox, c.pitSize, onFrame)
	local club = constructionRect(lo, hi)
	local cells = ClubRave.hazeField(club[1], club[2], club[3], club[4], pitBox, h(s, H.Cell), h(s, H.Spread), skip)
	local sum = 0
	for _, cell in cells do
		sum += cell[5] * cell[3] * cell[4]
	end
	local function add(name: string, size: Vector3, at: CFrame, share: number, patch: boolean)
		local box = Instance.new("Part")
		box.Name, box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = name, true, false, false, false
		box.Transparency, box.CastShadow, box.Size, box.CFrame = 1, false, size, at
		local e = source:Clone()
		e.Name, e.Rate = name, 0
		e.Parent = box
		box.Parent = wash
		local entry: ClubRigState.FieldBox = { box = box, e = e, share = share, patch = patch, color = nil }
		table.insert(s.field, entry)
	end
	for _, cell in cells do
		local size = Vector3.new(cell[3], hi.Z - lo.Z, cell[4])
		local at = CFrame.new(Vector3.new(cell[1], Kit.Y0 + (lo.Z + hi.Z) / 2, cell[2]))
		add(
			ClubRigNames.Rig.HazeField,
			size,
			if onFrame ~= nil then onFrame * at else at,
			cell[5] * cell[3] * cell[4] / sum,
			false
		)
	end
	local size = h(s, H.PatchSize)
	for _ = 1, h(s, H.Patches) do
		local patchBox = Vector3.new(size, band.Size.Y, size)
		add(ClubRigNames.Rig.HazePatch, patchBox, CFrame.new(band.Position), 1 / h(s, H.Patches), true)
	end
end

-- the field made again when its shape's values change
local function reshape(s: State, lk: Look)
	local lo: Vector3?, hi: Vector3? = h(s, G.ClubMin), h(s, G.ClubMax)
	local band = s.fx.hazeBand
	local shape = if lk.hazeOn
			and band ~= nil
			and lo ~= nil
			and hi ~= nil
		then table.concat({ h(s, H.Cell), h(s, H.Spread), h(s, H.Patches), h(s, H.PatchSize) }, " ")
		else nil
	if shape == s.fieldShape then
		return
	end
	s.fieldShape, s.hazeLook = shape, nil
	for _, p in s.field do
		p.box:Destroy()
	end
	table.clear(s.field)
	if shape ~= nil and band ~= nil and lo ~= nil and hi ~= nil then
		make(s, shape, band, lo, hi)
	end
end

-- the field's emitters and the patches' drift
local function field(s: State, lk: Look, band: BasePart)
	local c, off, t = s.cfg, s.off, s.t
	local lookKey = table.concat({ h(s, H.ParticleSize), h(s, H.Opacity), h(s, H.Fade), h(s, H.Emission) }, " ")
	local sizeSeq, fadeSeq = nil, nil
	if lookKey ~= s.hazeLook then
		s.hazeLook = lookKey
		local f, fadeT = h(s, H.Fade), 1 - h(s, H.Opacity)
		sizeSeq = NumberSequence.new(h(s, H.ParticleSize))
		fadeSeq = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(f, fadeT),
			NumberSequenceKeypoint.new(1 - f, fadeT),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	local lift = 1 + c.hazeBurst * lk.open
	local patchN = h(s, H.Patches)
	local mid, half = band.Position, band.Size / 2
	local patchSize = h(s, H.PatchSize)
	local reach = Vector3.new(math.max(half.X - patchSize / 2, 0), 0, math.max(half.Z - patchSize / 2, 0))
	-- radians a second along a patch's path: its drift over the column's longer half-width
	local w = h(s, H.PatchDrift) * h(s, H.Billow) / math.max(reach.X, reach.Z, patchSize)
	local accent, accentShare = s.raveAccent, lk.accentShare
	local k = 0
	for _, p in s.field do
		if off and p.e.Enabled then
			p.e:Clear()
		end
		p.e.Enabled = not off
		p.e.Brightness = lk.hazeBright * s.breath * lift
		p.e.Rate = lk.fieldRate * (if p.patch then accentShare else 1 - accentShare) * p.share * lift
		local color = if p.patch and accent ~= nil then accent else lk.hazeColor
		if p.color ~= color then
			p.color, p.e.Color = color, ColorSequence.new(color)
		end
		if sizeSeq and fadeSeq then
			p.e.Size, p.e.Transparency, p.e.LightEmission = sizeSeq, fadeSeq, lk.emission
		end
		if p.patch then
			-- each path a Lissajous figure, the second axis at the golden ratio of the first so it never repeats, the
			-- patches spread a turn apart over their count
			k += 1
			local phase = TURN * k / patchN
			local x, z = reach.X * math.sin(w * t + phase), reach.Z * math.sin(w * t * GOLDEN + 2 * phase)
			p.box.CFrame = CFrame.new(mid + Vector3.new(x, 0, z))
		end
	end
end

function ClubRigHaze.step(s: State)
	local lk = s.hazeFrame
	look(s, lk)
	mist(s, lk)
	pit(s, lk)
	reshape(s, lk)
	local band = s.fx.hazeBand
	if #s.field > 0 and band ~= nil then
		field(s, lk, band)
	end
end

return table.freeze(ClubRigHaze)
