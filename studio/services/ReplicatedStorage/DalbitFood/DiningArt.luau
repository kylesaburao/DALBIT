--!strict
-- Static food illustrations, with no viewport cameras. Coordinates and colours
-- belong to the 120 by 96 illustration space of the approved dining boards.
local HudProps = require("../DalbitPlayer/HudProps")
local HudLook = require("../DalbitPlayer/HudLook")
local Data = require("./MenuData")
local Art = {}
type Paint = (number, number, number, number, string, number?, number?) -> ()
local named: { [string]: { string } } = table.freeze({
	Samgyeopsal = { "e5796b", "4" },
	Moksal = { "c75c48", "3" },
	Hangjeongsal = { "feaa82", "5" },
	Chadolbaegi = { "dc7066", "6" },
	HanwooRibeye = { "952c2b", "1" },
	HanwooGalbi = { "c55243", "3" },
	YangnyeomGalbi = { "993e26", "4" },
	Bulgogi = { "9f482c", "7" },
	BeefTongue = { "ce685b", "5" },
	MoonriseCut = { "873c21", "3" },
	HanwooOmakase = { "ba5043", "5" },
	WagyuFlight = { "dc5950", "3" },
})
local bone = "f9d9a7"
local fat = "ffd5ba"
local leaf = "509759"
local function meat(paint: Paint, key: string)
	local look = named[key]
	local n = if look ~= nil then tonumber(look[2]) or 4 else 4
	local color = if look ~= nil then look[1] else "be5141"
	paint(40, 40, 46, 34, leaf, -22)
	paint(38, 37, 36, 3, "add870", 24)
	if key == "HanwooRibeye" then
		paint(60, 48, 78, 48, fat, -9)
		paint(60, 48, 72, 42, color, -9)
		paint(72, 39, 19, 13, fat, 15)
		paint(54, 46, 4, 38, fat, 27)
		paint(46, 48, 36, 3, fat, 23)
	elseif key == "Bulgogi" then
		for i = 1, n * 2 do
			paint(35 + i * 19 % 55, 30 + i * 11 % 36, 24, 12, color, i * 31)
		end
	elseif key == "MoonriseCut" then
		for i = 1, n do
			local y = 19 + i * 15
			paint(58, y, 64, 15, color, -10)
			paint(92, y - 6, 14, 9, bone, -10)
			for j = 1, 3 do
				paint(32 + j * 12, y + 4 - j * 2, 4, 14, "532311", -20)
			end
		end
	else
		local rib = key == "HanwooGalbi" or key == "YangnyeomGalbi"
		for i = 1, n do
			local x, y = 26 + (i - 0.5) * 68 / n, 42 + i * 2
			local angle = if rib then 12 else -18
			paint(x, y + 3, 80 / n, 40, "712d29", angle, 0.18)
			paint(x, y, 80 / n, 40, color, angle, 0.18)
			paint(x, y - 5, 3, if rib then 18 else 33, fat, if rib then 53 else angle)
			if rib then
				paint(x - 2, y + 10, 13, 13, bone)
				paint(x - 2, y + 10, 7, 7, "cb8a70")
			end
		end
	end
end
local function plate(paint: Paint, key: string)
	local item = Data.find(Data.items, key)
	if item ~= nil and item.class == "Drink" then
		local soda = key == "Moonwater"
		paint(60, 51, 46, 63, "bac9d7", 0, 0.15)
		paint(60, 51, 39, 52, if soda then "638bde" else "d38b33", 0, 0.15)
		paint(60, 26, 39, 12, if soda then "b89eff" else "ffc968")
		paint(47, 51, 4, 38, "ffeacc", -4)
		paint(78, 20, 22, 22, "ffe9a2")
		paint(78, 20, 17, 17, "eca337")
		return
	end
	paint(60, 54, 112, 70, "11191f")
	paint(60, 48, 110, 72, "d4b37c")
	paint(60, 48, 106, 68, "36454e")
	paint(60, 48, 94, 57, "1c282e")
	if item ~= nil and item.class == "Dessert" then
		for i = 1, 3 do
			paint(60, 65 - i * 7, 66, 35, "ab5623")
			paint(60, 62 - i * 7, 64, 34, "eaa146")
		end
	elseif item ~= nil and (item.meat ~= nil or item.glyph == "board") then
		meat(paint, key)
	elseif item ~= nil and item.grill ~= nil then
		for i = 1, 6 do
			paint(28 + i * 9, 40 + i % 2 * 14, 15, 24, bone, i * 15)
		end
	else
		paint(60, 48, 86, 50, if key == "SteamedRice" then "f5ebd7" else "ad3522")
		for i = 1, 11 do
			paint(30 + i * 17 % 60, 32 + i * 11 % 30, 13, 10, if i % 2 == 0 then bone else "e4652d", i * 31, 0.18)
		end
	end
	for i = 1, 5 do
		paint(48 + i * 5, 34 + i * 7 % 13, 8, 4, "92ca55", i * 12)
		paint(32 + i * 10, 46 + i * 11 % 16, 5, 3, "ffe0ad")
	end
end
function Art.picture(scope: HudProps.Scope, key: string, size: number, locked: boolean?, variant: number?): Frame
	local root = scope:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size) }) :: Frame
	local function paint(x: number, y: number, w: number, h: number, hex: string, angle: number?, round: number?)
		local part = scope:New("Frame")({
			BackgroundColor3 = if locked then Color3.new() else Color3.fromHex(hex),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x / 120, (y + 12) / 120),
			Size = UDim2.fromScale(w / 120, h / 120),
			Rotation = angle or 0,
			BorderSizePixel = 0,
			Parent = root,
		}) :: Frame
		local corner = HudLook.corner(part)
		if round ~= nil then
			corner.CornerRadius = UDim.new(round, 0)
		end
	end
	if variant ~= nil then
		for i = 1, 6 do
			paint(60 + math.sin(i) * 24, 48 + math.cos(i) * 21, 44, 38, leaf, i * 24)
		end
		paint(55, 46, 60, 5, "add870", variant * 25)
		paint(62, 47, 42, 30, "f4e8d4")
		paint(60, 44, 35, 19, if variant % 2 == 0 then "ba5737" else "ea7736", variant * 17, 0.18)
		paint(60, 46, 30, 3, "743520", variant * 17)
	else
		plate(paint, key)
	end
	return root
end
return table.freeze(Art)
