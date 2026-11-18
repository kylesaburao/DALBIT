-- Offline tests for the meat's cooking ramp (ReplicatedStorage/DalbitFood/FoodTone.luau). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/foodtone.luau
-- The CLI has no Color3, so the tests stand one in (new, fromRGB, Lerp, equality) and use their own ramp values, not
-- Kit's, so the expectations don't move when Kit is tuned. Exits with an error when a test fails.
local Colour = {}
Colour.__index = Colour
Colour.__eq = function(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end
function Colour.new(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, Colour)
end
function Colour.fromRGB(r, g, b)
	return Colour.new(r / 255, g / 255, b / 255)
end
function Colour:Lerp(other, t)
	return Colour.new(self.R + (other.R - self.R) * t, self.G + (other.G - self.G) * t, self.B + (other.B - self.B) * t)
end
(getfenv() :: any).Color3 = Colour

local FoodTone = require("../FoodTone")
local rgb = Colour.fromRGB

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function sameColour(a, b, what: string?)
	near(a.R, b.R, (what or "colour") .. " R")
	near(a.G, b.G, (what or "colour") .. " G")
	near(a.B, b.B, (what or "colour") .. " B")
end

-- a ramp of the tests' own: Beef in four distinct greys-by-channel, Pork a different four
local function makeTones()
	return {
		Classes = {
			Beef = {
				raw = { Color = rgb(200, 0, 0), Material = "Marble" },
				browning = { Color = rgb(100, 100, 0), Material = "Marble" },
				done = { Color = rgb(0, 100, 100), Material = "Concrete" },
				burnt = { Color = rgb(0, 0, 50), Material = "Concrete" },
			},
			Pork = {
				raw = { Color = rgb(250, 250, 250), Material = "Marble" },
				browning = { Color = rgb(200, 200, 100), Material = "Marble" },
				done = { Color = rgb(150, 100, 50), Material = "Concrete" },
				burnt = { Color = rgb(50, 50, 50), Material = "Concrete" },
			},
		},
		Fat = { Color = rgb(255, 255, 255), Material = "SmoothPlastic" },
		MarbleMix = 0.5,
		FatPull = 0.9,
		Sear = { Color = rgb(0, 0, 0), Material = "SmoothPlastic", Mix = 0.5, From = 1, To = 2 },
		Glaze = { Color = rgb(100, 50, 0), Material = "SmoothPlastic", Mix = 0.25 },
	}
end

-- ---------------------------------------------------------------- tests
test("STAGES are Grill's four, in order", function()
	eq(table.concat(FoodTone.STAGES, ","), "raw,browning,done,burnt")
end)

test("tone: a stage at fraction 0 is its own tone, with its material", function()
	local tones = makeTones()
	for _, class in { "Beef", "Pork" } do
		for _, stage in FoodTone.STAGES do
			local c, m = FoodTone.tone(tones, class, stage, 0)
			sameColour(c, tones.Classes[class][stage].Color, class .. " " .. stage)
			eq(m, tones.Classes[class][stage].Material, class .. " " .. stage .. " material")
		end
	end
end)

test("tone: fraction 1 reaches the next stage's colour, in this stage's material", function()
	local tones = makeTones()
	local c, m = FoodTone.tone(tones, "Beef", "raw", 1)
	sameColour(c, tones.Classes.Beef.browning.Color)
	eq(m, "Marble")
	local c2, m2 = FoodTone.tone(tones, "Beef", "browning", 1)
	sameColour(c2, tones.Classes.Beef.done.Color)
	eq(m2, "Marble", "the material changes only when the stage does")
end)

test("tone: blends halfway at 0.5 and clamps the fraction", function()
	local tones = makeTones()
	local c = FoodTone.tone(tones, "Beef", "raw", 0.5)
	sameColour(c, rgb(150, 50, 0))
	sameColour((FoodTone.tone(tones, "Beef", "raw", -3)), tones.Classes.Beef.raw.Color, "below 0")
	sameColour((FoodTone.tone(tones, "Beef", "raw", 9)), tones.Classes.Beef.browning.Color, "above 1")
	sameColour((FoodTone.tone(tones, "Beef", "raw")), tones.Classes.Beef.raw.Color, "no fraction")
end)

test("tone: burnt holds at any fraction", function()
	local tones = makeTones()
	sameColour((FoodTone.tone(tones, "Pork", "burnt", 0.7)), tones.Classes.Pork.burnt.Color)
end)

test("tone: an unknown stage or class is an error", function()
	local tones = makeTones()
	eq(pcall(FoodTone.tone, tones, "Beef", "medium", 0), false)
	eq(pcall(FoodTone.tone, tones, "Lamb", "raw", 0), false)
end)

test("fatTone: raw fat sits MarbleMix toward the tone; burnt fat FatPull", function()
	local tones = makeTones()
	local raw, m = FoodTone.fatTone(tones, "Beef", "raw", 0)
	sameColour(raw, tones.Fat.Color:Lerp(tones.Classes.Beef.raw.Color, 0.5), "raw fat")
	eq(m, "SmoothPlastic")
	local burnt = FoodTone.fatTone(tones, "Beef", "burnt", 1)
	sameColour(burnt, tones.Fat.Color:Lerp(tones.Classes.Beef.burnt.Color, 0.9), "burnt fat")
end)

test("fatTone: the pull grows with the cooking, stage by stage", function()
	local tones = makeTones()
	local last = -1
	for _, stage in FoodTone.STAGES do
		local c = FoodTone.fatTone(tones, "Pork", stage, 0)
		local tone = tones.Classes.Pork[stage].Color
		-- the distance from the fat's own colour to the tone shrinks as the pull grows
		local pull = (1 - c.R) / math.max(1 - tone.R, 1e-9)
		eq(pull >= last - 1e-6, true, "pull at " .. stage)
		last = pull
	end
end)

test("sear: hidden through the first stage, fully shown from the second stage's end", function()
	local tones = makeTones()
	local _, _, t0 = FoodTone.sear(tones, "Beef", "raw", 0.5)
	near(t0, 1, "raw is hidden")
	local _, _, t1 = FoodTone.sear(tones, "Beef", "browning", 0)
	near(t1, 1, "the start of browning is still hidden (From = 1)")
	local _, _, t2 = FoodTone.sear(tones, "Beef", "browning", 0.5)
	near(t2, 0.5, "half way through the ramp window")
	local c, m, t3 = FoodTone.sear(tones, "Beef", "done", 0)
	near(t3, 0, "done shows it")
	eq(m, "SmoothPlastic")
	sameColour(c, tones.Classes.Beef.done.Color:Lerp(tones.Sear.Color, 0.5), "darker than the tone")
end)

-- catches the sear marks fully in by done and no darker after (brief 74 item 34: with no flip, burning is the cooking
-- cue left): a burnt piece's sear is darker than a done one's, and it deepens through the burnt stage
test("sear: past done the marks deepen, a burnt piece's darker than a done one's", function()
	local tones = makeTones()
	local function dark(stage, fraction)
		local c = FoodTone.sear(tones, "Pork", stage, fraction)
		return c.R + c.G + c.B
	end
	assert(dark("burnt", 0) < dark("done", 0), "burnt sear darker than done")
	assert(dark("burnt", 1) < dark("burnt", 0), "deepens through burnt")
	sameColour(FoodTone.sear(tones, "Pork", "burnt", 1), tones.Sear.Color, "full char is the sear colour")
end)

test("glaze: the tone pulled Mix toward the glaze colour", function()
	local tones = makeTones()
	local c, m = FoodTone.glaze(tones, "Pork", "done", 0)
	sameColour(c, tones.Classes.Pork.done.Color:Lerp(tones.Glaze.Color, 0.25))
	eq(m, "SmoothPlastic")
end)

test("part: dispatches by role and refuses an unknown one", function()
	local tones = makeTones()
	local c, m, t = FoodTone.part(tones, "Beef", "tone", "done", 0)
	sameColour(c, tones.Classes.Beef.done.Color)
	eq(m, "Concrete")
	eq(t, 0)
	local f = FoodTone.part(tones, "Beef", "fat", "raw", 0)
	sameColour(f, (FoodTone.fatTone(tones, "Beef", "raw", 0)))
	local _, _, st = FoodTone.part(tones, "Beef", "sear", "raw", 0)
	eq(st, 1)
	eq(pcall(FoodTone.part, tones, "Beef", "bone", "raw", 0), false)
end)

test("publish and fromAttributes round trip the whole ramp", function()
	local tones = makeTones()
	local attrs = FoodTone.publish(tones)
	for name, v in attrs do
		-- attributes hold only Color3, string and number values
		local kind = type(v)
		eq(kind == "string" or kind == "number" or getmetatable(v) == Colour, true, name .. " is an attribute value")
	end
	local back = FoodTone.fromAttributes(attrs)
	for _, class in { "Beef", "Pork" } do
		for _, stage in FoodTone.STAGES do
			for f = 0, 4 do
				local fr = f / 4
				local a, am = FoodTone.tone(tones, class, stage, fr)
				local b, bm = FoodTone.tone(back, class, stage, fr)
				sameColour(a, b, "tone " .. class .. stage)
				eq(am, bm)
				sameColour((FoodTone.fatTone(tones, class, stage, fr)), (FoodTone.fatTone(back, class, stage, fr)), "fat")
				local sa, _, sta = FoodTone.sear(tones, class, stage, fr)
				local sb, _, stb = FoodTone.sear(back, class, stage, fr)
				sameColour(sa, sb, "sear")
				near(sta, stb, "sear transparency")
				sameColour((FoodTone.glaze(tones, class, stage, fr)), (FoodTone.glaze(back, class, stage, fr)), "glaze")
			end
		end
	end
end)

test("fromAttributes refuses a ramp missing a stage", function()
	local attrs = FoodTone.publish(makeTones())
	attrs.Tone_Beef_done_Color = nil
	eq(pcall(FoodTone.fromAttributes, attrs), false)
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
