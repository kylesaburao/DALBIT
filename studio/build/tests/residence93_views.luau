--!strict
-- Run via the bundled residence93.luau command. Segment vs oriented boxes
-- in the fully furnished suite, including the applied Craft pieces.
local Mock = require("../../context/tests/seoul_mock")
local Names = require("../Build/Residence93Names")
local Reel = require("../Build/Residence93Reel")
local vector = Mock.load("return Vector3.new", "coordinates", {})
type Native = typeof(require("../Build/ResidenceNative"))
type Kit = typeof(require("../Build/Residence93CraftKit"))

local function intersects(part: BasePart, origin: Vector3, point: Vector3): boolean
	local a = part.CFrame:PointToObjectSpace(origin)
	local b = part.CFrame:PointToObjectSpace(point)
	local low, high = 0, 1
	local function interval(x: number, y: number, length: number): boolean
		local r = length / 2
		if x == y then
			return math.abs(x) < r
		end
		local p, q = (-r - x) / (y - x), (r - x) / (y - x)
		low, high = math.max(low, math.min(p, q)), math.min(high, math.max(p, q))
		return low < high
	end
	return interval(a.X, b.X, part.Size.X) and interval(a.Y, b.Y, part.Size.Y) and interval(a.Z, b.Z, part.Size.Z)
end

local function check(primary: Instance, trim: Instance, n: Native, c: Kit)
	local kit, m = n.Kit, n.MetresPerStud
	local rig, scene = kit.Profile.Display.Rig, c.one(primary, "Bedchamber")
	local eye = kit.Plan.AVATAR_H - kit.ClubLife.StrideHipHeight - rig.Head.Y / 2
	local king, sofa, tv = c.one(scene, Names.Bed), c.one(scene, "Sofa"), c.one(scene, Reel.name.unit)
	local panel, cinema = c.part(tv, Reel.name.panel), c.part(tv, Reel.name.movie)
	local fire = c.one(scene, "LinearHearth")
	local coals, glass = c.part(fire, "Coals"), c.part(fire, "Screen")
	local trimRing = c.part(fire, "FireSurround")
	local flame = coals.Position + vector(0, glass.Position.Y - coals.Position.Y, 0)
	local count, rays, reading, sleepers, watch, distance = 0, 0, 0, 0, 0, 0
	for _, name in { "Bedchamber", "Study", "Sitting", "Retreat" } do
		local room = c.one(primary, name)
		local solids: { BasePart } = {}
		for _, group in { room, trim } do
			for _, part in group:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 1 then
					table.insert(solids, part)
				end
			end
		end
		for _, seat in room:GetDescendants() do
			if not seat:IsA("Seat") then
				continue
			end
			count += 1
			local origin = seat.Position + vector(0, eye + seat.Size.Y / 2, 0)
			local function sight(point: Vector3, label: string, target: Instance?)
				rays += 1
				for _, part in solids do
					if part == target or (point == flame and (part == trimRing or part == glass)) then
						continue
					end
					if intersects(part, origin, point) then
						error(`{seat:GetFullName()} to {label} blocked by {part:GetFullName()}`)
					end
				end
			end
			if seat:IsDescendantOf(king) then
				sleepers += 1
				local top = panel.Position + vector(0, panel.Size.Y / 2 - (Reel.travel - Reel.height) / m, 0)
				for _, sign in { -1, 1 } do
					for _, row in { 0, 1 } do
						local side = panel.CFrame.RightVector * (sign * Reel.width * 0.49 / m)
						sight(top + side - vector(0, row * Reel.height / m, 0), "OLED corner", nil)
					end
				end
				local nearest: { [string]: BasePart } = { [Names.Movie] = cinema }
				for _, group in { king, tv } do
					for _, key in group:GetDescendants() do
						if key:IsA("BasePart") and key:HasTag(Names.Tag.Button) then
							local kind = tostring(key:GetAttribute(Names.Attr.Kind))
							local prior: BasePart? = nearest[kind]
							if
								prior == nil
								or (key.Position - origin).Magnitude < (prior.Position - origin).Magnitude
							then
								nearest[kind] = key
							end
						end
					end
				end
				local keys: { string } = { Names.Movie, Names.Device.TV, Names.Control.Scene, Names.Control.Brightness }
				for _, kind in keys do
					local key = assert(nearest[kind], kind)
					sight(key.Position, kind, key)
					distance = math.max(distance, (key.Position - origin).Magnitude)
				end
			elseif seat:IsDescendantOf(sofa) then
				watch += 1
				sight(flame, "flame through glass", nil)
			else
				local desk = assert(seat.Parent, "missing seat owner").Parent
				if desk ~= nil and desk:FindFirstChild("Blotter") ~= nil then
					reading += 1
					for _, folio in c.parts(desk, "Folio") do
						sight(folio.Position, "writing surface", folio)
					end
				else
					sight(origin + seat.CFrame.LookVector * kit.Plan.CLEAR_AISLE, "forward", nil)
				end
			end
		end
	end
	print("Primary seats, sightlines and maximum eye-to-control m", count, rays, distance * m)
	assert(reading == 2 and watch == 3 and sleepers == 2 and distance < kit.Seats.Distance, "seated coverage")
end
return table.freeze({ check = check, intersects = intersects })
