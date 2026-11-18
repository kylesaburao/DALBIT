-- The meat's cooking ramp (phase 6b1, decision 40; brief 22 A2): the tone a side shows at a stage and fraction, shared
-- by the server's FoodModels (which colours a placed piece) and the clients (which recolour every piece as it cooks).
-- Pure Luau: no Roblox services, no requires; Color3 is the only Roblox type, used through :Lerp on the colours it is
-- given. Materials are carried as Enum.Material names (strings), so a client applies Enum.Material[name].
--
-- A tones table is plain data (FoodModels.tones builds it from Kit.Food.Models):
--   { Classes = { [class] = { [stage] = { Color = Color3, Material = name } } },   class "Beef" or "Pork", stage in STAGES
--     Fat = { Color = Color3, Material = name },    raw fat and marbling, before they take on the side's tone
--     MarbleMix = n,   how far raw fat sits toward the side's tone (0 pale .. 1 the tone)
--     FatPull = n,     how far a fully burnt side drags its fat toward the side's tone
--     Sear = { Color, Material, Mix, From, To },   grill-bar marks: the tone pulled Mix toward Color; hidden until the
--                                                  side's ramp position reaches From, fully shown at To (positions 0..3);
--                                                  past To the pull deepens from Mix to all of Color at the ramp's end
--                                                  (burnt at fraction 1: Kit.Food.Grill.BurntDeepen's full char), so a
--                                                  burnt piece's marks are darker than a done one's
--     Glaze = { Color, Material, Mix } }           a marinade's gloss: the tone pulled Mix toward Color
--
--   FoodTone.tone(tones, class, stage, fraction)      -> Color3, material name: the stage's tone blended `fraction`
--                                                        (0..1) of the way to the next stage's; burnt holds
--   FoodTone.fatTone(tones, class, stage, fraction)   -> Color3, material name: pale fat pulled toward the tone as it cooks
--   FoodTone.sear(tones, class, stage, fraction)      -> Color3, material name, transparency
--   FoodTone.glaze(tones, class, stage, fraction)     -> Color3, material name
--   FoodTone.part(tones, class, role, stage, fraction) -> Color3, material name, transparency: role "tone", "fat",
--                                                        "sear" or "glaze" (a part's FoodRole attribute)
--   FoodTone.publish(tones)                           -> { [attribute name] = Color3 | string | number }: the whole
--                                                        ramp as attributes of one Configuration
--   FoodTone.fromAttributes(attrs)                    -> tones, from such a table (Instance:GetAttributes())
--   FoodTone.STAGES                                   -> the stage names in order (Grill.STAGES's)
local FoodTone = {}

FoodTone.STAGES = table.freeze({ "raw", "browning", "done", "burnt" })

local STAGE_INDEX = {}
for i, name in FoodTone.STAGES do
	STAGE_INDEX[name] = i
end

local function stageIndex(stage: string): number
	local i = STAGE_INDEX[stage]
	assert(i, "FoodTone: no stage " .. tostring(stage))
	return i
end

local function clamp01(f: number?): number
	return math.clamp(f or 0, 0, 1)
end

local function entry(tones, class: string, stage: string)
	local c = tones.Classes[class]
	assert(c, "FoodTone: no class " .. tostring(class))
	return c[stage]
end

function FoodTone.tone(tones, class: string, stage: string, fraction: number?)
	local i = stageIndex(stage)
	local a = entry(tones, class, FoodTone.STAGES[i])
	local b = entry(tones, class, FoodTone.STAGES[math.min(i + 1, #FoodTone.STAGES)])
	return a.Color:Lerp(b.Color, clamp01(fraction)), a.Material
end

function FoodTone.fatTone(tones, class: string, stage: string, fraction: number?)
	local cooked = ((stageIndex(stage) - 1) + clamp01(fraction)) / (#FoodTone.STAGES - 1)
	local pull = tones.MarbleMix + (tones.FatPull - tones.MarbleMix) * math.min(cooked, 1)
	local side = FoodTone.tone(tones, class, stage, fraction)
	return tones.Fat.Color:Lerp(side, pull), tones.Fat.Material
end

function FoodTone.sear(tones, class: string, stage: string, fraction: number?)
	local s = tones.Sear
	local side = FoodTone.tone(tones, class, stage, fraction)
	local position = (stageIndex(stage) - 1) + clamp01(fraction)
	local shown = math.clamp((position - s.From) / (s.To - s.From), 0, 1)
	local charred = math.clamp((position - s.To) / (#FoodTone.STAGES - s.To), 0, 1)
	return side:Lerp(s.Color, s.Mix + (1 - s.Mix) * charred), s.Material, 1 - shown
end

function FoodTone.glaze(tones, class: string, stage: string, fraction: number?)
	local g = tones.Glaze
	local side = FoodTone.tone(tones, class, stage, fraction)
	return side:Lerp(g.Color, g.Mix), g.Material
end

function FoodTone.part(tones, class: string, role: string, stage: string, fraction: number?)
	if role == "tone" then
		local c, m = FoodTone.tone(tones, class, stage, fraction)
		return c, m, 0
	elseif role == "fat" then
		local c, m = FoodTone.fatTone(tones, class, stage, fraction)
		return c, m, 0
	elseif role == "sear" then
		return FoodTone.sear(tones, class, stage, fraction)
	elseif role == "glaze" then
		local c, m = FoodTone.glaze(tones, class, stage, fraction)
		return c, m, 0
	end
	error("FoodTone: no role " .. tostring(role))
end

-- ---------------------------------------------------------------- the ramp as attributes
local TONE_PREFIX = "Tone_"

local function toneKey(class: string, stage: string, field: string): string
	return TONE_PREFIX .. class .. "_" .. stage .. "_" .. field
end

function FoodTone.publish(tones)
	local out = {}
	for class, stages in tones.Classes do
		for _, stage in FoodTone.STAGES do
			out[toneKey(class, stage, "Color")] = stages[stage].Color
			out[toneKey(class, stage, "Material")] = stages[stage].Material
		end
	end
	out.Fat_Color, out.Fat_Material = tones.Fat.Color, tones.Fat.Material
	out.MarbleMix, out.FatPull = tones.MarbleMix, tones.FatPull
	local s, g = tones.Sear, tones.Glaze
	out.Sear_Color, out.Sear_Material, out.Sear_Mix, out.Sear_From, out.Sear_To = s.Color, s.Material, s.Mix, s.From, s.To
	out.Glaze_Color, out.Glaze_Material, out.Glaze_Mix = g.Color, g.Material, g.Mix
	return out
end

function FoodTone.fromAttributes(attrs)
	local classes = {}
	for key, value in attrs do
		local class, stage, field = string.match(key, "^" .. TONE_PREFIX .. "(%w+)_(%w+)_(%w+)$")
		if class then
			classes[class] = classes[class] or {}
			classes[class][stage] = classes[class][stage] or {}
			classes[class][stage][field] = value
		end
	end
	for class, stages in classes do
		for _, stage in FoodTone.STAGES do
			assert(stages[stage] and stages[stage].Color and stages[stage].Material, "FoodTone: " .. class .. " lacks " .. stage)
		end
	end
	return {
		Classes = classes,
		Fat = { Color = attrs.Fat_Color, Material = attrs.Fat_Material },
		MarbleMix = attrs.MarbleMix,
		FatPull = attrs.FatPull,
		Sear = { Color = attrs.Sear_Color, Material = attrs.Sear_Material, Mix = attrs.Sear_Mix, From = attrs.Sear_From, To = attrs.Sear_To },
		Glaze = { Color = attrs.Glaze_Color, Material = attrs.Glaze_Material, Mix = attrs.Glaze_Mix },
	}
end

return FoodTone
