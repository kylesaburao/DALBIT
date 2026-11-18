-- The MOON shop's catalogue (phase 6c1; docs/detail-notes/6c-design.md decisions 24, 25 and 30): every cosmetic,
-- move, emote and title, as plain data that requires nothing. The prices are the user's (decision 24: "earn one item
-- every evening or two", an evening earning about 150-200 MOON; decision 25's list taken as written, without
-- seasonal sets). Read by ServerScriptService's profile server (passed to ReplicatedStorage.DalbitProfile.ProfileRules,
-- which never requires it), by ProfileFlair on the server and each client (the table flair's parts) and by the offline
-- tests (studio/services/ReplicatedStorage/DalbitProfile/tests).
--
-- An item is keyed by a stable lower_snake id that outlives a renamed item (a stored profile keeps ids, never names):
-- the slot's word, then the item's own. Fields: id; name, its display name in UPPER CASE as on screen (MAITRE D' has
-- an apostrophe; no middle dot anywhere); slot, one of Slots; price in MOON, nil for an item that is earned or sold another
-- way; new, the month key ("YYYY-MM") of the month an item is NEW IN SHOP, optional (Catalogue.isNew); boutique, false for a sold item the MOONLIGHT boutique's cases leave out (it still shows in SHOP and the vitrine), optional (Catalogue.inBoutique); earn, an earned title's rule (below); sale, a kind in Catalogue.Sale for an item with no MOON price that is
-- bought with Robux or held with the VIP pass; look, what it is, for whoever builds its parts. An item has exactly one
-- of price, earn and sale.
--
-- An earned title's rule (ProfileRules.unlocked reads it), one of:
--   { stat = name, at = n }      a counter stat (Kit.Profile.Stats) at n or more
--   { shifts = role, at = n }    shifts finished in that role (Kit.Npc.Staff's role names) at n or more
--   { best = name, at = n }      a best-ever stat (Kit.Profile.Best) at n or more
--   { flag = "umbra" }           UMBRA found
--   { cards = group }            the album holds every star of that Kit.Celeb.Groups group
--   { met = "all" }              every star in Kit.Celeb.Stars met
--   { any = { rule, ... } }      any one of the listed rules (each one of the forms above) holds
-- ModuleScript at ServerStorage.DalbitBuild.Catalogue and, for the clients, ReplicatedStorage.DalbitShared.Catalogue
-- (a link to the same file). Mirror of studio/build/Catalogue.luau in the project folder.
local Catalogue = {}

-- the moving looks a worn piece can carry (a piece's `fx` field; client-side only, ProfileFxClient drives them):
-- Pulse, its lit glow dips and returns on the beat in ECLIPSE (steady elsewhere); Shimmer, a slow sparkle, with the
-- beat's pulse in ECLIPSE too; Breathe, a gentle swell and fade of its glow; Drift, its colour moving slowly toward
-- the finish named by the piece's `fxTo` and back
Catalogue.Fx = table.freeze({ Pulse = "Pulse", Shimmer = "Shimmer", Breathe = "Breathe", Drift = "Drift" })

-- the slots in the order the SHOP and OWNED tabs show them (decision 26: by slot)
Catalogue.Slots =
	{ "CHOPSTICKS", "CUP", "TONGS", "PLATE", "PIN", "NECK", "HEAD", "FACE", "POCKET", "HAND", "MOVE", "EMOTE", "TITLE" }

-- the slot whose equipped item shows under the player's name to everyone (decision 23); its earned items have rules
Catalogue.Title = "TITLE"

-- how an item that has no MOON price and no earn rule is had (its `sale`): Robux, a premium item bought with Robux
-- (Kit.Store.Items[id] is its product); Vip, an item of the VIP set, usable while the VIP pass is held and never sold
Catalogue.Sale = table.freeze({ Robux = "Robux", Vip = "Vip" })

-- slots whose items are played from the DANCE panel and the emote wheel once owned, never equipped (decision 25:
-- unbought ones show dimmed there); every other slot holds one equipped item
Catalogue.Played = { MOVE = true, EMOTE = true }

-- Where each wearable and flair slot's parts go (ReplicatedStorage.DalbitProfile.ProfileParts builds them; 6a-14:
-- part-built and welded on, the flair at the owner's seat). A wearable slot: on, the R15 part it is welded to; anchor,
-- the item's origin on that part as fractions of its size from its centre (the rig faces -Z, its right is +X, so the
-- wearer's left is -X); unit, the part's axis whose size is the item's unit, so it scales with the body. A flair slot:
-- house, the house piece it replaces (Kit.Profile.FlairBase: its foot at the origin, X along it, Y up); unit, that
-- piece's axis whose size is the unit, so the flair matches the house's tableware. An item's spec may override any. A
-- wearable slot's `stand`: pieces (as an item's, in its unit and frame) that hold its items up on show
-- (ProfileParts.display), never worn.
Catalogue.PartSlots = {
	-- the lapel, high on the wearer's left chest: clear of the pocket square below it
	PIN = { on = "UpperTorso", anchor = { -0.25, 0.3, -0.5 }, unit = "X" },
	-- the collar: round the base of the neck on the torso's top. On show it stands on a brass bust bar: a neck form
	-- inside the band (narrower than the band's inside and the chains' rounds), a shoulder bar under it, a post down to
	-- a foot disc under the tails' ends, so a scarf reads tied round a neck and not as a floating ring; the bar as wide
	-- as the fold, so the stand never widens the item
	NECK = {
		on = "UpperTorso",
		anchor = { 0, 0.5, 0 },
		unit = "X",
		stand = {
			{ "cyl", "StandNeck", d = 0.5, h = 0.19, p = { 0, -0.025, 0 }, f = "Brass" },
			{ "box", "StandBar", s = { 0.66, 0.04, 0.1 }, p = { 0, -0.14, 0 }, f = "Brass" },
			{ "cyl", "StandPost", d = 0.05, h = 0.18, p = { 0, -0.25, 0 }, f = "Brass" },
			{ "cyl", "StandFoot", d = 0.3, h = 0.02, p = { 0, -0.35, 0 }, f = "Brass" },
		},
	},
	-- the crown of the head
	HEAD = { on = "Head", anchor = { 0, 0.5, 0 }, unit = "Y" },
	-- the face's front at the head's middle
	FACE = { on = "Head", anchor = { 0, 0, -0.5 }, unit = "Y" },
	-- the breast pocket: the wearer's left chest, under the pin
	POCKET = { on = "UpperTorso", anchor = { -0.25, 0.1, -0.5 }, unit = "X" },
	-- the left fist: the right hand is the one the food's bites and sips hold (6b's Kit.Food.Eat.GripPart). Its unit
	-- is the upper leg's height, not the hand's: a hand's height varies several times over between bodies (the blocky
	-- hand is a slab 0.3 tall, others near a stud), the upper leg's far less, so a held item keeps its size by the body
	HAND = { on = "LeftHand", anchor = { 0, 0, 0 }, unit = { "LeftUpperLeg", "Y" } },
	CHOPSTICKS = { house = "Chopsticks", unit = "X" },
	CUP = { house = "Cup", unit = "Y" },
	TONGS = { house = "Tongs", unit = "X" },
	PLATE = { house = "Plate", unit = "X" },
}

-- The part specs of the wearables and the table flair, by item id: each a table of `pieces` (and any PartSlots field
-- it overrides), every length in the item's unit, angles in degrees, f a finish in Kit.Profile.Finish. A piece is
-- { kind, name, fields } (ProfileParts' header):
--   box   s size, p centre, r turn               wedge  as box: a WedgePart, sloping from its top back edge to -Z
--   cyl   d across, h long, p, axis (Y), r         ball   d, p (a sphere: Roblox keeps a Ball round)
--   rod   a to b, d across                         bar    a to b, w wide, t thick along normal n
--   ring  p, d outer, h tall, t wall, k blocks, axis (Y), r
--   lathe p base, steps { { y, d } } rising, wall t (hollow, k blocks) or solid, axis (Y), r
--   tri   a, b, c corners, t thick
--   arc   p, d outer, from to (degrees, +X toward +Y), k segments, w wide, t thick, lune (a crescent), axis normal (Z)
--   spokes p hub, from to, k, r0 r1 from the hub, w, t, pleat (degrees, alternating), axis normal (Z)
--   beads path { points }, d, k (ends included)   links  path, k, w, t, n the flat links' normal
--   liquid p its bottom's centre, d, h full (a cup's liquid, filled by the house's pour)
-- mirror = true builds a piece again mirrored across X = 0. fx = a Catalogue.Fx name animates the built part on the
-- client (a worn item only); a Drift piece's fxTo names the Kit.Profile.Finish whose colour it drifts toward.
-- shared shapes of several items (local to the catalogue: they build its data)
-- the pieces with fx (and, for Drift, fxTo) set on each
local function moving(pieces, fx, fxTo)
	for _, piece in pieces do
		piece.fx = fx
		piece.fxTo = fxTo
	end
	return pieces
end
-- n copies of piece at radius r round the Y axis at height y, starting on +X (its p set, the rest kept)
local function around(n, r, y, piece)
	local out = {}
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		local p = table.clone(piece)
		p.p = { r * math.cos(a), y, r * math.sin(a) }
		table.insert(out, p)
	end
	return out
end

local function join(...)
	local out = {}
	for _, list in { ... } do
		for _, p in list do
			table.insert(out, p)
		end
	end
	return out
end

-- a silk neckerchief in finish f (unit: the torso's width): a band round the base of the neck, a softer fold under it
-- into the collar, a knot at the front left, and two tails of unequal length, each one flat piece from inside the knot
-- falling out over the chest, wide and long enough to read against dark clothing, the short one in front of the long
-- by more than a tail's thickness
local function scarf(f)
	return {
		pieces = {
			{ "ring", "Band", p = { 0, 0.03, 0 }, d = 0.62, h = 0.07, t = 0.03, k = 12, f = f },
			{ "ring", "Fold", p = { 0, -0.015, 0 }, d = 0.66, h = 0.04, t = 0.025, k = 12, f = f },
			{ "ball", "Knot", d = 0.08, p = { -0.06, -0.01, -0.33 }, f = f },
			{
				"bar",
				"TailLong",
				a = { -0.07, -0.02, -0.335 },
				b = { -0.12, -0.34, -0.37 },
				w = 0.1,
				t = 0.015,
				n = { 0, 0, -1 },
				f = f,
			},
			{
				"bar",
				"TailShort",
				a = { -0.05, -0.02, -0.352 },
				b = { 0.01, -0.26, -0.385 },
				w = 0.09,
				t = 0.015,
				n = { 0, 0, -1 },
				f = f,
			},
		},
	}
end

-- a band across both of a scarf's tails (unit: the torso's width) at fraction frac of their fall, band wide along the
-- tail, in finish f: the tails' ends are the long tail's (-0.12, -0.34, -0.37) and the short tail's (0.01, -0.26, -0.385)
-- from their tops (-0.07, -0.02, -0.335) and (-0.05, -0.02, -0.352), each tail as wide as TAIL_W holds, the band a little
-- in front of the tail's face
local TAIL_W = { 0.1, 0.09 }
local TAIL_TOPS = { { -0.07, -0.02, -0.335 }, { -0.05, -0.02, -0.352 } }
local TAIL_ENDS = { { -0.12, -0.34, -0.37 }, { 0.01, -0.26, -0.385 } }
local TAIL_PROUD = 0.012 -- the band's centre in front of the tail's centre plane
local function tailBand(frac, band, f)
	local out = {}
	for i, top in TAIL_TOPS do
		local e = TAIL_ENDS[i]
		local x, y, z =
			top[1] + (e[1] - top[1]) * frac,
			top[2] + (e[2] - top[2]) * frac,
			top[3] + (e[3] - top[3]) * frac - TAIL_PROUD
		local half = TAIL_W[i] / 2
		table.insert(out, {
			"bar",
			"TailBand",
			a = { x - half, y, z },
			b = { x + half, y, z },
			w = band,
			t = 0.01,
			n = { 0, 0, -1 },
			f = f,
		})
	end
	return out
end

-- a pair of chopsticks (unit: the house pair's length; X from the handles' end at -0.5 to the tips at 0.5, the pair
-- across Z as the house pair lies, resting on the table): each stick a grip, a shank and a tip tapering in width and
-- thickness; w and t the grip's width and thickness, f the finish; extra pieces after
local PAIR = 0.037 -- each stick's centre off the pair's middle: the house pair's grips and the gap between them
local function sticks(w, t, f, extra)
	local out = {}
	for _, z in { -PAIR, PAIR } do
		table.insert(out, { "box", "Grip", s = { 0.42, t, w }, p = { -0.29, t / 2, z }, f = f })
		table.insert(out, { "box", "Shank", s = { 0.29, t * 0.85, w * 0.8 }, p = { 0.065, t * 0.85 / 2, z }, f = f })
		table.insert(out, { "box", "Tip", s = { 0.29, t * 0.7, w * 0.56 }, p = { 0.355, t * 0.7 / 2, z }, f = f })
		for _, p in extra(z) do
			table.insert(out, p)
		end
	end
	return { pieces = out }
end

-- tongs (unit: the house tongs' length; X from the hinge at -0.5 to the heads at 0.5, flat on the tray): two arms side
-- by side, splaying from a hinge barrel with its pin to an open gap between the heads, each arm a shaft and a broader
-- ridged head; f the arms and the pin, ring the hinge barrel's finish; extra pieces after, given each arm's centre
-- height, its side and its centreline's z at an x (a sleeve thicker than the arm sits on the arm's underside, raised by
-- half the difference, so nothing goes under the tray)
local TONG = {
	t = 0.02, -- an arm's thickness
	shaft = 0.035,
	head = 0.05, -- the shaft's and the head's widths
	-- the centreline (x, z off the middle) from beside the hinge to the head's root and to its tip: the gap between the
	-- arms widens from the barrel to more than a head's width at the tips
	hinge = { -0.44, 0.022 },
	root = { 0.2, 0.06 },
	tip = { 0.5, 0.072 },
}
local function tongs(f, ring, extra)
	local y = TONG.t / 2 -- both arms lie on the tray
	local out = {
		{ "cyl", "Hinge", d = 0.075, h = 0.04, p = { -0.455, 0.02, 0 }, f = ring },
		{ "cyl", "Pin", d = 0.03, h = 0.048, p = { -0.455, 0.024, 0 }, f = f },
	}
	for _, side in { -1, 1 } do
		local function z(x)
			local a, b = TONG.hinge, TONG.root
			if x > b[1] then
				a, b = TONG.root, TONG.tip
			end
			return side * (a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]))
		end
		local h, r, t = TONG.hinge, TONG.root, TONG.tip
		table.insert(out, {
			"bar",
			"Shaft",
			a = { h[1], y, side * h[2] },
			b = { r[1], y, side * r[2] },
			w = TONG.shaft,
			t = TONG.t,
			n = { 0, 1, 0 },
			f = f,
		})
		table.insert(out, {
			"bar",
			"Head",
			a = { r[1], y, side * r[2] },
			b = { t[1], y, side * t[2] },
			w = TONG.head,
			t = TONG.t,
			n = { 0, 1, 0 },
			f = f,
		})
		for _, x in { 0.28, 0.35, 0.42 } do
			table.insert(
				out,
				{ "box", "Ridge", s = { 0.012, 0.006, 0.85 * TONG.head }, p = { x, TONG.t + 0.003, z(x) }, f = f }
			)
		end
		for _, p in extra(y, side, z) do
			table.insert(out, p)
		end
	end
	return { pieces = out }
end

-- a cap's curved bill (unit: the head's height; the head's axis at x = z = 0): strips fanning from a point just inside
-- the forehead out to a rounded D in front of the brow, each tip lower toward the sides and the front so the bill
-- curves down across and dips forward (each drop scaled by how far its tip stands out, so the bill meets the temples
-- under the band), and a bound edge joining the tips. y is the strips' height at the brow; c the D's centre (z), r its
-- radius; droop and dip the drops at the sides and at the front; f the finish
local function bill(y, c, r, droop, dip, f)
	local out, tips = {}, {}
	local from, to, k = -24, 204, 14 -- the D's span (degrees from +X toward the front), from the head's side to side
	local w = 2.2 * r * math.sin(math.rad(to - from) / (k - 1) / 2) -- a strip's width: the gap between tips, closed
	for i = 0, k - 1 do
		local a = math.rad(from + (to - from) * i / (k - 1))
		local x, z = r * math.cos(a), c - r * math.sin(a)
		local tip = { x, y - (droop * (x / r) ^ 2 + dip) * math.max(0, math.sin(a)), z }
		table.insert(out, { "bar", "Bill", a = { 0, y, c }, b = tip, w = w, t = 0.04, n = { 0.4 * x, 1, 0 }, f = f })
		table.insert(tips, tip)
	end
	for i = 1, k - 1 do
		table.insert(
			out,
			{ "bar", "BillEdge", a = tips[i], b = tips[i + 1], w = 0.04, t = 0.05, n = { 0, 1, 0 }, f = f }
		)
	end
	return out
end

-- n seams over a dome (unit: the head's height) from its equator at height y up to its top, d across: thin arcs, one at
-- the front's centre (a turn of 90 about Y carries the arc's +X to the front) and the rest evenly round; f the finish
local function meridians(n, y, d, f)
	local out = {}
	for i = 0, n - 1 do
		table.insert(out, {
			"arc",
			"Seam",
			p = { 0, y, 0 },
			d = d,
			from = 0,
			to = 90,
			k = 8,
			w = 0.014,
			t = 0.014,
			r = { 0, 90 + 360 * i / n, 0 },
			f = f,
		})
	end
	return out
end

-- a lightstick held by its handle's end in the fist, pointing forward and a little up (clear of the forearm over the
-- fist): a slim handle in finish handle inside a brushed-steel grip sleeve from inside the fist to the collar (the part
-- of the handle seen, so it reads against dark clothes and grounds and the head never floats), a steel collar, the
-- glowing head in finish glow with a rounded top; a steel butt cap and a wrist loop at its foot under the fist; extra
-- pieces after, given the point s along the stick (the unit: the hand's height) as a function; the glowing head
-- moves as fx says
local function lightstick(handle, glow, fx, extra)
	local grip, tilt = -0.083, math.rad(20) -- the grip a little under the fist's centre; the tilt over level
	local function at(s)
		return { 0, grip + s * math.sin(tilt), -s * math.cos(tilt) }
	end
	local out = {
		{ "rod", "Handle", a = at(-0.12), b = at(0.56), d = 0.1, f = handle },
		{ "rod", "Grip", a = at(0.3), b = at(0.56), d = 0.115, f = "Stainless" },
		{ "rod", "Butt", a = at(-0.14), b = at(-0.1), d = 0.115, f = "Stainless" },
		{ "rod", "Collar", a = at(0.56), b = at(0.6), d = 0.13, f = "Stainless" },
		{ "rod", "Glow", a = at(0.6), b = at(0.86), d = 0.17, f = glow, fx = fx },
		{ "ball", "GlowTop", d = 0.17, p = at(0.86), f = glow, fx = fx },
		{ "ring", "Loop", p = at(-0.18), d = 0.12, h = 0.025, t = 0.02, k = 8, axis = "X", f = handle },
	}
	if extra ~= nil then
		out = join(out, extra(at))
	end
	return { pieces = out }
end

-- the nacre work on a lacquer pair's grip at z: three diamonds inlaid in its top and a band
local function nacreGrip(z)
	return {
		{ "box", "Inlay", s = { 0.024, 0.004, 0.024 }, p = { -0.44, 0.032, z }, r = { 0, 45, 0 }, f = "Nacre" },
		{ "box", "Inlay", s = { 0.024, 0.004, 0.024 }, p = { -0.37, 0.032, z }, r = { 0, 45, 0 }, f = "Nacre" },
		{ "box", "Inlay", s = { 0.024, 0.004, 0.024 }, p = { -0.3, 0.032, z }, r = { 0, 45, 0 }, f = "Nacre" },
		{ "box", "Band", s = { 0.012, 0.036, 0.056 }, p = { -0.18, 0.018, z }, f = "Nacre" },
	}
end

-- one rose-of-sharon bloom of petal length len at (x, y, z), facing up: five pearl petals round a signal-red centre, a
-- celadon stem down to the wrap's mouth and a celadon leaf at its middle
local function mugunghwa(x, y, z, len)
	local out = around(5, len * 0.72, 0, { "ball", "Petal", d = len * 0.56, f = "Pearl" })
	for _, petal in out do
		petal.p = { petal.p[1] + x, y, petal.p[3] + z }
	end
	table.insert(out, { "ball", "Centre", d = len * 0.3, p = { x, y + 0.01, z }, f = "SignalRed" })
	table.insert(out, { "rod", "Stem", a = { x * 0.3, 0.125, 0 }, b = { x, y - 0.02, z }, d = 0.012, f = "Celadon" })
	table.insert(out, {
		"box",
		"Leaf",
		s = { 0.06, 0.006, 0.026 },
		p = { x * 0.65, (0.125 + y) / 2, z * 0.65 },
		r = { 0, x < 0 and 30 or -30, 0 },
		f = "Celadon",
	})
	return out
end

Catalogue.Parts = {
	-- ---------------------------------------------------------------- CHOPSTICKS (unit: the house pair's length)
	-- black lacquer, square in section, three mother-of-pearl diamonds set in each grip's top and a nacre band
	chopsticks_lacquer = sticks(0.05, 0.03, "Lacquer", nacreGrip),
	-- red lacquer, its handle end capped in black lacquer behind a fine brass line
	chopsticks_red_lacquer = sticks(0.05, 0.03, "RedLacquer", function(z)
		return {
			{ "box", "Cap", s = { 0.06, 0.034, 0.054 }, p = { -0.47, 0.017, z }, f = "Lacquer" },
			{ "box", "Line", s = { 0.008, 0.034, 0.054 }, p = { -0.43, 0.017, z }, f = "Brass" },
		}
	end),
	-- hand-forged brass, flat as Korean chopsticks are, hammer marks down each grip and two turned bands
	chopsticks_bangjja_brass = sticks(0.058, 0.02, "Brass", function(z)
		return {
			{ "box", "Mark", s = { 0.02, 0.003, 0.03 }, p = { -0.45, 0.021, z }, r = { 0, 20, 0 }, f = "BrassShade" },
			{ "box", "Mark", s = { 0.02, 0.003, 0.03 }, p = { -0.39, 0.021, z }, r = { 0, -25, 0 }, f = "BrassShade" },
			{ "box", "Mark", s = { 0.02, 0.003, 0.03 }, p = { -0.33, 0.021, z }, r = { 0, 15, 0 }, f = "BrassShade" },
			{ "box", "Band", s = { 0.01, 0.024, 0.062 }, p = { -0.2, 0.012, z }, f = "BrassShade" },
			{ "box", "Band", s = { 0.01, 0.024, 0.062 }, p = { -0.17, 0.012, z }, f = "BrassShade" },
		}
	end),
	-- matte black titanium, square in section, a steel ring at the grip and cool-white lit tips
	chopsticks_titanium_2100 = sticks(0.046, 0.03, "TitaniumBlack", function(z)
		return {
			{ "box", "Ring", s = { 0.014, 0.034, 0.05 }, p = { -0.12, 0.017, z }, f = "Stainless" },
			{ "box", "Lit", s = { 0.06, 0.023, 0.028 }, p = { 0.47, 0.0115, z }, f = "LitTip" },
		}
	end),
	-- solid gold, a crescent engraved in each grip's top and two turned bands
	gold_moon_chopsticks = sticks(0.05, 0.022, "Gold", function(z)
		return {
			{
				"arc",
				"Engraving",
				p = { -0.3, 0.0235, z },
				d = 0.044,
				from = 110,
				to = 250,
				k = 10,
				w = 0.016,
				t = 0.003,
				lune = true,
				axis = "Y",
				f = "BrassShade",
			},
			{ "box", "Band", s = { 0.01, 0.026, 0.054 }, p = { -0.18, 0.013, z }, f = "BrassShade" },
			{ "box", "Band", s = { 0.01, 0.026, 0.054 }, p = { -0.15, 0.013, z }, f = "BrassShade" },
		}
	end),
	-- black volcanic glass, square in section, a seam of cool-white light along each grip
	obsidian_chopsticks = sticks(0.046, 0.03, "Lacquer", function(z)
		return {
			{ "box", "Seam", s = { 0.4, 0.004, 0.012 }, p = { -0.29, 0.032, z }, f = "LitTip" },
			{ "box", "Ring", s = { 0.014, 0.034, 0.05 }, p = { -0.12, 0.017, z }, f = "Gold" },
		}
	end),
	-- the lacquer pair's sticks and nacre grip work, as the mesh: three nacre flowers inlaid in each grip's top and a
	-- nacre band
	chopsticks_najeon = sticks(0.05, 0.03, "Lacquer", nacreGrip),

	-- ---------------------------------------------------------------- CUP (unit: the house glass's height)
	-- a hand-beaten brass soju cup: a turned foot, straight flaring walls, a rolled lip, a shaded beaten band
	cup_brass_soju = {
		pieces = {
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.08, 0.72 }, { 0.16, 0.92 } }, f = "Brass" },
			{
				"lathe",
				"Wall",
				p = { 0, 0.16, 0 },
				steps = { { 0.2, 0.98 }, { 0.38, 1.06 }, { 0.56, 1.14 } },
				wall = 0.06,
				k = 16,
				f = "Brass",
			},
			{ "ring", "Lip", p = { 0, 0.74, 0 }, d = 1.2, h = 0.06, t = 0.08, k = 16, f = "Brass" },
			{ "ring", "Band", p = { 0, 0.45, 0 }, d = 1.12, h = 0.08, t = 0.03, k = 16, f = "BrassShade" },
			{ "liquid", "Liquid", p = { 0, 0.16, 0 }, d = 0.84, h = 0.5, f = "Liquid" },
		},
	},
	-- a squat onggi cup: an unglazed foot, a glazed body swelling and closing to a rolled rim, two scored lines
	cup_onggi_shot = {
		pieces = {
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.08, 0.7 } }, f = "OnggiClay" },
			{ "lathe", "Floor", p = { 0, 0.08, 0 }, steps = { { 0.12, 0.95 } }, f = "Onggi" },
			{
				"lathe",
				"Body",
				p = { 0, 0.08, 0 },
				steps = { { 0.15, 1 }, { 0.35, 1.12 }, { 0.55, 1.14 }, { 0.7, 1.08 } },
				wall = 0.1,
				k = 14,
				f = "Onggi",
			},
			{ "ring", "Rim", p = { 0, 0.8, 0 }, d = 1.12, h = 0.06, t = 0.1, k = 14, f = "Onggi" },
			{ "ring", "Line", p = { 0, 0.3, 0 }, d = 1.15, h = 0.025, t = 0.03, k = 14, f = "OnggiClay" },
			{ "ring", "Line", p = { 0, 0.5, 0 }, d = 1.17, h = 0.025, t = 0.03, k = 14, f = "OnggiClay" },
			{ "liquid", "Liquid", p = { 0, 0.2, 0 }, d = 0.78, h = 0.45, f = "Liquid" },
		},
	},
	-- a smoked-glass soju cup: a thick base, an eight-sided wall flaring to a lip
	cup_smoke_glass_soju = {
		pieces = {
			{ "lathe", "Base", p = { 0, 0, 0 }, steps = { { 0.2, 1 } }, f = "SmokedGlass" },
			{
				"lathe",
				"Wall",
				p = { 0, 0.2, 0 },
				steps = { { 0.35, 1.06 }, { 0.72, 1.16 } },
				wall = 0.07,
				k = 8,
				f = "SmokedGlass",
			},
			{ "ring", "Lip", p = { 0, 0.94, 0 }, d = 1.18, h = 0.04, t = 0.07, k = 8, f = "SmokedGlass" },
			{ "liquid", "Liquid", p = { 0, 0.2, 0 }, d = 0.9, h = 0.55, f = "Liquid" },
		},
	},
	-- a wide celadon makgeolli bowl: a foot ring, a bowl opening wide, a white inlaid (sanggam) band under the lip and
	-- six inlaid cloud dots round its side
	cup_celadon_makgeolli = {
		pieces = join({
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.1, 0.8 } }, f = "Celadon" },
			{ "lathe", "Floor", p = { 0, 0.1, 0 }, steps = { { 0.12, 1 } }, f = "Celadon" },
			{
				"lathe",
				"Bowl",
				p = { 0, 0.1, 0 },
				steps = { { 0.12, 1.1 }, { 0.26, 1.45 }, { 0.42, 1.7 }, { 0.56, 1.86 } },
				wall = 0.1,
				k = 18,
				f = "Celadon",
			},
			{ "ring", "Lip", p = { 0, 0.69, 0 }, d = 1.9, h = 0.05, t = 0.1, k = 18, f = "Celadon" },
			{ "ring", "Inlay", p = { 0, 0.6, 0 }, d = 1.89, h = 0.04, t = 0.03, k = 18, f = "Ceramic" },
			{ "liquid", "Liquid", p = { 0, 0.22, 0 }, d = 1.2, h = 0.38, f = "Liquid" },
		}, around(6, 0.85, 0.44, { "ball", "Cloud", d = 0.06, f = "Ceramic" })),
	},
	-- a cut-crystal tumbler: a thick base, a twelve-sided wall, a band of cuts and a fine rim
	cup_crystal_tumbler = {
		pieces = {
			{ "lathe", "Base", p = { 0, 0, 0 }, steps = { { 0.25, 1.5 } }, f = "Crystal" },
			{ "lathe", "Wall", p = { 0, 0.25, 0 }, steps = { { 0.93, 1.6 } }, wall = 0.08, k = 12, f = "Crystal" },
			{ "ring", "Cut", p = { 0, 0.5, 0 }, d = 1.66, h = 0.3, t = 0.04, k = 12, r = { 0, 15, 0 }, f = "Crystal" },
			{ "ring", "Rim", p = { 0, 1.2, 0 }, d = 1.62, h = 0.04, t = 0.06, k = 12, f = "Crystal" },
			{ "liquid", "Liquid", p = { 0, 0.25, 0 }, d = 1.4, h = 0.75, f = "Liquid" },
		},
	},
	-- a coupe: a domed foot, a stem with a knop, a solid glass base under a wide shallow bowl curving out to its gold rim
	cup_gold_rim_coupe = {
		pieces = {
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.04, 1.1 }, { 0.08, 0.6 } }, f = "Glass" },
			{ "cyl", "Stem", d = 0.14, h = 0.6, p = { 0, 0.35, 0 }, f = "Glass" },
			{ "ball", "Knop", d = 0.24, p = { 0, 0.42, 0 }, f = "Glass" },
			{ "lathe", "Seat", p = { 0, 0.65, 0 }, steps = { { 0.08, 0.7 }, { 0.14, 1 } }, f = "Glass" },
			{
				"lathe",
				"Bowl",
				p = { 0, 0.65, 0 },
				steps = {
					{ 0.08, 0.74 },
					{ 0.14, 1.1 },
					{ 0.2, 1.36 },
					{ 0.26, 1.54 },
					{ 0.32, 1.66 },
					{ 0.38, 1.74 },
				},
				wall = 0.09,
				k = 18,
				f = "Glass",
			},
			{ "ring", "Rim", p = { 0, 1.05, 0 }, d = 1.78, h = 0.04, t = 0.08, k = 18, f = "Gold" },
			{ "liquid", "Liquid", p = { 0, 0.79, 0 }, d = 1.15, h = 0.18, f = "Liquid" },
		},
	},
	-- a crystal soju cup: a thick base, a wall flaring to a gold rim, a frosted crescent moon etched on its front
	gold_moon_cup = {
		pieces = {
			{ "lathe", "Base", p = { 0, 0, 0 }, steps = { { 0.15, 0.8 } }, f = "Crystal" },
			{
				"lathe",
				"Wall",
				p = { 0, 0.15, 0 },
				steps = { { 0.4, 0.95 }, { 0.8, 1.1 } },
				wall = 0.06,
				k = 14,
				f = "Crystal",
			},
			{ "ring", "Rim", p = { 0, 0.93, 0 }, d = 1.14, h = 0.05, t = 0.07, k = 14, f = "Gold" },
			{
				"arc",
				"Etching",
				p = { 0, 0.66, -0.5 },
				d = 0.3,
				from = 100,
				to = 260,
				k = 14,
				w = 0.09,
				t = 0.03,
				lune = true,
				f = "Nacre",
			},
			{ "ball", "EtchedStar", d = 0.035, p = { 0.1, 0.7, -0.52 }, f = "Nacre" },
			{ "liquid", "Liquid", p = { 0, 0.15, 0 }, d = 0.82, h = 0.55, f = "Liquid" },
		},
	},

	-- ---------------------------------------------------------------- TONGS (unit: the house tongs' length)
	-- copper, the hinge barrel in shaded brass, a sliding brass lock clipped across both arms
	tongs_copper = tongs("Copper", "BrassShade", function(y, side, z)
		return if side < 0
			then {
				{
					"box",
					"Lock",
					s = { 0.03, 0.01, 2 * (side * z(-0.3) + TONG.shaft / 2) + 0.01 },
					p = { -0.3, TONG.t + 0.005, 0 },
					f = "BrassShade",
				},
			}
			else {}
	end),
	-- steel arms with white moonstone sleeves over each handle
	tongs_moonstone = tongs("Stainless", "Stainless", function(y, side, z)
		return {
			{
				"bar",
				"Sleeve",
				a = { -0.42, y + 0.002, z(-0.42) },
				b = { -0.1, y + 0.002, z(-0.1) },
				w = TONG.shaft + 0.01,
				t = TONG.t + 0.004,
				n = { 0, 1, 0 },
				f = "Moonstone",
			},
		}
	end),
	-- titanium, a black grip pad on each handle
	tongs_titanium = tongs("Titanium", "Titanium", function(y, side, z)
		return {
			{
				"bar",
				"Pad",
				a = { -0.38, y + 0.003, z(-0.38) },
				b = { -0.16, y + 0.003, z(-0.16) },
				w = TONG.shaft + 0.008,
				t = TONG.t + 0.006,
				n = { 0, 1, 0 },
				f = "Hood",
			},
		}
	end),
	-- gilt, two engraved bands on each handle, square to the arm
	tongs_gilt = tongs("Gold", "Gold", function(y, side, z)
		local turn = -math.deg(math.atan2(z(TONG.root[1]) - z(TONG.hinge[1]), TONG.root[1] - TONG.hinge[1]))
		return {
			{
				"box",
				"Band",
				s = { 0.012, TONG.t + 0.004, TONG.shaft + 0.008 },
				p = { -0.3, y + 0.002, z(-0.3) },
				r = { 0, turn, 0 },
				f = "BrassShade",
			},
			{
				"box",
				"Band",
				s = { 0.012, TONG.t + 0.004, TONG.shaft + 0.008 },
				p = { -0.26, y + 0.002, z(-0.26) },
				r = { 0, turn, 0 },
				f = "BrassShade",
			},
		}
	end),
	-- jade, the hinge barrel and a band on each handle in gold
	jade_tongs = tongs("Celadon", "Gold", function(y, _side, z)
		local turn = -math.deg(math.atan2(z(TONG.root[1]) - z(TONG.hinge[1]), TONG.root[1] - TONG.hinge[1]))
		return {
			{
				"box",
				"Band",
				s = { 0.014, TONG.t + 0.004, TONG.shaft + 0.008 },
				p = { -0.3, y + 0.002, z(-0.3) },
				r = { 0, turn, 0 },
				f = "Gold",
			},
		}
	end),

	-- ---------------------------------------------------------------- PLATE (unit: the house plate's width)
	-- matte black stoneware: an unglazed foot, a glazed well and rim, the rim's edge left raw
	plate_black_stoneware = {
		pieces = {
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.02, 0.6 } }, f = "StonewareClay" },
			{ "lathe", "Well", p = { 0, 0.02, 0 }, steps = { { 0.045, 0.94 } }, f = "Stoneware" },
			{ "ring", "Rim", p = { 0, 0.06, 0 }, d = 1, h = 0.03, t = 0.06, k = 20, f = "Stoneware" },
			{ "ring", "Edge", p = { 0, 0.078, 0 }, d = 1, h = 0.006, t = 0.04, k = 20, f = "StonewareClay" },
		},
	},
	-- a lobed celadon plate: ten petals round its rim, a white inlaid ring and centre in the well
	plate_celadon = {
		pieces = join({
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.02, 0.55 } }, f = "Celadon" },
			{ "lathe", "Well", p = { 0, 0.02, 0 }, steps = { { 0.045, 0.92 } }, f = "Celadon" },
			{ "ring", "Rim", p = { 0, 0.06, 0 }, d = 0.98, h = 0.03, t = 0.06, k = 20, f = "Celadon" },
			{ "ring", "Inlay", p = { 0, 0.067, 0 }, d = 0.62, h = 0.004, t = 0.02, k = 16, f = "Ceramic" },
			{ "cyl", "InlayCentre", d = 0.1, h = 0.004, p = { 0, 0.067, 0 }, f = "Ceramic" },
		}, around(10, 0.47, 0.065, { "cyl", "Petal", d = 0.1, h = 0.035, f = "Celadon" })),
	},
	-- hand-forged brass: a broad rim, turned lines in the well, hammer dimples round it
	plate_bangjja_brass = {
		pieces = join({
			{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.02, 0.6 } }, f = "Brass" },
			{ "lathe", "Well", p = { 0, 0.02, 0 }, steps = { { 0.04, 0.95 } }, f = "Brass" },
			{ "ring", "Rim", p = { 0, 0.058, 0 }, d = 1.02, h = 0.035, t = 0.07, k = 24, f = "Brass" },
			{ "ring", "Line", p = { 0, 0.062, 0 }, d = 0.8, h = 0.004, t = 0.012, k = 24, f = "BrassShade" },
			{ "ring", "Line", p = { 0, 0.062, 0 }, d = 0.5, h = 0.004, t = 0.012, k = 16, f = "BrassShade" },
		}, around(8, 0.32, 0.062, { "cyl", "Dimple", d = 0.04, h = 0.004, f = "BrassShade" })),
	},
	-- gold leaf: a gilded well and broad rim, a fine line in the well, flakes of leaf laid round it
	gold_leaf_plate = {
		pieces = join(
			{
				{ "lathe", "Foot", p = { 0, 0, 0 }, steps = { { 0.02, 0.6 } }, f = "Gold" },
				{ "lathe", "Well", p = { 0, 0.02, 0 }, steps = { { 0.04, 0.95 } }, f = "Gold" },
				{ "ring", "Rim", p = { 0, 0.058, 0 }, d = 1.02, h = 0.035, t = 0.07, k = 24, f = "Gold" },
				{ "ring", "Line", p = { 0, 0.062, 0 }, d = 0.74, h = 0.004, t = 0.012, k = 24, f = "BrassShade" },
			},
			around(10, 0.4, 0.062, { "cyl", "Flake", d = 0.05, h = 0.004, f = "Brass" }),
			around(6, 0.2, 0.062, { "cyl", "Flake", d = 0.035, h = 0.004, f = "Brass" })
		),
	},

	-- ---------------------------------------------------------------- PIN (unit: the torso's width; z out from the chest)
	-- a full moon in brass: a domed disc in a raised rim, three shaded craters
	pin_brass_moon = {
		pieces = {
			{ "cyl", "Moon", d = 0.11, h = 0.012, p = { 0, 0, -0.046 }, axis = "Z", f = "Brass" },
			{ "cyl", "Dome", d = 0.08, h = 0.006, p = { 0, 0, -0.055 }, axis = "Z", f = "Brass" },
			{ "ring", "Rim", p = { 0, 0, -0.054 }, d = 0.116, h = 0.012, t = 0.01, k = 16, axis = "Z", f = "Brass" },
			{ "cyl", "Crater", d = 0.022, h = 0.004, p = { -0.014, 0.012, -0.059 }, axis = "Z", f = "BrassShade" },
			{ "cyl", "Crater", d = 0.014, h = 0.004, p = { 0.016, -0.004, -0.059 }, axis = "Z", f = "BrassShade" },
			{ "cyl", "Crater", d = 0.01, h = 0.004, p = { -0.004, -0.018, -0.059 }, axis = "Z", f = "BrassShade" },
		},
	},
	-- an ivory enamel crescent, its outline in brass, two brass stars in its hollow; the lune's segments fine enough
	-- that its inner edge reads as a curve, not a stair, at the vitrine's scale
	pin_crescent_enamel = {
		pieces = {
			{
				"arc",
				"Crescent",
				p = { 0, 0, -0.048 },
				d = 0.12,
				from = 100,
				to = 260,
				k = 28,
				w = 0.028,
				t = 0.012,
				lune = true,
				f = "Enamel",
			},
			{
				"arc",
				"Outline",
				p = { 0, 0, -0.044 },
				d = 0.13,
				from = 96,
				to = 264,
				k = 28,
				w = 0.038,
				t = 0.008,
				lune = true,
				f = "Brass",
			},
			{ "ball", "Star", d = 0.016, p = { 0.012, 0.022, -0.048 }, f = "Brass" },
			{ "ball", "Star", d = 0.01, p = { 0.03, -0.004, -0.048 }, f = "Brass" },
		},
	},
	-- a gold crescent on a black enamel disc in a gold rim, a gold star in its hollow
	vip_crescent_pin = {
		pieces = {
			{ "cyl", "Disc", d = 0.115, h = 0.012, p = { 0, 0, -0.046 }, axis = "Z", f = "Lacquer" },
			{ "ring", "Rim", p = { 0, 0, -0.05 }, d = 0.125, h = 0.012, t = 0.008, k = 16, axis = "Z", f = "Gold" },
			{
				"arc",
				"Crescent",
				p = { 0, 0, -0.056 },
				d = 0.09,
				from = 100,
				to = 260,
				k = 20,
				w = 0.026,
				t = 0.008,
				lune = true,
				f = "Gold",
			},
			{ "ball", "Star", d = 0.014, p = { 0.016, 0.01, -0.054 }, f = "Gold" },
		},
	},
	-- UNBROKEN's pin: a graphite plate in a steel frame, the group's signal-red slash across it
	pin_unbroken = {
		pieces = {
			{ "box", "Plate", s = { 0.1, 0.12, 0.012 }, p = { 0, 0, -0.046 }, f = "Graphite" },
			{ "box", "FrameTop", s = { 0.104, 0.008, 0.016 }, p = { 0, 0.062, -0.046 }, f = "Stainless" },
			{ "box", "FrameBottom", s = { 0.104, 0.008, 0.016 }, p = { 0, -0.062, -0.046 }, f = "Stainless" },
			{
				"box",
				"FrameSide",
				s = { 0.008, 0.116, 0.016 },
				p = { 0.052, 0, -0.046 },
				mirror = true,
				f = "Stainless",
			},
			{ "box", "Slash", s = { 0.12, 0.02, 0.006 }, p = { 0, 0, -0.055 }, r = { 0, 0, 52 }, f = "SignalRed" },
		},
	},
	-- HEXA's pin: a black hexagon (three crossed plates, each a little thinner than the last), a red edge round its
	-- corners and a red centre
	pin_hexa = {
		pieces = {
			{ "box", "Hex", s = { 0.055, 0.0953, 0.012 }, p = { 0, 0, -0.046 }, f = "HexBlack" },
			{ "box", "Hex", s = { 0.055, 0.0953, 0.009 }, p = { 0, 0, -0.046 }, r = { 0, 0, 60 }, f = "HexBlack" },
			{ "box", "Hex", s = { 0.055, 0.0953, 0.006 }, p = { 0, 0, -0.046 }, r = { 0, 0, 120 }, f = "HexBlack" },
			{
				"bar",
				"Edge",
				a = { 0.055, 0, -0.054 },
				b = { 0.0275, 0.0476, -0.054 },
				w = 0.01,
				t = 0.006,
				n = { 0, 0, 1 },
				mirror = true,
				f = "HexEdge",
			},
			{
				"bar",
				"Edge",
				a = { 0.0275, 0.0476, -0.054 },
				b = { -0.0275, 0.0476, -0.054 },
				w = 0.01,
				t = 0.006,
				n = { 0, 0, 1 },
				f = "HexEdge",
			},
			{
				"bar",
				"Edge",
				a = { 0.055, 0, -0.054 },
				b = { 0.0275, -0.0476, -0.054 },
				w = 0.01,
				t = 0.006,
				n = { 0, 0, 1 },
				mirror = true,
				f = "HexEdge",
			},
			{
				"bar",
				"Edge",
				a = { 0.0275, -0.0476, -0.054 },
				b = { -0.0275, -0.0476, -0.054 },
				w = 0.01,
				t = 0.006,
				n = { 0, 0, 1 },
				f = "HexEdge",
			},
			{ "cyl", "Centre", d = 0.02, h = 0.006, p = { 0, 0, -0.055 }, axis = "Z", f = "HexEdge" },
		},
	},

	-- ---------------------------------------------------------------- NECK (unit: the torso's width; y up from its top)
	neck_scarf_oxblood = scarf("SilkOxblood"),
	neck_scarf_teal = scarf("SilkTeal"),
	neck_scarf_ivory = scarf("SilkIvory"),
	neck_scarf_royal_blue = scarf("SilkRoyal"),
	neck_scarf_signal_red = scarf("SilkSignal"),
	-- black velvet, a thin gold edge on the band's top and each tail's end
	midnight_velvet_scarf = {
		pieces = join(scarf("BlackCloth").pieces, {
			{ "ring", "Edge", p = { 0, 0.0675, 0 }, d = 0.62, h = 0.01, t = 0.012, k = 12, f = "Gold" },
		}, tailBand(1, 0.012, "Gold")),
	},
	-- a teal silk scarf, two bands of royal silk and lit violet across its tails, as the northern lights' colours
	aurora_scarf = {
		pieces = join(
			moving(scarf("SilkTeal").pieces, Catalogue.Fx.Drift, "SilkRoyal"),
			moving(tailBand(0.62, 0.05, "SilkRoyal"), Catalogue.Fx.Drift, "SilkTeal"),
			tailBand(0.85, 0.045, "VisorEdge")
		),
	},
	-- a heavy blackened chain: round the back of the neck on the shoulders, down each side of the chest to a ring
	neck_black_chain = {
		pieces = {
			{
				"links",
				"Back",
				path = { { -0.3, 0.02, 0.02 }, { -0.22, 0.02, 0.29 }, { 0, 0.02, 0.31 } },
				k = 8,
				w = 0.03,
				t = 0.012,
				n = { 0, 1, 0 },
				mirror = true,
				f = "ChainBlack",
			},
			{
				"links",
				"Front",
				path = { { -0.3, 0.02, 0.02 }, { -0.2, -0.08, -0.29 }, { 0, -0.2, -0.29 } },
				k = 10,
				w = 0.03,
				t = 0.012,
				n = { 0, 0, -1 },
				mirror = true,
				f = "ChainBlack",
			},
			{
				"ring",
				"Ring",
				p = { 0, -0.23, -0.3 },
				d = 0.06,
				h = 0.015,
				t = 0.012,
				k = 10,
				axis = "Z",
				f = "ChainBlack",
			},
		},
	},
	-- a strand of pearls: round the neck and down to a point on the chest, a larger drop pearl at the front and a brass
	-- clasp at the back
	neck_pearl_strand = {
		pieces = {
			{
				"beads",
				"Pearl",
				path = { { -0.3, 0.02, 0.02 }, { -0.2, -0.06, -0.28 }, { -0.015, -0.14, -0.29 } },
				k = 18,
				d = 0.03,
				mirror = true,
				f = "Pearl",
			},
			{
				"beads",
				"Pearl",
				path = { { -0.3, 0.025, 0.05 }, { -0.22, 0.025, 0.29 }, { -0.03, 0.025, 0.31 } },
				k = 15,
				d = 0.03,
				mirror = true,
				f = "Pearl",
			},
			{ "ball", "Drop", d = 0.045, p = { 0, -0.175, -0.3 }, f = "Pearl" },
			{ "box", "Clasp", s = { 0.035, 0.022, 0.016 }, p = { 0, 0.025, 0.31 }, f = "Brass" },
		},
	},

	-- ---------------------------------------------------------------- HEAD (unit: the head's height; y up from its top)
	-- a black six-panel cap: a band round the head from the brow, a round crown on it (a ball whose equator is the band's
	-- top and whose lower half the band and the head hide), six seams from the band to a button, and a curved bill at
	-- the brow, long and dipping forward enough that from the front it shows under the crown against the face
	head_black_cap = {
		pieces = join({
			{ "cyl", "Band", d = 1.05, h = 0.16, p = { 0, -0.195, 0 }, f = "BlackCloth" },
			{ "ball", "Crown", d = 1.05, p = { 0, -0.115, 0 }, f = "BlackCloth" },
			{ "cyl", "Button", d = 0.08, h = 0.03, p = { 0, 0.415, 0 }, f = "BlackCloth" },
		}, meridians(6, -0.115, 1.064, "Hood"), bill(-0.27, -0.45, 0.5, 0.09, 0.13, "BlackCloth")),
	},
	-- the scholar's brimmed hat in a sleek modern form: a short, nearly straight crown (radius 0.51 at its foot, y -0.2,
	-- to 0.475 at y 0.36) with a small boss up to y 0.384, a wide flat black brim, a thin brass band, and a beaded chin
	-- string each side hanging outside the head to y -1.018
	head_gat_2100 = {
		pieces = {
			{
				"lathe",
				"Crown",
				p = { 0, -0.2, 0 },
				steps = { { 0.14, 1.02 }, { 0.28, 1.0 }, { 0.42, 0.98 }, { 0.56, 0.95 } },
				f = "BlackCloth",
			},
			{ "cyl", "Boss", d = 0.14, h = 0.024, p = { 0, 0.372, 0 }, f = "BlackCloth" },
			-- a slightly oval brim 0.96 by 0.9024 in radius, dropping 0.05 from y -0.2 at its root to -0.25 at its edge:
			-- two discs offset in X make the oval
			{ "cyl", "Brim", d = 1.2, h = 0.026, p = { 0, -0.2, 0 }, f = "BlackCloth" },
			{ "cyl", "Brim", d = 1.5, h = 0.026, p = { 0, -0.225, 0 }, f = "BlackCloth" },
			{ "cyl", "Brim", d = 1.8048, h = 0.026, p = { 0.0576, -0.25, 0 }, f = "BlackCloth" },
			{ "cyl", "Brim", d = 1.8048, h = 0.026, p = { -0.0576, -0.25, 0 }, f = "BlackCloth" },
			{ "ring", "Band", p = { 0, -0.085, 0 }, d = 1.0, h = 0.08, t = 0.02, k = 16, f = "BrassShade" },
			{
				"rod",
				"String",
				a = { 0.54, -0.26, 0 },
				b = { 0.54, -1.0, 0 },
				d = 0.016,
				mirror = true,
				f = "BlackCloth",
			},
			{
				"beads",
				"Bead",
				path = { { 0.54, -0.4, 0 }, { 0.54, -1.0, 0 } },
				d = 0.036,
				k = 4,
				mirror = true,
				f = "BrassShade",
			},
		},
	},
	-- a short chef's toque in starched white, low enough for the title over it (b25-33): a plain band round the head,
	-- a wall flaring a little over it with vertical pleats standing proud of it all round, and a puffed top
	-- overhanging the pleats
	head_chefs_toque = {
		pieces = {
			{ "ring", "Band", p = { 0, -0.09, 0 }, d = 1.07, h = 0.16, t = 0.04, k = 16, f = "ToqueCloth" },
			{ "lathe", "Wall", p = { 0, -0.01, 0 }, steps = { { 0.3, 1.12 } }, wall = 0.04, k = 16, f = "ToqueCloth" },
			{
				"spokes",
				"Pleat",
				p = { 0, 0.14, 0 },
				from = 0,
				to = 337.5,
				k = 16,
				r0 = 0.53,
				r1 = 0.6,
				w = 0.035,
				t = 0.3,
				axis = "Y",
				f = "ToqueCloth",
			},
			{
				"lathe",
				"Puff",
				p = { 0, 0.29, 0 },
				steps = { { 0.05, 1.24 }, { 0.1, 1.12 }, { 0.14, 0.84 } },
				f = "ToqueCloth",
			},
		},
	},
	-- a charcoal wool beret, worn tilted to one side, a bound edge and a short stalk on top
	head_charcoal_beret = {
		pieces = {
			{
				"lathe",
				"Crown",
				p = { 0.04, -0.1, 0 },
				r = { 0, 0, -10 },
				steps = { { 0.06, 1.06 }, { 0.12, 1.2 }, { 0.18, 1.22 }, { 0.22, 1.1 }, { 0.25, 0.8 } },
				f = "Wool",
			},
			{ "ring", "Edge", p = { 0, -0.12, 0 }, d = 1.06, h = 0.05, t = 0.03, k = 16, f = "Wool" },
			{ "cyl", "Stalk", d = 0.05, h = 0.07, p = { 0.065, 0.17, 0 }, r = { 0, 0, -10 }, f = "Wool" },
		},
	},
	-- a black club visor: a headband round the front and sides, a wide brim with a lit violet edge
	head_club_visor = {
		pieces = {
			{
				"arc",
				"Band",
				p = { 0, -0.14, 0 },
				d = 1.08,
				from = -30,
				to = 210,
				k = 16,
				w = 0.03,
				t = 0.14,
				axis = "Y",
				f = "Hood",
			},
			{ "cyl", "Brim", d = 0.7, h = 0.03, p = { 0, -0.2, -0.62 }, r = { -12, 0, 0 }, f = "Hood" },
			{
				"arc",
				"Edge",
				p = { 0, -0.2, -0.62 },
				d = 0.72,
				from = 30,
				to = 150,
				k = 10,
				w = 0.025,
				t = 0.032,
				axis = "Y",
				r = { -12, 0, 0 },
				f = "VisorEdge",
			},
		},
	},
	-- a DJ headset over the head: a padded band from ear to ear, a steel yoke each side holding a closed cup with its
	-- cushion and a steel ring
	head_dj_headset = {
		pieces = {
			{ "arc", "Band", p = { 0, -0.5, 0 }, d = 1.16, from = 10, to = 170, k = 14, w = 0.06, t = 0.1, f = "Hood" },
			{ "arc", "Pad", p = { 0, -0.5, 0 }, d = 1.06, from = 40, to = 140, k = 10, w = 0.04, t = 0.08, f = "Wool" },
			{ "box", "Yoke", s = { 0.04, 0.08, 0.46 }, p = { 0.58, -0.36, 0 }, mirror = true, f = "Stainless" },
			{ "cyl", "Cup", d = 0.42, h = 0.12, p = { 0.56, -0.55, 0 }, axis = "X", mirror = true, f = "Hood" },
			{ "cyl", "Cushion", d = 0.44, h = 0.06, p = { 0.5, -0.55, 0 }, axis = "X", mirror = true, f = "Wool" },
			{
				"ring",
				"Ring",
				p = { 0.63, -0.55, 0 },
				d = 0.36,
				h = 0.03,
				t = 0.04,
				k = 14,
				axis = "X",
				mirror = true,
				f = "Stainless",
			},
		},
	},
	-- a halo: a thin lit ring floating over the crown with a softer glass ring round it
	moon_halo = {
		pieces = {
			{
				"ring",
				"Halo",
				p = { 0, 0.3, 0 },
				d = 0.9,
				h = 0.025,
				t = 0.03,
				k = 20,
				f = "LitTip",
				fx = Catalogue.Fx.Breathe,
			},
			{ "ring", "Soft", p = { 0, 0.3, 0 }, d = 1, h = 0.02, t = 0.07, k = 20, f = "Glass" },
		},
	},

	-- ---------------------------------------------------------------- FACE (unit: the head's height; z out from its front)
	-- round glasses: tinted lenses in thin brass rims, a brass bridge over the nose, temples back to the ears
	face_round_tinted = {
		pieces = {
			{
				"cyl",
				"Lens",
				d = 0.26,
				h = 0.015,
				p = { 0.17, 0.06, -0.05 },
				axis = "Z",
				mirror = true,
				f = "TintLens",
			},
			{
				"ring",
				"Rim",
				p = { 0.17, 0.06, -0.05 },
				d = 0.29,
				h = 0.03,
				t = 0.025,
				k = 16,
				axis = "Z",
				mirror = true,
				f = "Brass",
			},
			{
				"arc",
				"Bridge",
				p = { 0, 0.07, -0.05 },
				d = 0.1,
				from = 20,
				to = 160,
				k = 6,
				w = 0.02,
				t = 0.02,
				f = "Brass",
			},
			{
				"bar",
				"Hinge",
				a = { 0.31, 0.06, -0.05 },
				b = { 0.52, 0.06, 0 },
				w = 0.02,
				t = 0.015,
				n = { 0, 0, -1 },
				mirror = true,
				f = "Brass",
			},
			{
				"bar",
				"Temple",
				a = { 0.52, 0.06, 0 },
				b = { 0.52, 0.04, 0.5 },
				w = 0.02,
				t = 0.015,
				n = { 1, 0, 0 },
				mirror = true,
				f = "Brass",
			},
			{ "ball", "NosePad", d = 0.03, p = { 0.06, -0.02, -0.02 }, mirror = true, f = "Glass" },
		},
	},
	-- one-piece shield shades wrapping the face: a dark mirror shield under a steel brow bar, black temples
	face_shield_shades_2100 = {
		pieces = {
			{
				"arc",
				"Shield",
				p = { 0, 0.06, 0.5 },
				d = 1.12,
				from = 30,
				to = 150,
				k = 12,
				w = 0.02,
				t = 0.2,
				axis = "Y",
				f = "ShieldLens",
			},
			{
				"arc",
				"Brow",
				p = { 0, 0.175, 0.5 },
				d = 1.14,
				from = 28,
				to = 152,
				k = 12,
				w = 0.03,
				t = 0.03,
				axis = "Y",
				f = "Stainless",
			},
			{
				"bar",
				"Temple",
				a = { 0.49, 0.12, 0.22 },
				b = { 0.53, 0.1, 0.55 },
				w = 0.04,
				t = 0.02,
				n = { 1, 0, 0 },
				mirror = true,
				f = "Hood",
			},
		},
	},
	-- round mirrored lenses in gold rims on gold temples, a glint of cool-white light and its cross on each lens
	starlight_shades = {
		pieces = {
			{
				"cyl",
				"Lens",
				d = 0.27,
				h = 0.015,
				p = { 0.17, 0.06, -0.05 },
				axis = "Z",
				mirror = true,
				f = "ShieldLens",
			},
			{
				"ring",
				"Rim",
				p = { 0.17, 0.06, -0.05 },
				d = 0.3,
				h = 0.03,
				t = 0.025,
				k = 16,
				axis = "Z",
				mirror = true,
				f = "Gold",
			},
			{
				"arc",
				"Bridge",
				p = { 0, 0.07, -0.05 },
				d = 0.1,
				from = 20,
				to = 160,
				k = 6,
				w = 0.02,
				t = 0.02,
				f = "Gold",
			},
			{
				"bar",
				"Hinge",
				a = { 0.31, 0.06, -0.05 },
				b = { 0.52, 0.06, 0 },
				w = 0.02,
				t = 0.015,
				n = { 0, 0, -1 },
				mirror = true,
				f = "Gold",
			},
			{
				"bar",
				"Temple",
				a = { 0.52, 0.06, 0 },
				b = { 0.52, 0.04, 0.5 },
				w = 0.02,
				t = 0.015,
				n = { 1, 0, 0 },
				mirror = true,
				f = "Gold",
			},
			{ "ball", "Glint", d = 0.02, p = { 0.24, 0.12, -0.066 }, mirror = true, f = "LitTip" },
			{ "box", "GlintLine", s = { 0.07, 0.006, 0.004 }, p = { 0.24, 0.12, -0.066 }, mirror = true, f = "LitTip" },
			{ "box", "GlintLine", s = { 0.006, 0.07, 0.004 }, p = { 0.24, 0.12, -0.066 }, mirror = true, f = "LitTip" },
		},
	},
	-- HEXA's mask (as HEXA wears it): six black facets rising from a hexagon's corners to a raised centre over the eyes,
	-- a red edge round the corners
	face_hexa_mask = {
		pieces = {
			{
				"tri",
				"Facet",
				a = { 0.5, 0.08, -0.05 },
				b = { 0.25, 0.513, -0.05 },
				c = { 0, 0.08, -0.19 },
				t = 0.03,
				mirror = true,
				f = "HexBlack",
			},
			{
				"tri",
				"Facet",
				a = { 0.25, 0.513, -0.05 },
				b = { -0.25, 0.513, -0.05 },
				c = { 0, 0.08, -0.19 },
				t = 0.03,
				f = "HexBlack",
			},
			{
				"tri",
				"Facet",
				a = { 0.5, 0.08, -0.05 },
				b = { 0.25, -0.353, -0.05 },
				c = { 0, 0.08, -0.19 },
				t = 0.03,
				mirror = true,
				f = "HexBlack",
			},
			{
				"tri",
				"Facet",
				a = { 0.25, -0.353, -0.05 },
				b = { -0.25, -0.353, -0.05 },
				c = { 0, 0.08, -0.19 },
				t = 0.03,
				f = "HexBlack",
			},
			{
				"bar",
				"Edge",
				a = { 0.5, 0.08, -0.05 },
				b = { 0.25, 0.513, -0.05 },
				w = 0.05,
				t = 0.03,
				n = { 0, 0, -1 },
				mirror = true,
				f = "HexEdge",
			},
			{
				"bar",
				"Edge",
				a = { 0.25, 0.513, -0.05 },
				b = { -0.25, 0.513, -0.05 },
				w = 0.05,
				t = 0.03,
				n = { 0, 0, -1 },
				f = "HexEdge",
			},
			{
				"bar",
				"Edge",
				a = { 0.5, 0.08, -0.05 },
				b = { 0.25, -0.353, -0.05 },
				w = 0.05,
				t = 0.03,
				n = { 0, 0, -1 },
				mirror = true,
				f = "HexEdge",
			},
			{
				"bar",
				"Edge",
				a = { 0.25, -0.353, -0.05 },
				b = { -0.25, -0.353, -0.05 },
				w = 0.05,
				t = 0.03,
				n = { 0, 0, -1 },
				f = "HexEdge",
			},
		},
	},

	-- ---------------------------------------------------------------- POCKET (unit: the torso's width; z out from the chest)
	-- a moonstone bead knot on the pocket's welt, a signal-red silk tassel hanging from it
	pocket_norigae_charm = {
		pieces = {
			-- hanging straight down on the centre line z -0.075: a moonstone cord loop, bead and knot, a signal-red
			-- tassel head wrapped in two moonstone rings, its skirt flaring below
			{ "rod", "Cord", a = { -0.02, 0.02, -0.075 }, b = { -0.02, -0.045, -0.075 }, d = 0.008, f = "Moonstone" },
			{ "rod", "Cord", a = { 0.02, 0.02, -0.075 }, b = { 0.02, -0.045, -0.075 }, d = 0.008, f = "Moonstone" },
			{ "rod", "Cord", a = { -0.02, 0.02, -0.075 }, b = { 0.02, 0.02, -0.075 }, d = 0.008, f = "Moonstone" },
			{ "ball", "Bead", d = 0.034, p = { 0, -0.066, -0.075 }, f = "Moonstone" },
			{ "ball", "Knot", d = 0.068, p = { 0, -0.118, -0.075 }, f = "Moonstone" },
			{ "ball", "Head", d = 0.037, p = { 0, -0.178, -0.075 }, f = "SignalRed" },
			{ "ring", "Wrap", p = { 0, -0.196, -0.075 }, d = 0.04, h = 0.004, t = 0.005, k = 8, f = "Moonstone" },
			{ "ring", "Wrap", p = { 0, -0.201, -0.075 }, d = 0.04, h = 0.004, t = 0.005, k = 8, f = "Moonstone" },
			{
				"lathe",
				"Skirt",
				p = { 0, -0.2, -0.075 },
				r = { 180, 0, 0 },
				steps = { { 0.04, 0.03 }, { 0.085, 0.042 }, { 0.125, 0.054 } },
				f = "SignalRed",
			},
		},
	},
	-- UMBRA's teal silk square in a three-point fold over the pocket's welt, the middle point piped in gold
	pocket_umbra_square = {
		pieces = {
			{ "box", "Welt", s = { 0.2, 0.012, 0.012 }, p = { 0, 0, -0.036 }, f = "Lacquer" },
			{ "box", "Fold", s = { 0.17, 0.03, 0.01 }, p = { 0, 0.012, -0.045 }, f = "SilkTeal" },
			{
				"tri",
				"Point",
				a = { -0.08, 0, -0.046 },
				b = { -0.02, 0, -0.046 },
				c = { -0.055, 0.08, -0.046 },
				t = 0.008,
				f = "SilkTeal",
			},
			{
				"tri",
				"Point",
				a = { 0.02, 0, -0.046 },
				b = { 0.08, 0, -0.046 },
				c = { 0.055, 0.07, -0.046 },
				t = 0.008,
				f = "SilkTeal",
			},
			{
				"tri",
				"Point",
				a = { -0.03, 0, -0.05 },
				b = { 0.04, 0, -0.05 },
				c = { 0, 0.1, -0.05 },
				t = 0.008,
				f = "SilkTeal",
			},
			{
				"bar",
				"Piping",
				a = { -0.03, 0, -0.058 },
				b = { 0, 0.1, -0.058 },
				w = 0.006,
				t = 0.004,
				n = { 0, 0, -1 },
				f = "Gold",
			},
			{
				"bar",
				"Piping",
				a = { 0, 0.1, -0.058 },
				b = { 0.04, 0, -0.058 },
				w = 0.006,
				t = 0.004,
				n = { 0, 0, -1 },
				f = "Gold",
			},
		},
	},

	-- ---------------------------------------------------------------- HAND (unit: the hand's height, in the left fist)
	-- a folding brass fan held half open from its rivet in the fist, its plane facing out to the side, opening from
	-- straight down to forward: two guard sticks, shaded inner sticks, a pleated brass leaf over their outer part
	hand_brass_fan = {
		pieces = {
			{
				"spokes",
				"Guard",
				p = { 0, -0.08, 0 },
				from = 2,
				to = 98,
				k = 2,
				r0 = 0,
				r1 = 0.76,
				w = 0.045,
				t = 0.03,
				axis = "X",
				f = "Brass",
			},
			{
				"spokes",
				"Stick",
				p = { 0, -0.08, 0 },
				from = 12,
				to = 88,
				k = 7,
				r0 = 0.05,
				r1 = 0.45,
				w = 0.03,
				t = 0.012,
				axis = "X",
				f = "BrassShade",
			},
			{
				"spokes",
				"Leaf",
				p = { 0, -0.08, 0 },
				from = 5,
				to = 95,
				k = 12,
				r0 = 0.42,
				r1 = 0.75,
				w = 0.12,
				t = 0.015,
				pleat = 10,
				axis = "X",
				f = "Brass",
			},
			{ "cyl", "Rivet", d = 0.06, h = 0.07, p = { 0, -0.08, 0 }, axis = "X", f = "BrassShade" },
		},
	},
	-- a folding fan held as the brass fan is, black sticks under a pleated leaf lit violet, a steel rivet
	neon_fan = {
		pieces = {
			{
				"spokes",
				"Guard",
				p = { 0, -0.08, 0 },
				from = 2,
				to = 98,
				k = 2,
				r0 = 0,
				r1 = 0.76,
				w = 0.045,
				t = 0.03,
				axis = "X",
				f = "Hood",
			},
			{
				"spokes",
				"Stick",
				p = { 0, -0.08, 0 },
				from = 12,
				to = 88,
				k = 7,
				r0 = 0.05,
				r1 = 0.45,
				w = 0.03,
				t = 0.012,
				axis = "X",
				f = "Hood",
			},
			{
				"spokes",
				"Leaf",
				p = { 0, -0.08, 0 },
				from = 5,
				to = 95,
				k = 12,
				r0 = 0.42,
				r1 = 0.75,
				w = 0.12,
				t = 0.015,
				pleat = 10,
				axis = "X",
				f = "VisorEdge",
			},
			{ "cyl", "Rivet", d = 0.06, h = 0.07, p = { 0, -0.08, 0 }, axis = "X", f = "Stainless" },
		},
	},
	-- a furled black umbrella carried as a cane, reaching toward the floor: a walnut crook over the fist, a brass collar,
	-- the furled canopy tapering down, its strap and snap, a black shaft and the brass tip
	-- white rose-of-sharon blooms in a black cloth wrap, held by the stems in the fist, pointing forward and a little
	-- up: a pearl bloom each with a signal-red centre
	hand_mugunghwa_bouquet = (function()
		-- a black cloth wrap coning from 0.006 radius at y -0.215 to 0.093 at 0.125, a ribbon ring round it, three pearl
		-- blooms and a bud above, celadon stems and leaves
		local out = {
			{
				"lathe",
				"Wrap",
				p = { 0, -0.215, 0 },
				steps = { { 0.085, 0.034 }, { 0.17, 0.078 }, { 0.255, 0.119 }, { 0.34, 0.163 } },
				f = "BlackCloth",
			},
			{ "ring", "Ribbon", p = { 0, -0.075, 0 }, d = 0.09, h = 0.03, t = 0.008, k = 12, f = "BlackCloth" },
		}
		out = join(
			out,
			mugunghwa(0, 0.415, -0.035, 0.22),
			mugunghwa(-0.125, 0.335, 0.035, 0.21),
			mugunghwa(0.12, 0.315, 0.02, 0.21)
		)
		table.insert(out, { "ball", "Bud", d = 0.05, p = { 0.045, 0.43, 0.085 }, f = "Pearl" })
		table.insert(
			out,
			{ "rod", "Stem", a = { 0.015, 0.125, 0 }, b = { 0.045, 0.41, 0.085 }, d = 0.012, f = "Celadon" }
		)
		return { pieces = out }
	end)(),
	hand_terrace_umbrella = {
		pieces = {
			{
				"arc",
				"Crook",
				p = { 0, 0.1, -0.075 },
				d = 0.2,
				from = 45,
				to = 270,
				k = 10,
				w = 0.045,
				t = 0.045,
				axis = "X",
				f = "Walnut",
			},
			{ "cyl", "Grip", d = 0.05, h = 0.22, p = { 0, 0, 0 }, f = "Walnut" },
			{ "cyl", "Collar", d = 0.065, h = 0.03, p = { 0, -0.125, 0 }, f = "Brass" },
			{
				"lathe",
				"Canopy",
				p = { 0, -0.14, 0 },
				r = { 180, 0, 0 },
				steps = { { 0.1, 0.09 }, { 0.45, 0.14 }, { 0.95, 0.12 }, { 1.25, 0.07 }, { 1.38, 0.03 } },
				f = "BlackCloth",
			},
			{ "ring", "Strap", p = { 0, -0.7, 0 }, d = 0.14, h = 0.05, t = 0.02, k = 10, f = "BlackCloth" },
			{ "cyl", "Snap", d = 0.035, h = 0.01, p = { 0, -0.7, -0.072 }, axis = "Z", f = "Brass" },
			{ "rod", "Shaft", a = { 0, -1.52, 0 }, b = { 0, -1.56, 0 }, d = 0.03, f = "Hood" },
			{ "cyl", "Tip", d = 0.035, h = 0.04, p = { 0, -1.58, 0 }, f = "Brass" },
		},
	},
	-- UNBROKEN's lightstick held by its handle's end in the fist, pointing forward and a little up (clear of the forearm
	-- over the fist): a slim graphite handle in a brushed-steel grip sleeve from inside the fist to the collar (the part
	-- of the handle seen, so it reads against dark clothes and grounds and the head never floats), a steel collar, the
	-- signal-red glowing head with a rounded top; a steel butt cap and a wrist loop at its foot under the fist
	hand_unbroken_lightstick = lightstick("Graphite", "SignalGlow", Catalogue.Fx.Pulse),
	-- a lightstick of the same build in black lacquer with a cool-white lit head inside a clear crystal shell, rings of
	-- lit violet round the shell
	holo_lightstick = lightstick("Lacquer", "LitTip", Catalogue.Fx.Shimmer, function(at)
		return {
			{ "rod", "Shell", a = at(0.6), b = at(0.86), d = 0.21, f = "Crystal" },
			{
				"ring",
				"Halo",
				p = at(0.66),
				d = 0.25,
				h = 0.02,
				t = 0.02,
				k = 10,
				axis = "Z",
				r = { -20, 0, 0 },
				f = "VisorEdge",
				fx = Catalogue.Fx.Shimmer,
			},
			{
				"ring",
				"Halo",
				p = at(0.8),
				d = 0.25,
				h = 0.02,
				t = 0.02,
				k = 10,
				axis = "Z",
				r = { -20, 0, 0 },
				f = "VisorEdge",
				fx = Catalogue.Fx.Shimmer,
			},
		}
	end),
	-- a paper umbrella furled and carried as a cane with a red paper lantern hanging from its tip on a gold cord: a
	-- walnut crook, a brass collar, the furled canopy in nacre, a gold cord and cap, the lantern lit from within
	lantern_umbrella = {
		pieces = {
			{
				"arc",
				"Crook",
				p = { 0, 0.1, -0.075 },
				d = 0.2,
				from = 45,
				to = 270,
				k = 10,
				w = 0.045,
				t = 0.045,
				axis = "X",
				f = "Walnut",
			},
			{ "cyl", "Grip", d = 0.05, h = 0.22, p = { 0, 0, 0 }, f = "Walnut" },
			{ "cyl", "Collar", d = 0.065, h = 0.03, p = { 0, -0.125, 0 }, f = "Brass" },
			{
				"lathe",
				"Canopy",
				p = { 0, -0.14, 0 },
				r = { 180, 0, 0 },
				steps = { { 0.1, 0.09 }, { 0.3, 0.14 }, { 0.6, 0.12 }, { 0.78, 0.07 }, { 0.86, 0.03 } },
				f = "Nacre",
			},
			{ "ring", "Strap", p = { 0, -0.45, 0 }, d = 0.14, h = 0.05, t = 0.02, k = 10, f = "Gold" },
			{ "cyl", "Tip", d = 0.035, h = 0.04, p = { 0, -1.02, 0 }, f = "Brass" },
			{ "rod", "Cord", a = { 0, -1.04, 0 }, b = { 0, -1.12, 0 }, d = 0.012, f = "Gold" },
			{ "cyl", "LanternCap", d = 0.09, h = 0.025, p = { 0, -1.13, 0 }, f = "Gold" },
			{
				"lathe",
				"Lantern",
				p = { 0, -1.47, 0 },
				steps = { { 0.03, 0.12 }, { 0.12, 0.22 }, { 0.22, 0.24 }, { 0.3, 0.2 }, { 0.34, 0.1 } },
				f = "SignalGlow",
			},
			{ "cyl", "LanternBase", d = 0.09, h = 0.025, p = { 0, -1.48, 0 }, f = "Gold" },
			{ "rod", "Tassel", a = { 0, -1.49, 0 }, b = { 0, -1.58, 0 }, d = 0.02, f = "SignalRed" },
		},
	},
}

-- the animation each MOVE and EMOTE item plays, by item id: a name in Kit.ClubLife.Anim (the dances, with their beats
-- in DanceBeats) or in Kit.Profile.Emotes (the emotes), where its uploaded id lives (studio/anim/out/Shop)
Catalogue.Anims = {
	move_tutting = "Tutting",
	move_waacking = "Waacking",
	move_shuffle_kick = "ShuffleKick",
	move_heel_turn = "HeelTurn",
	move_steel_stomp = "SteelStomp",
	move_hardstyle_kick = "HardstyleKick",
	emote_finger_heart = "FingerHeart",
	emote_cap_flick = "CapFlick",
	emote_deep_bow = "DeepBow",
	emote_cheers_to_all = "CheersToAll",
}

-- the DANCE panel tab each MOVE item sits on among the free dances, by item id (brief 25 answer 4, "Mixed in by
-- style"): a Kit.Emotes.DanceTabs key, written out because this module requires nothing; ServerScriptService.DalbitPlayer.Emotes
-- (EmoteList.shop) checks each against the tabs when it publishes
Catalogue.Style = {
	move_tutting = "Club",
	move_waacking = "Club",
	move_heel_turn = "Club",
	move_steel_stomp = "Club",
	move_shuffle_kick = "Hard",
	move_hardstyle_kick = "Hard",
}

-- every item in the panel's order: by slot (Slots), then as decision 25 lists them
Catalogue.List = {
	-- CHOPSTICKS (table flair)
	{
		id = "chopsticks_lacquer",
		name = "LACQUER CHOPSTICKS",
		slot = "CHOPSTICKS",
		price = 150,
		look = "black lacquer, mother-of-pearl inlay",
	},
	{
		id = "chopsticks_red_lacquer",
		name = "RED LACQUER",
		slot = "CHOPSTICKS",
		price = 150,
		look = "red lacquer chopsticks",
	},
	{
		id = "chopsticks_bangjja_brass",
		name = "BANGJJA BRASS SET",
		slot = "CHOPSTICKS",
		price = 200,
		look = "hand-forged brass chopsticks and spoon",
	},
	{
		id = "chopsticks_najeon",
		name = "NAJEON CHOPSTICKS",
		slot = "CHOPSTICKS",
		price = 300,
		new = "2026-11",
		boutique = false,
		look = "black lacquer, nacre inlay",
	},
	{
		id = "chopsticks_titanium_2100",
		name = "TITANIUM 2100",
		slot = "CHOPSTICKS",
		price = 300,
		look = "matte black titanium, lit tips",
	},
	{
		id = "gold_moon_chopsticks",
		name = "GOLD MOON CHOPSTICKS",
		slot = "CHOPSTICKS",
		sale = Catalogue.Sale.Vip,
		look = "solid gold chopsticks, an engraved crescent",
	},
	{
		id = "obsidian_chopsticks",
		name = "OBSIDIAN CHOPSTICKS",
		slot = "CHOPSTICKS",
		sale = Catalogue.Sale.Robux,
		look = "black volcanic glass chopsticks, a lit seam",
	},
	-- CUP (table flair)
	{ id = "cup_brass_soju", name = "BRASS SOJU CUP", slot = "CUP", price = 150, look = "brass soju cup" },
	{ id = "cup_onggi_shot", name = "ONGGI SHOT CUP", slot = "CUP", price = 150, look = "onggi earthenware shot cup" },
	{
		id = "cup_smoke_glass_soju",
		name = "SMOKE GLASS SOJU CUP",
		slot = "CUP",
		price = 200,
		look = "smoked glass soju cup",
	},
	{
		id = "cup_celadon_makgeolli",
		name = "CELADON MAKGEOLLI BOWL",
		slot = "CUP",
		price = 200,
		look = "celadon makgeolli bowl",
	},
	{ id = "cup_crystal_tumbler", name = "CRYSTAL TUMBLER", slot = "CUP", price = 250, look = "cut crystal tumbler" },
	{ id = "cup_gold_rim_coupe", name = "GOLD-RIM COUPE", slot = "CUP", price = 250, look = "coupe with a gold rim" },
	{
		id = "gold_moon_cup",
		name = "GOLD MOON CUP",
		slot = "CUP",
		sale = Catalogue.Sale.Vip,
		look = "crystal soju cup, a gold rim, an etched moon",
	},
	-- TONGS (table flair)
	{ id = "tongs_copper", name = "COPPER TONGS", slot = "TONGS", price = 100, look = "copper grill tongs" },
	{
		id = "tongs_moonstone",
		name = "MOONSTONE TONGS",
		slot = "TONGS",
		price = 150,
		look = "tongs with white stone handles",
	},
	{ id = "tongs_titanium", name = "TITANIUM TONGS", slot = "TONGS", price = 200, look = "titanium tongs" },
	{ id = "tongs_gilt", name = "GILT TONGS", slot = "TONGS", price = 300, look = "gilt tongs" },
	{ id = "jade_tongs", name = "JADE TONGS", slot = "TONGS", sale = Catalogue.Sale.Robux, look = "jade grill tongs" },
	-- PLATE (table flair)
	{
		id = "plate_black_stoneware",
		name = "BLACK STONEWARE",
		slot = "PLATE",
		price = 150,
		look = "black stoneware plate",
	},
	{ id = "plate_celadon", name = "CELADON", slot = "PLATE", price = 250, look = "celadon plate" },
	{
		id = "plate_bangjja_brass",
		name = "BANGJJA BRASS",
		slot = "PLATE",
		price = 300,
		look = "hand-forged brass plate",
	},
	{
		id = "gold_leaf_plate",
		name = "GOLD-LEAF GRILL PLATE",
		slot = "PLATE",
		sale = Catalogue.Sale.Robux,
		look = "gold leaf grill plate",
	},
	-- PIN (wearable)
	{ id = "pin_brass_moon", name = "BRASS MOON PIN", slot = "PIN", price = 200, look = "brass moon pin" },
	{ id = "pin_crescent_enamel", name = "CRESCENT ENAMEL", slot = "PIN", price = 200, look = "enamel crescent pin" },
	{ id = "pin_unbroken", name = "UNBROKEN PIN", slot = "PIN", price = 250, look = "graphite and red UNBROKEN pin" },
	{ id = "pin_hexa", name = "HEXA PIN", slot = "PIN", price = 250, look = "HEXA's pin" },
	{
		id = "vip_crescent_pin",
		name = "VIP CRESCENT PIN",
		slot = "PIN",
		sale = Catalogue.Sale.Vip,
		look = "gold crescent on black enamel",
	},
	-- NECK (wearable)
	{ id = "neck_scarf_oxblood", name = "OXBLOOD SILK SCARF", slot = "NECK", price = 300, look = "oxblood silk scarf" },
	{ id = "neck_scarf_teal", name = "TEAL SILK SCARF", slot = "NECK", price = 300, look = "teal silk scarf" },
	{ id = "neck_scarf_ivory", name = "IVORY SILK SCARF", slot = "NECK", price = 300, look = "ivory silk scarf" },
	{
		id = "neck_scarf_royal_blue",
		name = "ROYAL BLUE SILK SCARF",
		slot = "NECK",
		price = 300,
		look = "royal blue silk scarf",
	},
	{
		id = "neck_scarf_signal_red",
		name = "SIGNAL RED SILK SCARF",
		slot = "NECK",
		price = 300,
		look = "signal red silk scarf",
	},
	{ id = "neck_black_chain", name = "BLACK CHAIN", slot = "NECK", price = 350, look = "black chain" },
	{ id = "neck_pearl_strand", name = "PEARL STRAND", slot = "NECK", price = 400, look = "pearl strand" },
	{
		id = "midnight_velvet_scarf",
		name = "MIDNIGHT VELVET SCARF",
		slot = "NECK",
		sale = Catalogue.Sale.Vip,
		look = "black velvet scarf, a thin gold edge",
	},
	{
		id = "aurora_scarf",
		name = "AURORA SCARF",
		slot = "NECK",
		sale = Catalogue.Sale.Robux,
		look = "silk scarf in the northern lights' colours",
	},
	-- HEAD (wearable)
	{ id = "head_black_cap", name = "BLACK CAP", slot = "HEAD", price = 250, look = "black cap" },
	{
		id = "head_chefs_toque",
		name = "CHEF'S TOQUE",
		slot = "HEAD",
		price = 300,
		look = "chef's toque, worn off shift",
	},
	{
		id = "head_gat_2100",
		name = "GAT 2100",
		slot = "HEAD",
		price = 450,
		new = "2026-11",
		boutique = false,
		look = "black brimmed hat",
	},
	{ id = "head_charcoal_beret", name = "CHARCOAL BERET", slot = "HEAD", price = 300, look = "charcoal beret" },
	{ id = "head_club_visor", name = "CLUB VISOR", slot = "HEAD", price = 400, look = "black visor, violet edge" },
	{ id = "head_dj_headset", name = "DJ HEADSET", slot = "HEAD", price = 400, look = "DJ headset" },
	{
		id = "moon_halo",
		name = "MOON HALO",
		slot = "HEAD",
		sale = Catalogue.Sale.Robux,
		look = "a softly glowing ring above the head",
	},
	-- FACE (wearable)
	{
		id = "face_round_tinted",
		name = "ROUND TINTED GLASSES",
		slot = "FACE",
		price = 300,
		look = "round tinted glasses",
	},
	{
		id = "face_shield_shades_2100",
		name = "2100 SHIELD SHADES",
		slot = "FACE",
		price = 400,
		look = "one-piece shield shades",
	},
	{ id = "face_hexa_mask", name = "HEXA MASK", slot = "FACE", price = 600, look = "HEXA's mask" },
	{
		id = "starlight_shades",
		name = "STARLIGHT SHADES",
		slot = "FACE",
		sale = Catalogue.Sale.Robux,
		look = "mirrored lenses with a glint",
	},
	-- POCKET (wearable)
	{
		id = "pocket_umbra_square",
		name = "UMBRA POCKET SQUARE",
		slot = "POCKET",
		price = 250,
		look = "UMBRA pocket square",
	},
	{
		id = "pocket_norigae_charm",
		name = "NORIGAE CHARM",
		slot = "POCKET",
		price = 250,
		new = "2026-11",
		boutique = false,
		look = "moonstone bead knot, signal red tassel",
	},
	-- HAND (wearable)
	{
		id = "hand_mugunghwa_bouquet",
		name = "MUGUNGHWA BOUQUET",
		slot = "HAND",
		price = 350,
		new = "2026-11",
		boutique = false,
		look = "white rose-of-sharon in black wrap",
	},
	{ id = "hand_brass_fan", name = "BRASS FAN", slot = "HAND", price = 300, look = "brass fan" },
	{
		id = "hand_terrace_umbrella",
		name = "TERRACE UMBRELLA",
		slot = "HAND",
		price = 300,
		look = "black umbrella, brass tip",
	},
	{
		id = "hand_unbroken_lightstick",
		name = "UNBROKEN LIGHTSTICK",
		slot = "HAND",
		price = 500,
		look = "signal red lightstick, glows on the beat in ECLIPSE",
	},
	{
		id = "neon_fan",
		name = "NEON FAN",
		slot = "HAND",
		sale = Catalogue.Sale.Robux,
		look = "fan with a lit violet leaf",
	},
	{
		id = "holo_lightstick",
		name = "HOLO LIGHTSTICK",
		slot = "HAND",
		sale = Catalogue.Sale.Robux,
		look = "shimmering lightstick, pulses on the beat in ECLIPSE",
	},
	{
		id = "lantern_umbrella",
		name = "LANTERN UMBRELLA",
		slot = "HAND",
		sale = Catalogue.Sale.Robux,
		look = "paper umbrella with a glowing paper lantern",
	},
	-- MOVE (dances, the user's upload flow)
	{ id = "move_tutting", name = "TUTTING", slot = "MOVE", price = 300, look = "tutting" },
	{ id = "move_waacking", name = "WAACKING", slot = "MOVE", price = 300, look = "waacking" },
	{ id = "move_shuffle_kick", name = "SHUFFLE KICK", slot = "MOVE", price = 300, look = "shuffle kick" },
	{ id = "move_heel_turn", name = "HEEL TURN", slot = "MOVE", price = 300, look = "heel turn" },
	{
		id = "move_steel_stomp",
		name = "STEEL STOMP",
		slot = "MOVE",
		price = 300,
		look = "UNBROKEN-style point choreography",
	},
	{ id = "move_hardstyle_kick", name = "HARDSTYLE KICK", slot = "MOVE", price = 300, look = "hardstyle kick" },
	-- EMOTE (the user's upload flow)
	{ id = "emote_finger_heart", name = "FINGER HEART", slot = "EMOTE", price = 300, look = "finger heart" },
	{ id = "emote_cap_flick", name = "CAP FLICK", slot = "EMOTE", price = 300, look = "a soju bottle-cap flick" },
	{ id = "emote_deep_bow", name = "DEEP BOW", slot = "EMOTE", price = 300, look = "deep bow" },
	{ id = "emote_cheers_to_all", name = "CHEERS TO ALL", slot = "EMOTE", price = 300, look = "cheers to all" },
	-- TITLE, bought
	{ id = "title_regular", name = "REGULAR", slot = "TITLE", price = 150 },
	{ id = "title_night_owl", name = "NIGHT OWL", slot = "TITLE", price = 300 },
	{ id = "title_gourmet", name = "GOURMET", slot = "TITLE", price = 300 },
	{ id = "title_high_roller", name = "HIGH ROLLER", slot = "TITLE", price = 600 },
	{ id = "title_vip", name = "VIP", slot = "TITLE", sale = Catalogue.Sale.Vip },
	-- TITLE, earned, not sold
	{ id = "title_grill_master", name = "GRILL MASTER", slot = "TITLE", earn = { stat = "perfectPieces", at = 100 } },
	-- at is #Kit.Food.Wraps.Classics, written out because this module requires nothing (the wrap_rules test asserts they agree)
	{ id = "title_ssam_master", name = "SSAM MASTER", slot = "TITLE", earn = { stat = "wrapsFound", at = 20 } },
	{
		id = "title_head_chef",
		name = "HEAD CHEF",
		slot = "TITLE",
		earn = { any = { { shifts = "Cook", at = 25 }, { stat = "perfectDishes", at = 40 } } },
	},
	{ id = "title_barkeep", name = "BARKEEP", slot = "TITLE", earn = { stat = "drinksMixed", at = 50 } },
	{ id = "title_maitre_d", name = "MAITRE D'", slot = "TITLE", earn = { stat = "guestsSeated", at = 100 } },
	{ id = "title_selecta", name = "SELECTA", slot = "TITLE", earn = { shifts = "Dj", at = 10 } },
	{ id = "title_headliner", name = "HEADLINER", slot = "TITLE", earn = { stat = "greatSets", at = 10 } },
	{ id = "title_floor_captain", name = "FLOOR CAPTAIN", slot = "TITLE", earn = { shifts = "Server", at = 30 } },
	{ id = "title_pass_master", name = "PASS MASTER", slot = "TITLE", earn = { shifts = "Pass", at = 30 } },
	{ id = "title_door_captain", name = "DOOR CAPTAIN", slot = "TITLE", earn = { shifts = "Security", at = 30 } },
	{ id = "title_coat_keeper", name = "COAT KEEPER", slot = "TITLE", earn = { shifts = "CoatCheck", at = 30 } },
	{ id = "title_vip_concierge", name = "VIP CONCIERGE", slot = "TITLE", earn = { shifts = "VipHost", at = 30 } },
	{ id = "title_umbra_initiate", name = "UMBRA INITIATE", slot = "TITLE", earn = { flag = "umbra" } },
	{ id = "title_steel", name = "STEEL", slot = "TITLE", earn = { cards = "UNBROKEN" } },
	{ id = "title_starstruck", name = "STARSTRUCK", slot = "TITLE", earn = { met = "all" } },
	{
		id = "title_cloud_watcher",
		name = "CLOUD WATCHER",
		slot = "TITLE",
		earn = { stat = "skyGardenNights", at = 10 },
	},
	{ id = "title_local", name = "LOCAL", slot = "TITLE", earn = { stat = "nightsOut", at = 30 } },
	{ id = "title_full_table", name = "FULL TABLE", slot = "TITLE", earn = { best = "toastTable", at = 6 } },
}

-- whether an item is new in the month with this key ("YYYY-MM"; a nil item is not)
function Catalogue.isNew(item: { new: string? }?, monthKey: string): boolean
	return item ~= nil and item.new ~= nil and item.new == monthKey
end

-- whether the boutique's cases hold an item (every item does unless its `boutique` is false; a nil item does not)
function Catalogue.inBoutique(item: { boutique: boolean? }?): boolean
	return item ~= nil and item.boutique ~= false
end

-- every item by its id, each with `order`, its place in List
Catalogue.Items = {}
do
	local slots = {}
	for _, slot in Catalogue.Slots do
		slots[slot] = true
	end
	for slot in Catalogue.Played do
		assert(slots[slot], "Catalogue.Played: no slot " .. slot)
	end
	assert(slots[Catalogue.Title], "Catalogue.Title: no slot " .. Catalogue.Title)
	local saleKinds = {}
	for _, kind in Catalogue.Sale do
		saleKinds[kind] = true
	end
	for order, item in Catalogue.List do
		assert(string.match(item.id, "^[a-z][a-z0-9_]*$"), "Catalogue: id not lower_snake: " .. item.id)
		assert(Catalogue.Items[item.id] == nil, "Catalogue: id twice: " .. item.id)
		assert(slots[item.slot], "Catalogue." .. item.id .. ": no slot " .. tostring(item.slot))
		assert(item.name == string.upper(item.name), "Catalogue." .. item.id .. ": name not in capitals")
		local ways = (if item.price ~= nil then 1 else 0)
			+ (if item.earn ~= nil then 1 else 0)
			+ (if item.sale ~= nil then 1 else 0)
		assert(ways == 1, "Catalogue." .. item.id .. ": exactly one of a price, an earn rule and a sale")
		assert(
			item.sale == nil or saleKinds[item.sale] == true,
			"Catalogue." .. item.id .. ": no sale kind " .. tostring(item.sale)
		)
		assert(item.earn == nil or item.slot == Catalogue.Title, "Catalogue." .. item.id .. ": only titles are earned")
		assert(
			item.new == nil or string.match(item.new, "^%d%d%d%d%-%d%d$") ~= nil,
			"Catalogue." .. item.id .. ": new is not a YYYY-MM month key"
		)
		item.order = order
		Catalogue.Items[item.id] = item
	end
	-- every MOVE item has a style, and only MOVE items have one
	for _, item in Catalogue.List do
		assert(
			(item.slot == "MOVE") == (Catalogue.Style[item.id] ~= nil),
			"Catalogue.Style: " .. item.id .. (if item.slot == "MOVE" then " has no style" else " is not a MOVE")
		)
	end
	for id in Catalogue.Style do
		assert(Catalogue.Items[id], "Catalogue.Style: no item " .. id)
	end
end

return Catalogue
