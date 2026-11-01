-- Offline tests for the photocards' faces and grip (ReplicatedStorage.DalbitCeleb.CelebCardFaces, which the server's
-- CelebCard serves: faces, texts, screen and grip, phase 6b2, decisions 53, 58, 62, 65, and the living photocards'
-- screen) with the real Kit.Celeb: every star's card draws both faces in its style's colours and fonts, says what its
-- decision says (UNBROKEN's wordmark, the member's name and role and a signature; ODA RYU's name, brush signature and
-- seal), names no Moonlight, has no middle dot, keeps its shapes on the card and its type inside the margin, clear of
-- other type, of the motif's shapes and of the front's glass screen (whose node matches screen's box, inside its
-- motif's frame); in the hand it hangs from the pinch in front of the hand with its front
-- ahead. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it), Plan straight
-- from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitCeleb/tests/card.luau \
--       kit studio/npc/tests/kit.luau
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local CelebCard = require("../../../ReplicatedStorage/DalbitCeleb/CelebCardFaces")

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
	check(byName(f.front, "Screen") ~= nil, "his screen on the paper")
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

-- a node's bounds turned by its rotation, in shares of the face: x0, y0, x1, y1 (aspect: the face's width over height)
local function bounds(n, aspect: number)
	local ax, ay = if n.anchor then n.anchor[1] else 0, if n.anchor then n.anchor[2] else 0
	local w, h = n.size[1], n.size[2] / aspect -- both in shares of the face's width
	local cx, cy = n.pos[1] - ax * n.size[1] + n.size[1] / 2, (n.pos[2] - ay * n.size[2] + n.size[2] / 2) / aspect
	local r = math.rad(n.rotation or 0)
	local hx = math.abs(w / 2 * math.cos(r)) + math.abs(h / 2 * math.sin(r))
	local hy = math.abs(w / 2 * math.sin(r)) + math.abs(h / 2 * math.cos(r))
	return cx - hx, (cy - hy) * aspect, cx + hx, (cy + hy) * aspect
end

-- the shapes type may stand on (the stock and the motifs' grounds), and the one shape a word may cross
local GROUNDS = { Stock = true, Still = true, Paper = true, Sheen = true, Frame = true, Slash = true, Stripe = true,
	Pinstripe = true }
local CROSSES = { SealMark = "Seal", Signature = "Plate" } -- the seal's character on it; ODA RYU's brush across the dish

test("the type keeps the card's margin and stands clear of other type and of the motif's shapes", function()
	local margin, eps = CelebCard.Margin, 1e-9
	local aspect = C.Card.size[1] / C.Card.size[2]
	for id in C.Stars do
		local f = CelebCard.faces(id, C)
		for side, face in { front = f.front, back = f.back } do
			for i, n in face do
				if n.class == "Text" then
					local x0, y0, x1, y1 = bounds(n, aspect)
					check(x0 >= margin - eps and x1 <= 1 - margin + eps and y0 >= margin * aspect - eps
						and y1 <= 1 - margin * aspect + eps,
						string.format("%s %s: %s past the margin (%.3f %.3f %.3f %.3f)", id, side, n.name, x0, y0, x1, y1))
					for j, m in face do
						if j ~= i and not GROUNDS[m.name] and CROSSES[n.name] ~= m.name and CROSSES[m.name] ~= n.name then
							local a0, b0, a1, b1 = bounds(m, aspect)
							check(a1 <= x0 + eps or x1 <= a0 + eps or b1 <= y0 + eps or y1 <= b0 + eps,
								string.format("%s %s: %s meets %s", id, side, n.name, m.name))
						end
					end
				end
			end
		end
	end
end)

-- hand depths (studs along the hand's z) the grip must clear: R6's right arm is 1 stud deep, an R15 hand a few tenths,
-- and scaled avatars anywhere between
local HAND_DEPTHS = { 0.2, 0.3, 0.5, 1 }

test("the card in the hand: hanging from the pinch in front of the hand, clear of the arm, its front ahead", function()
	-- CelebCard.grip's moves, worked in the hand's axes (x right, y up the forearm, z back: a Roblox part's, ahead is
	-- -z) from the pinch (the hand's foot, so the hand spans y 0..its height and z -depth/2..depth/2) the way Celeb's
	-- attach applies them: out along -z, then the tilt about x (a CFrame.Angles x turn), then down along the turned
	-- card's -y. The card's front is its Front face (CelebCard.model), its normal the card's -z
	local h, thick = C.Card.size[2], C.Card.thick
	for _, depth in HAND_DEPTHS do
		local g = CelebCard.grip(C, depth)
		local c, s = math.cos(g.tilt), math.sin(g.tilt)
		local cardY = { 0, c, s } -- the card's up after the tilt
		local front = { 0, s, -c } -- its front's normal after the tilt
		local centre = { 0, -g.down * cardY[2], -g.out - g.down * cardY[3] }
		-- the card's back face at its top edge, the point nearest the hand and the arm above it
		local topY = centre[2] + h / 2 * cardY[2] - thick / 2 * front[2]
		local topZ = centre[3] + h / 2 * cardY[3] - thick / 2 * front[3]
		check(front[3] < -math.cos(math.rad(45)), "the front faces ahead of the holder")
		check(front[2] > 0, "the front turned up toward a standing viewer, not down to the floor")
		check(cardY[2] > math.cos(math.rad(45)), "the card hangs upright, not lying flat or edge-on")
		check(centre[2] < 0, "the card hangs below the fingers, away from the forearm")
		check(g.down < h / 2, "its upper edge inside the pinch")
		check(g.down > h / 4, "most of the card below the pinch, past the fingertips")
		check(g.out > depth / 2, "pushed out past half the hand's depth")
		check(topZ < -depth / 2, "its back clear of the hand's front at the pinch, depth " .. depth)
		check(topY < h / 2, "its top edge near the pinch, short of the forearm")
	end
end)

test("the front's glass screen: one per front, none on the back, its box screen's, on the card above the name", function()
	local eps = 1e-9
	for id in C.Stars do
		local f = CelebCard.faces(id, C)
		local s = CelebCard.screen(id, C)
		local n = byName(f.front, "Screen")
		check(n ~= nil, id .. ": no screen")
		check(byName(f.back, "Screen") == nil, id .. ": a screen on the back")
		check(math.abs(n.pos[1] - s.x) < eps and math.abs(n.pos[2] - s.y) < eps, id .. ": the screen's place")
		check(math.abs(n.size[1] - s.w) < eps and math.abs(n.size[2] - s.h) < eps, id .. ": the screen's size")
		check(s.x >= 0 and s.y >= 0 and s.x + s.w <= 1 and s.y + s.h <= byName(f.front, "Name").pos[2], id .. ": off")
		-- a head-and-shoulders screen: its width in studs within half and one and a half of its height
		local ratio = s.w * C.Card.size[1] / (s.h * C.Card.size[2])
		check(ratio > 0.5 and ratio < 1.5, string.format("%s: the screen's shape %.2f", id, ratio))
	end
end)

test("the hexagon's screen stands inside its inner hexagon; the livery's left of its stripe", function()
	local s = CelebCard.screen("hexa", C)
	local inner = byName(CelebCard.faces("hexa", C).front, "HexInner1") -- the unturned rectangle: its middle band
	local aspect = C.Card.size[1] / C.Card.size[2]
	local across = inner.size[2] / aspect -- flat to flat, in shares of the face's width
	local side = across / math.sqrt(3)
	local cx, cy = inner.pos[1], inner.pos[2]
	for _, corner in { { s.x, s.y }, { s.x + s.w, s.y }, { s.x, s.y + s.h }, { s.x + s.w, s.y + s.h } } do
		local dx, dy = math.abs(corner[1] - cx), math.abs(corner[2] - cy) / aspect
		check(dy <= across / 2 + 1e-9, "the screen past the hexagon's flats")
		check(dx <= side * (1 - dy / across) + 1e-9, "the screen past the hexagon's slants")
	end
	local l = CelebCard.screen("lena_kwon", C)
	check(l.x + l.w <= byName(CelebCard.faces("lena_kwon", C).front, "Stripe").pos[1], "the livery's screen on the stripe")
end)

test("a silhouette stands inside its box", function()
	local b = { x = 0.2, y = 0.1, w = 0.5, h = 0.4 }
	for _, n in CelebCard.silhouette(b, C.CardStyles.Holo.ink, C.Card.size[1] / C.Card.size[2], 0) do
		check(n.pos[1] >= b.x and n.pos[2] >= b.y, n.name .. " before the box")
		check(n.pos[1] + n.size[1] <= b.x + b.w + 1e-9 and n.pos[2] + n.size[2] <= b.y + b.h + 1e-9, n.name .. " past it")
	end
end)

test("an unknown star is refused", function()
	check(not pcall(CelebCard.faces, "nobody", C), "refused")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
