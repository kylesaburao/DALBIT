-- Offline tests for the food server's 6b3 hooks (interfaces.md "6b3" C1, C6, C7): FoodWire (sayOnce, the drinks' hooks
-- with the late FoodBus.postJob and the player-only spill, the stew's water, the grate's SwapGrate job: a due grate
-- posts a job at its Grill spot and keeps its id, its JobDone swaps the grate; a job it did not post is ignored) and
-- SettingSpots' extents (an Open table's Spots folder gets its class, Pivot and Size; a grill table's class comes from
-- Tables, its extent square on the plate's axes at the identity frame and a turned one) and a place's spots moving with
-- it (SWITCH within a table and across tables: the new seat's spots, none left behind, the Cup's Spot).
-- Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/food_wire.luau
-- The values are the tests' own (not Kit's), worked out by hand. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local BuildingFrame = require("../../../../build/BuildingFrame")
local FoodWire = require("../FoodWire")
local PourRules = require("../PourRules")
local SettingSpots = require("../SettingSpots")
local Stew = require("../../../ReplicatedStorage/DalbitFood/Stew")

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
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- a warn that records what it was given
local function recorder(): ({ string }, (string) -> ())
	local said = {}
	return said, function(message: string)
		table.insert(said, message)
	end
end

-- ---------------------------------------------------------------- sayOnce
test("sayOnce: a reason warns once; another reason warns again", function()
	local said, warn = recorder()
	local say = FoodWire.sayOnce(warn)
	say("a", "first")
	say("a", "again")
	say("b", "other")
	eq(#said, 2, "warnings")
	eq(said[1], "first", "the first")
	eq(said[2], "other", "the other reason")
end)

-- ---------------------------------------------------------------- the drinks' hooks
local PLAYER = { Name = "Player1" }
local PLAYER_CHAR = { Name = "Player1Char" }
local NPC_CHAR = { Name = "Npc" }
local function playerOf(char: any): any
	return if char == PLAYER_CHAR then PLAYER else nil
end

test("noteSpill: a player's character notes their meal; an NPC's model is skipped quietly", function()
	local said, warn = recorder()
	local noted = {}
	local hooks = FoodWire.drinkHooks({
		bus = {},
		playerOf = playerOf,
		noteSpill = function(player: any): number?
			table.insert(noted, player)
			return #noted
		end,
		douse = function(_key: string): boolean
			return false
		end,
		stewWater = function(_key: string): boolean
			return false
		end,
		say = FoodWire.sayOnce(warn),
	})
	hooks.noteSpill(NPC_CHAR)
	eq(#noted, 0, "an NPC's spill")
	hooks.noteSpill(PLAYER_CHAR)
	eq(#noted, 1, "a player's spill")
	eq(noted[1], PLAYER, "noted for the player")
	eq(#said, 0, "no warnings")
end)

test("noteSpill: with no FoodMeals hook a player's spill warns once", function()
	local said, warn = recorder()
	local hooks = FoodWire.drinkHooks({
		bus = {},
		playerOf = playerOf,
		douse = function(_key: string): boolean
			return false
		end,
		stewWater = function(_key: string): boolean
			return false
		end,
		say = FoodWire.sayOnce(warn),
	})
	hooks.noteSpill(PLAYER_CHAR)
	hooks.noteSpill(PLAYER_CHAR)
	eq(#said, 1, "one warning")
end)

test("douse and stewWater: the hooks are the game's functions, called with the table key", function()
	local doused, watered = {}, {}
	local hooks = FoodWire.drinkHooks({
		bus = {},
		playerOf = playerOf,
		douse = function(key: string): boolean
			table.insert(doused, key)
			return true
		end,
		stewWater = function(key: string): boolean
			table.insert(watered, key)
			return false
		end,
		say = FoodWire.sayOnce(function() end),
	})
	eq(hooks.douse("T1"), true, "the grill's answer")
	eq(hooks.stewWater("T2"), false, "the pot's answer")
	eq(doused[1], "T1", "the grill got the key")
	eq(watered[1], "T2", "the pot got the key")
end)

test("postJob: read at each call; unset warns once; the id passes on unchanged, a number (C6)", function()
	local said, warn = recorder()
	local bus: any = {}
	local hooks = FoodWire.drinkHooks({
		bus = bus,
		playerOf = playerOf,
		douse = function(_key: string): boolean
			return false
		end,
		stewWater = function(_key: string): boolean
			return false
		end,
		say = FoodWire.sayOnce(warn),
	})
	eq(hooks.postJob("WipeSpill", "T1", "Drink_1"), nil, "no bus yet")
	eq(hooks.postJob("WipeSpill", "T1", "Drink_1"), nil, "still none")
	eq(#said, 1, "one warning")
	local got = {}
	bus.postJob = function(kind: string, key: string, spot: string?, _opts: any): number?
		table.insert(got, { kind, key, spot })
		return 7
	end
	eq(hooks.postJob("WipeSpill", "T1", "Drink_1"), 7, "the id, as Service's job.id")
	eq(got[1][1], "WipeSpill", "kind")
	eq(got[1][2], "T1", "key")
	eq(got[1][3], "Drink_1", "spot")
end)

test("poured: PourRules.HOOK.poured names it and drinkHooks passes d.poured through under that name", function()
	-- catches a missing HOOK name (EatDrinks.setHooks would warn "no hook") and a dep that never reaches the drink hooks
	eq(PourRules.HOOK.poured, "poured", "the hook's name")
	local got = {}
	local hooks: any = FoodWire.drinkHooks({
		douse = function()
			return false
		end,
		bus = {},
		playerOf = playerOf,
		stewWater = function(_key: string): boolean
			return false
		end,
		poured = function(char: any, target: any)
			table.insert(got, { char, target })
		end,
		say = FoodWire.sayOnce(function(_message: string) end),
	})
	hooks[PourRules.HOOK.poured](PLAYER_CHAR, NPC_CHAR)
	eq(#got, 1, "the dep ran")
	eq(got[1][1], PLAYER_CHAR, "char")
	eq(got[1][2], NPC_CHAR, "target")
end)

-- ---------------------------------------------------------------- the grate's job (SwapGrate)
local function grateWorld(ids: { [string]: number? })
	local said, warn = recorder()
	local posted, swapped = {}, {}
	local bus: any = {
		postJob = function(k: string, key: string, spot: string?, _opts: any): number?
			table.insert(posted, { k, key, spot })
			return ids[key]
		end,
	}
	local say = FoodWire.sayOnce(warn)
	local g = FoodWire.grateSwap({
		post = FoodWire.poster(bus, say),
		kind = "SwapGrate",
		spotId = "GrillSpot",
		swap = function(key: string): boolean
			table.insert(swapped, key)
			return key ~= "Gone"
		end,
		say = say,
	})
	return g, posted, swapped, said
end

test("grateSwap: a due grate posts a SwapGrate at its Grill spot; a repost keeps the new id", function()
	local ids: { [string]: number? } = { G1 = 4 }
	local g, posted, swapped, said = grateWorld(ids)
	g.due("G1")
	eq(#posted, 1, "one post")
	eq(posted[1][1], "SwapGrate", "kind")
	eq(posted[1][2], "G1", "key")
	eq(posted[1][3], "GrillSpot", "the Grill spot")
	ids.G1 = 6 -- Life dropped job 4; the next dirty grate posts job 6
	g.due("G1")
	eq(#posted, 2, "posted again")
	eq(g.done({ kind = "SwapGrate", key = "G1", spot = "GrillSpot", id = 4 }), false, "the dropped job is not open")
	eq(g.done({ kind = "SwapGrate", key = "G1", spot = "GrillSpot", id = 6 }), true, "the new job swaps")
	eq(#swapped, 1, "one swap")
	eq(#said, 1, "the dropped job's end warned")
end)

test("grateSwap: JobDone for its SwapGrate swaps that grill's grate; another kind does not", function()
	local g, _, swapped, said = grateWorld({ G1 = 4 })
	g.due("G1")
	eq(g.done({ kind = "ReplaceWater", key = "G1", spot = "Bottle", id = 4 }), false, "not the grate's")
	eq(g.done(nil), false, "no record")
	eq(#said, 0, "another kind is quiet")
	eq(g.done({ kind = "SwapGrate", key = "G1", spot = "GrillSpot", id = 4 }), true, "swapped")
	eq(swapped[1], "G1", "at its grill")
	eq(g.done({ kind = "SwapGrate", key = "G1", spot = "GrillSpot", id = 4 }), false, "closed: not twice")
	eq(#swapped, 1, "only the open SwapGrate")
end)

test("grateSwap: a SwapGrate it did not post is ignored, warned once", function()
	local g, _, swapped, said = grateWorld({ G1 = 4 })
	g.due("G1")
	eq(g.done({ kind = "SwapGrate", key = "G2", id = 9 }), false, "unknown key")
	eq(g.done({ kind = "SwapGrate", key = "G1", id = 7 }), false, "another id")
	eq(#swapped, 0, "nothing swapped")
	eq(#said, 1, "one warning")
	eq(g.done({ kind = "SwapGrate", key = "G1", id = 4 }), true, "its own still swaps")
end)

test("grateSwap: nobody to take it, or a gone grill, each warn once", function()
	local g, posted, _, said = grateWorld({ Gone = 2 })
	g.due("G1")
	g.due("G1")
	eq(#posted, 2, "tried each time")
	eq(#said, 1, "nobody took it: warned once")
	eq(g.done({ kind = "SwapGrate", key = "G1", id = 1 }), false, "no job kept")
	eq(#said, 2, "an unknown job warned")
	g.due("Gone")
	eq(g.done({ kind = "SwapGrate", key = "Gone", id = 2 }), false, "a gone grill")
	eq(#said, 3, "warned")
end)

-- ---------------------------------------------------------------- the stew's water
local STEW_CFG = { Spoonfuls = 8, LossEvery = 60, WaterAdds = 2 }
local LEVELS = { "Full", "Half", "Empty" }
local LEVEL = "Level"
local function stewWorld(pots: { [string]: { any } }, at: number)
	local attrs: { [any]: { [string]: any } } = {}
	local water = FoodWire.stewWater({
		potsAt = function(key: string): { any }
			return pots[key] or {}
		end,
		read = function(entry: any): { [string]: any }
			return attrs[entry] or {}
		end,
		write = function(entry: any, a: { [string]: any })
			local cur = attrs[entry] or {}
			for k, v in a do
				cur[k] = v
			end
			attrs[entry] = cur
		end,
		Stew = Stew,
		cfg = STEW_CFG,
		levels = LEVELS,
		levelFor = function(levels: { string }, eaten: number): string
			return if eaten <= 0 then levels[1] else levels[2]
		end,
		levelAttr = LEVEL,
		now = function(): number
			return at
		end,
	})
	return water, attrs
end

test("stewWater: a pot with 4 spoonfuls left takes 2 more and shows its level; no pot is false", function()
	local pot = {}
	local water, attrs = stewWorld({ T1 = { pot } }, 100)
	local p = Stew.new(100, STEW_CFG)
	p.level = 4
	attrs[pot] = Stew.encode(p)
	eq(water("T1"), true, "took the splash")
	local after = Stew.decode(attrs[pot]) :: any
	eq(after.level, 6, "spoonfuls after")
	eq(attrs[pot][LEVEL], LEVELS[2], "its level shows part eaten")
	eq(water("T2"), false, "no pot at T2")
end)

test("stewWater: a scorched pot refuses the water", function()
	local pot = {}
	local water, attrs = stewWorld({ T1 = { pot } }, 100)
	local p = Stew.new(100, STEW_CFG)
	p.level, p.scorched = 0, true
	attrs[pot] = Stew.encode(p)
	eq(water("T1"), false, "scorched")
	eq(attrs[pot][LEVEL], nil, "no level written")
end)

-- ---------------------------------------------------------------- SettingSpots' extents
local CLASS = { Assigned = "Assigned", Open = "Open" }
local SPOTS = {
	CLASS = CLASS,
	KIND = { Grill = "Grill" },
	ATTR = { Capacity = "Capacity", Kind = "SpotKind", Pivot = "Pivot", Size = "Size", Class = "Class", Seat = "Seat" },
}
-- plain stand-ins for Vector3.new and CFrame.fromMatrix
local GEOM = {
	vec = function(x: number, y: number, z: number): any
		return { X = x, Y = y, Z = z }
	end,
	frame = function(at: any, right: any, up: any): any
		return { at = at, right = right, up = up }
	end,
}
-- the identity frame (today's) and a turned, raised one (the test's own numbers)
local IDENTITY = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
local TURNED = { plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local function spotsWorld(
	classes: { [string]: string },
	boxes: { [string]: any },
	anchors: { [string]: any },
	frame: any?
)
	local extents, spots = {}, {}
	local m = {
		Spots = SPOTS,
		Geom = GEOM,
		BuildingFrame = BuildingFrame,
		Kit = { Food = { Spot = { Capacity = { Grill = 4 } } }, Building = frame or IDENTITY },
		Tables = {
			classOf = function(key: string): string?
				return classes[key]
			end,
			boxOf = function(key: string): any
				return boxes[key]
			end,
			surface = function()
				return nil
			end,
			anchorOf = function(key: string): any
				return anchors[key]
			end,
			-- a grill's cooking plane: its centre, radius and half extents
			plane = function(_key: string): (any, number, any)
				return { at = "plane" }, 1, { X = 1, Y = 0.5 }
			end,
			grillOf = function(_key: string): any
				return nil
			end,
		},
		TableItems = {
			spotsExtent = function(key: string, pivot: any, size: any, class: string?)
				extents[key] = { pivot = pivot, size = size, class = class }
			end,
			spot = function(key: string, spotId: string, attrs: { [string]: any })
				spots[key .. "/" .. spotId] = attrs
			end,
		},
	}
	return m, extents, spots
end
-- a Part standing 3 studs tall with its centre at y 1.5 (its top at 3), and an Attachment on it
local function partAnchor(): any
	local part = {
		Position = { Y = 1.5 },
		Size = { Y = 3 },
		IsA = function(_self: any, class: string): boolean
			return class == "BasePart"
		end,
	}
	return { Parent = part, WorldPosition = { Y = 3.2 } }
end

test("open: an Open table gets CLASS.Open, a Pivot on its top and its width and depth", function()
	local box = { cx = 10, cz = -4, ax = 0, az = 1, hx = 2, hz = 1.5 }
	local m, extents = spotsWorld({ Hall_1 = CLASS.Open }, { Hall_1 = box }, { Hall_1 = partAnchor() })
	local ok, why = SettingSpots.open(m, "Hall_1")
	eq(ok, true, "written")
	eq(why, nil, "no reason")
	local e = extents.Hall_1
	eq(e.class, CLASS.Open, "class")
	eq(e.pivot.at.X, 10, "pivot x")
	eq(e.pivot.at.Y, 3, "pivot y: the Part's top")
	eq(e.pivot.at.Z, -4, "pivot z")
	eq(e.pivot.right.Z, 1, "turned as the surface")
	eq(e.pivot.up.Y, 1, "Y up")
	eq(e.size.X, 4, "width")
	eq(e.size.Y, 0, "flat")
	eq(e.size.Z, 3, "depth")
end)

test("open: an anchor with no Part is a point at its own height; a key with no surface is refused", function()
	local box = { cx = 1, cz = 2, ax = 1, az = 0, hx = 0, hz = 0 }
	local anchor = {
		Parent = {
			IsA = function(_self: any, _class: string): boolean
				return false
			end,
		},
		WorldPosition = { Y = 5 },
	}
	local m, extents = spotsWorld({ Lawn_1 = CLASS.Open }, { Lawn_1 = box }, { Lawn_1 = anchor })
	eq((SettingSpots.open(m, "Lawn_1")), true, "written")
	eq(extents.Lawn_1.pivot.at.Y, 5, "the anchor's height")
	eq(extents.Lawn_1.size.X, 0, "a point")
	local ok, why = SettingSpots.open(m, "Nowhere")
	eq(ok, false, "no surface")
	eq(type(why), "string", "a reason")
	eq(extents.Nowhere, nil, "nothing written")
end)

test("table: a grill table's extent takes its class from Tables", function()
	local m, extents, spots = spotsWorld({ GrillTable_1 = CLASS.Assigned }, {}, {})
	SettingSpots.table(m, "GrillTable_1", GEOM.vec(0, 2, 0), 3)
	eq(extents.GrillTable_1.class, CLASS.Assigned, "class")
	local grill = spots["GrillTable_1/Grill"]
	eq(grill ~= nil, true, "the Grill spot")
	eq(grill.Class, CLASS.Assigned, "the Grill spot's class")
	eq(grill.Size.X, 2, "the plane's width")
	eq(extents.GrillTable_1.size.X, 6, "the seats' reach across")
	eq(extents.GrillTable_1.pivot.at.Y, 2, "pivot at the centre")
	local right = extents.GrillTable_1.pivot.right
	eq(right.X == 1 and right.Y == 0 and right.Z == 0, true, "the identity frame: the extent's right is world X")
end)

test("table: on a turned frame the extent is square on the plate's axes", function()
	local m, extents = spotsWorld({ GrillTable_1 = CLASS.Assigned }, {}, {}, TURNED)
	SettingSpots.table(m, "GrillTable_1", GEOM.vec(0, 2, 0), 3)
	local right = extents.GrillTable_1.pivot.right
	local x, y, z = BuildingFrame.worldVectorToPlate(TURNED, right.X, right.Y, right.Z)
	eq(math.abs(x - 1) < 1e-9 and math.abs(y) < 1e-9 and z == 0, true, "the right is plate x")
	eq(math.abs(right.X - 1) > 0.1, true, "turned off world X")
end)

-- ---------------------------------------------------------------- a place's spots moving with it (SWITCH)
local PLACE_KIND = { Plate = "Plate", Drink = "Drink", Rest = "Rest", Dip = "Dip" }
local PLACE_SPOTS = {
	CLASS = CLASS,
	KIND = PLACE_KIND,
	ATTR = {
		Capacity = "Capacity",
		Kind = "SpotKind",
		Pivot = "Pivot",
		Size = "Size",
		Class = "Class",
		Seat = "Seat",
		Spot = "Spot",
	},
}
local PIVOT = "Pivot" -- the entries' Pivot attribute (Kit.Food.Detail.Attr.Pivot's stand-in)
-- a table's spots by key and id, and the attributes TableItems.set wrote on each entry
local function placeWorld()
	local spots: { [string]: { [string]: any } } = {}
	local set: { [any]: { [string]: any } } = {}
	local m = {
		Spots = PLACE_SPOTS,
		Geom = GEOM,
		Kit = {
			Food = {
				Spot = { Capacity = { Plate = 6, Drink = 1, Rest = 2, Dip = 3 } },
				Detail = { Attr = { Pivot = PIVOT } },
			},
		},
		Tables = {
			classOf = function(_key: string): string?
				return CLASS.Assigned
			end,
		},
		FoodModels = {
			footprint = function(_recipe: string): number
				return 0.5
			end,
		},
		SettingModels = {
			half = function(_recipe: string): (number, number)
				return 0.4, 0.2
			end,
		},
		TableItems = {
			spot = function(key: string, spotId: string, attrs: { [string]: any })
				local into = spots[key] or {}
				spots[key] = into
				into[spotId] = attrs
			end,
			unspot = function(key: string, spotId: string?)
				local of = spots[key]
				if of ~= nil and spotId ~= nil then
					of[spotId] = nil
				end
			end,
			set = function(entry: any, attrs: { [string]: any })
				set[entry] = attrs
			end,
		},
	}
	return m, spots, set
end
-- a setting folder named for its table, and an entry in it with a Pivot (a plain string standing in for a CFrame)
local function folder(key: string): any
	return { Name = key }
end
local function entry(name: string, parent: any, pivot: string): any
	local attrs = { [PIVOT] = pivot }
	return {
		Name = name,
		Parent = parent,
		GetAttribute = function(_self: any, attr: string): any
			return attrs[attr]
		end,
		SetAttribute = function(_self: any, attr: string, value: any)
			attrs[attr] = value
		end,
	}
end
-- a place laid at seat on the table of folder f, at pivots tagged at (the four slots' Pivots "<at>/<slot>")
local function placeAt(f: any, at: string): { [string]: any }
	return {
		Plate = entry("7", f, at .. "/Plate"),
		Chopsticks = entry("8", f, at .. "/Utensils"),
		Cup = entry("9", f, at .. "/Cup"),
		Dish = entry("10", f, at .. "/Dish"),
	}
end
-- the place's entries relaid as Setting's relay does: each Pivot the new seat's, and into the new table's folder
local function relaid(place: { [string]: any }, f: any, at: string)
	for slot, e in place do
		local name = if slot == "Chopsticks" then "Utensils" else slot
		e:SetAttribute(PIVOT, at .. "/" .. name)
		e.Parent = f
	end
end
local PLACE_IDS = { Plate = "Plate_7", Drink = "Drink_7", Rest = "Rest_7", Dip = "Dip_7" }
local function count(of: { [string]: any }?): number
	local n = 0
	if of == nil then
		return n
	end
	for _ in of do
		n += 1
	end
	return n
end

test("move: SWITCH within a table takes the place's four spots to the new seat", function()
	local m, spots, set = placeWorld()
	local seat3, seat5 = { Name = "Seat3" }, { Name = "Seat5" }
	local t1 = folder("GrillTable_1")
	local place = placeAt(t1, "s3")
	SettingSpots.place(m, "GrillTable_1", seat3, place)
	eq(spots.GrillTable_1[PLACE_IDS.Plate].Seat, seat3, "laid at seat 3")
	relaid(place, t1, "s5")
	SettingSpots.move(m, "GrillTable_1", "GrillTable_1", seat5, place)
	local of = spots.GrillTable_1
	eq(count(of), 4, "the place's four spots, none left behind")
	eq(of[PLACE_IDS.Plate].Pivot, "s5/Plate", "Plate at the new seat")
	eq(of[PLACE_IDS.Drink].Pivot, "s5/Cup", "Drink at the new seat")
	eq(of[PLACE_IDS.Rest].Pivot, "s5/Utensils", "Rest at the new seat")
	eq(of[PLACE_IDS.Dip].Pivot, "s5/Dish", "Dip at the new seat")
	for kind, id in PLACE_IDS do
		eq(of[id].Seat, seat5, kind .. " names seat 5")
	end
	eq(set[place.Cup].Spot, PLACE_IDS.Drink, "the Cup stands on its Drink spot")
end)

test("move: SWITCH across tables leaves no spot at the old table and lays them at the new one", function()
	local m, spots, set = placeWorld()
	local seat2, seat4 = { Name = "Seat2" }, { Name = "Seat4" }
	local a, b = folder("GrillTable_1"), folder("GrillTable_14")
	local place = placeAt(a, "a2")
	SettingSpots.place(m, "GrillTable_1", seat2, place)
	relaid(place, b, "b4")
	SettingSpots.move(m, "GrillTable_1", "GrillTable_14", seat4, place)
	eq(count(spots.GrillTable_1), 0, "none at the old table")
	local of = spots.GrillTable_14
	eq(count(of), 4, "four at the new table")
	eq(of[PLACE_IDS.Plate].Pivot, "b4/Plate", "Plate at the new seat")
	eq(of[PLACE_IDS.Drink].Pivot, "b4/Cup", "Drink at the new seat")
	for kind, id in PLACE_IDS do
		eq(of[id].Seat, seat4, kind .. " names seat 4")
	end
	eq(set[place.Cup].Spot, PLACE_IDS.Drink, "the Cup stands on its Drink spot")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
