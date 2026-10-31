-- Offline tests for the photocards' faces (CelebCard.faces and texts, phase 6b2, decisions 53, 58, 62, 65) with the
-- real Kit.Celeb: every star's card draws both faces in its style's colours and fonts, says what its decision says
-- (UNBROKEN's wordmark, the member's name and role and a signature; ODA RYU's name, brush signature and seal), names
-- no Moonlight, has no middle dot and keeps its shapes on the card. Run from the repo root with
-- studio/services/ServerScriptService/DalbitCeleb/tests/run.sh (it makes the stubbed Kit copy first).
local Kit = require("../../../../npc/tests/.kitcheck/Kit")
local CelebCard = require("../CelebCard")

local C = Kit.Celeb
local MIDDLE_DOT = "\u{00B7}"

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
local function check(cond, what: string)
	if not cond then
		error(what, 2)
	end
end

local function has(list: { string }, s: string): boolean
	return table.find(list, s) ~= nil
end

local function byName(face, name: string)
	for _, n in face do
		if n.name == name then
			return n
		end
	end
	return nil
end

test("every star's card: both faces, the name and signature on the front, a title on the back", function()
	for id, star in C.Stars do
		local f = CelebCard.faces(id, C)
		check(#f.front > 0 and #f.back > 0, id .. ": a face is empty")
		check(byName(f.front, "Name").text == star.name, id .. ": the name")
		check(byName(f.front, "Signature").text == star.sign, id .. ": the signature")
		check(byName(f.front, "Signature").font == C.CardStyles[star.card].fonts.sign, id .. ": the signature's hand")
		check(byName(f.back, "Title") ~= nil, id .. ": the back's title")
		check(byName(f.front, "Stock").color == C.CardStyles[star.card].base, id .. ": the stock its style's base")
	end
end)

test("UNBROKEN: graphite, the signal-red slash, the wordmark, the member's name and role, silver ink", function()
	local style = C.CardStyles.Unbroken
	for _, id in C.Groups.UNBROKEN.members do
		local star = C.Stars[id]
		local f = CelebCard.faces(id, C)
		local texts = CelebCard.texts(f)
		check(byName(f.front, "Slash").color == style.accent, id .. ": the slash")
		check(byName(f.front, "Wordmark").text == style.wordmark, id .. ": the wordmark")
		check(byName(f.front, "Tag").text == star.role, id .. ": the role")
		check(byName(f.front, "Signature").ink == style.ink, id .. ": the silver-ink signature")
		check(has(texts, star.name .. "  " .. star.role), id .. ": the back names the member")
		check(byName(f.back, "Title").text == style.wordmark, id .. ": the back's wordmark")
	end
end)

test("CHEF ODA RYU: charcoal washi, his name, a brush signature and the vermilion seal with its mark", function()
	local style = C.CardStyles.Washi
	local f = CelebCard.faces("oda_ryu", C)
	check(byName(f.front, "Stock").color == style.base, "charcoal")
	check(byName(f.front, "Seal").color == style.seal, "the seal's vermilion")
	check(byName(f.front, "SealMark").text == style.mark, "the seal's mark")
	check(byName(f.front, "Toque") ~= nil, "the chef whites' toque")
	check(byName(f.front, "Plate").ring.color == style.ink, "the inked dish")
	check(byName(f.front, "Signature").ink == style.ink, "the brush ink")
end)

test("each style's motif: sprockets, the holo sheen, the livery stripe, the hexagon, the lookbook rules", function()
	check(byName(CelebCard.faces("han_seoah", C).front, "Hole") ~= nil, "SEOAH's sprocket holes")
	local holo = byName(CelebCard.faces("glitch_moon", C).front, "Sheen")
	check(holo.gradient.stops == C.CardStyles.Holo.sheen, "GLITCH's sheen")
	check(byName(CelebCard.faces("lena_kwon", C).front, "Stripe").color == C.CardStyles.Livery.accent, "LENA's stripe")
	check(byName(CelebCard.faces("lena_kwon", C).front, "Number").text == C.CardStyles.Livery.number, "her number")
	check(byName(CelebCard.faces("hexa", C).front, "HexRing1").color == C.CardStyles.Flyer.accent, "HEXA's hexagon")
	check(byName(CelebCard.faces("mara_jung", C).front, "RuleTop") ~= nil, "MARA's rules")
end)

test("no card names Moonlight; no middle dot; every word is a string", function()
	for id in C.Stars do
		for _, s in CelebCard.texts(CelebCard.faces(id, C)) do
			check(type(s) == "string" and s ~= "", id .. ": an empty word")
			check(not string.find(s, MIDDLE_DOT, 1, true), id .. ": a middle dot in " .. s)
			local upper = string.upper(s)
			for _, brand in { "MOONLIGHT", "DALBIT", "달빛" } do
				check(not string.find(upper, brand, 1, true), id .. ": names " .. brand .. " in " .. s)
			end
		end
	end
end)

test("the shapes stay on the card: an unturned shape inside the face, a turned one centred on it", function()
	local eps = 1e-9
	for id in C.Stars do
		local f = CelebCard.faces(id, C)
		for _, face in { f.front, f.back } do
			for _, n in face do
				local ax, ay = if n.anchor then n.anchor[1] else 0, if n.anchor then n.anchor[2] else 0
				local x0, y0 = n.pos[1] - ax * n.size[1], n.pos[2] - ay * n.size[2]
				if (n.rotation or 0) == 0 then
					check(x0 >= -eps and y0 >= -eps and x0 + n.size[1] <= 1 + eps and y0 + n.size[2] <= 1 + eps,
						id .. ": " .. n.name .. " off the card")
				else
					local cx, cy = x0 + n.size[1] / 2, y0 + n.size[2] / 2
					check(cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1, id .. ": " .. n.name .. " centred off the card")
				end
			end
		end
	end
end)

test("an unknown star is refused", function()
	check(not pcall(CelebCard.faces, "nobody", C), "refused")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
