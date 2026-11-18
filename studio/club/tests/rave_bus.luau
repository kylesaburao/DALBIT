--!strict
-- Offline tests for ECLIPSE's rave, one part of the set rave.luau's header names: the cones, the leases, headDown
-- beside PREV's ClubRig, and the room's fields on a scripted bus (SPLIT's ClubRig under the same bus too), on the mock
-- rig (RaveRoblox and RaveMock) through RaveSuite's runner. Run from the repo root:
--     sh studio/club/tests/rave_bus.sh
-- It prints one line per test and ends with its totals; it exits with an error when a test fails.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")
local RaveRoblox = require("./RaveRoblox")
local ClubRave = require("../client/ClubRave")
local ClubWarn = require("../client/ClubWarn")
local RaveShow = require("../client/RaveShow")
local TrackData = require("../client/Show/TrackData")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local rigSrc = suite.rigSrc
local raveSrc = suite.raveSrc
local prevSrc = suite.prevSrc
local splitSrc = suite.splitSrc
local test = suite.test
local truthy = suite.truthy
local near = suite.near
local Kit = suite.Kit
local CLIENT = suite.CLIENT
local data = RaveRoblox.data
local fmt = RaveRoblox.fmt
local methods = RaveRoblox.methods
local new = RaveRoblox.new
local put = RaveRoblox.put
local v3 = RaveRoblox.v3
local Vector3 = RaveRoblox.Vector3
local cframe = RaveRoblox.cframe
local TRACK_CLUB = mock.TRACK_CLUB
local TRACK_HARD = mock.TRACK_HARD
local RIG_ATTRS = mock.RIG_ATTRS
local LED_WHITE = mock.LED_WHITE
local ROOM_TILES = mock.ROOM_TILES
local world, run = mock.world, mock.run
local DT, play = mock.DT, mock.play
local FRAMES = mock.FRAMES
local writes = mock.writes
local baseWrites = mock.baseWrites
local sameLogs = mock.sameLogs
local withHeads = mock.withHeads
local FLASH_HEADS = mock.FLASH_HEADS
local clearBus = mock.clearBus
local withPoses = mock.withPoses
local hasPoses = mock.hasPoses
local openLog, closeLog = mock.openLog, mock.closeLog
local keepAny = RaveRoblox.keepAny

test("cones off: ClubRig's pars at Rave and Event are today's ClubRig's levels (the accent's colours aside)", function()
	local parLevels = RaveRoblox.targetFilter(function(target: string): boolean
		return string.find(target, "%.Pars%.") ~= nil and string.find(target, "%.Color$") == nil
	end)
	for _, opts in
		{
			{ track = TRACK_HARD, tempo = 120, conesOff = true },
			{ track = TRACK_CLUB, tempo = 120, event = true, conesOff = true },
		}
	do
		local base = parLevels(baseWrites(opts, parLevels))
		truthy(#base > 0, "the base wrote no par")
		local now = parLevels(writes(opts, { "ClubRig", "RaveRig" }, nil, parLevels))
		sameLogs(now, base, opts.event and "Event" or "Rave")
	end
end)

test("cones off: the floods dark and still at Club, Rave, Event and Normal; the DJ front light RaveRig's", function()
	local onHead = RaveRoblox.onTarget("%.Heads%.")
	local onDjFront = RaveRoblox.targetFilter(function(target: string): boolean
		return string.find(target, "DjFront", 1, true) ~= nil
	end)
	truthy(
		type(CLIENT.RaveCone_Enabled) == "boolean" and CLIENT.RaveCone_Floods == #Kit.Detail.HALO_FLOODS,
		"Kit's switch"
	)
	for _, opts in
		{
			{ track = TRACK_CLUB, floods = true, conesOff = true },
			{ track = TRACK_HARD, tempo = 120, floods = true, conesOff = true },
			{ track = TRACK_CLUB, event = true, floods = true, conesOff = true },
			{ track = TRACK_CLUB, calm = true, floods = true, conesOff = true },
		}
	do
		local what = opts.calm and "Normal" or opts.event and "Event" or opts.track == TRACK_HARD and "Rave" or "Club"
		local lines, w = writes(opts, { "ClubRig", "RaveRig" }, nil, keepAny(onHead, onDjFront))
		local headTarget = RaveRoblox.targetsOf(onHead(lines))[1]
		truthy(headTarget == nil, what .. ": wrote " .. tostring(headTarget))
		local djWrites = #onDjFront(lines)
		truthy(#w.rig.Heads:GetChildren() == CLIENT.RaveCone_Floods, what .. ": the floods")
		for _, h in w.rig.Heads:GetChildren() do
			local lens = h.Pan.Tilt.Lens
			truthy(
				lens.SpotLight.Enabled == false and lens.Core.Enabled == false and lens.Glow.Enabled == false,
				what .. ": " .. h.Name .. " lit"
			)
			truthy(lens.Transparency == RIG_ATTRS.Dim, what .. ": " .. h.Name .. "'s lens " .. lens.Transparency)
		end
		-- the DJ front light: RaveRig's at Club, Rave and Event; as built at Normal
		if opts.calm then
			truthy(djWrites == 0 and w.dj.Brightness == 1 and rawequal(w.dj.Color, LED_WHITE), "Normal: the DJ light")
		else
			truthy(djWrites > 0, what .. ": the DJ light never driven")
		end
	end
end)

test(
	"cones on: ClubRig's pars take the bus's levels and colours, the mirrored pair alike; Normal hands them back",
	function()
		for _, opts in
			{
				{ track = TRACK_CLUB, tempo = 120 },
				{ track = TRACK_HARD, tempo = 120 },
				{ track = TRACK_CLUB, tempo = 120, event = true },
			}
		do
			local w = world(opts)
			data[w.life].attrs[ClubRave.CONE_PREFIX .. "Mirror"] = true -- the mirrored pairs (Kit's Mirror off runs each alone)
			run(w, "ClubRig", rigSrc)
			run(w, "RaveRig", raveSrc)
			local pars = {}
			for i = 1, 3 do
				pars[i] = w.rig.Pars["Par_" .. i].Lens
			end
			-- ClubRig runs first each frame, so it shows the bus RaveRig left the frame before: seen the frame before
			local bus, seen: any, driven, whites, accents = ClubRave.bus, nil, 0, 0, 0
			play(w, 0, FRAMES, false, function()
				if seen then
					driven += 1
					for _, lens in pars do
						near(lens.Transparency, RIG_ATTRS.Dim * (1 - seen.level[lens]), "a par off its bus level")
						if seen.white[lens] then
							whites += 1
							truthy(rawequal(lens.Color, RIG_ATTRS.LensWhite), "a white par not white")
						else
							accents += 1
							truthy(not rawequal(lens.Color, RIG_ATTRS.LensWhite), "an accent par white")
						end
					end
				end
				seen = nil
				if bus.active then
					-- Par_1 and Par_2 mirror each other across the middle line (Par_3 is on it)
					truthy(
						bus.pars[pars[1]] == bus.pars[pars[2]] and bus.parWhite[pars[1]] == bus.parWhite[pars[2]],
						"the mirrored pars apart"
					)
					seen = { level = table.clone(bus.pars), white = table.clone(bus.parWhite) }
				end
			end)
			truthy(driven > 0 and whites > 0 and accents > 0, "the cones never driven, or one colour only")
			-- reduce motion: Normal, the bus off and the pars ClubRig's own
			data[w.lp].attrs[CLIENT.ReduceMotion] = true
			play(w, FRAMES, 2)
			truthy(not bus.active and next(bus.pars) == nil, "the bus at Normal")
		end
	end
)

test(
	"cones: RaveRig mirrors the heads and runs them by place round the rig; VipJoin off keeps the VIP ledge sweep",
	function()
		-- heads in mirrored pairs about the middle line (z 0), one on it, the first pair VIP
		local places = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
		for _, vipJoin in { true, false } do
			-- RaveRig's own cone maths: the show core's heads have their own tests
			local w = world({ track = TRACK_HARD, tempo = 120, kit = withHeads(false) })
			data[w.life].attrs[ClubRave.CONE_PREFIX .. "VipJoin"] = vipJoin
			data[w.life].attrs[ClubRave.CONE_PREFIX .. "Aim"] = true -- the looks' aims (Kit's Aim off leaves them ClubRig's)
			data[w.life].attrs[ClubRave.CONE_PREFIX .. "Mirror"] = true -- the mirrored pairs (Kit's Mirror off runs each alone)
			for i, q in places do
				local h = new("Model", "Head_" .. i, w.rig.Heads)
				local tilt = new("Model", "Tilt", new("Model", "Pan", h))
				data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
				if i == 2 or i == 3 then
					data[h].attrs.VipBox = cframe(v3(0, 0, 0))
				end
			end
			run(w, "RaveRig", raveSrc)
			local bus, mid, ledge, joined = ClubRave.bus, RIG_ATTRS.PitBox.Position, 0, 0
			play(w, 0, FRAMES, false, function()
				-- ClubRig's answer, as a hooked ClubRig gives it
				data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
				if not bus.active then
					return
				end
				for _, pair in { { 2, 3 }, { 4, 5 }, { 6, 7 } } do
					local a, b = pair[1], pair[2]
					truthy(
						bus.heads[a] == bus.heads[b] and bus.headWhite[a] == bus.headWhite[b],
						"a mirrored pair apart"
					)
					local pa: any, pb: any = bus.aim[a], bus.aim[b]
					truthy((pa == nil) == (pb == nil), "one of a VIP pair on the ledge")
					if pa then
						near(pa.X, pb.X, "the pair's aims across")
						near(pa.Y, pb.Y, "the pair's aims' heights")
						near(pa.Z - mid.Z, -(pb.Z - mid.Z), "the pair's aims not mirrored")
					end
				end
				near(bus.aim[1].Z, mid.Z, "the head on the middle line off it")
				if (bus.aim[2] :: any) == nil then
					ledge += 1
				else
					joined += 1
				end
			end)
			if vipJoin then
				truthy(ledge == 0 and joined > 0, "VipJoin: a VIP head off the looks")
			else
				truthy(
					ledge > 0 and joined > 0,
					"VipJoin off: the VIP heads never on their ledge, or never in the looks"
				)
			end
		end
	end
)

test(
	"cones: Show.Heads aims every head through the core outside a moment; off, Kit's Aim off leaves them ClubRig's",
	function()
		local places = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
		for _, heads in { false, true } do
			local w = world({ track = TRACK_HARD, tempo = 120, kit = withHeads(heads) })
			put(w.music, "TimeLength", FRAMES * DT)
			for i, q in places do
				local tilt = new("Model", "Tilt", new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads)))
				data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
			end
			run(w, "RaveRig", raveSrc)
			local bus, shown, own = ClubRave.bus, 0, 0
			play(w, 0, FRAMES, false, function()
				data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
				if not bus.active or bus.accel ~= nil then
					return -- off the bus, or a special moment (RaveRig's own, flag or not)
				end
				local aimed = 0
				for i in places do
					local a: any = bus.aim[i]
					if a ~= nil then
						truthy(a.X == a.X and a.Y == a.Y and a.Z == a.Z, "a head's aim not finite")
						aimed += 1
					end
				end
				if aimed == #places and bus.blend == 1 then
					shown += 1
				elseif aimed == 0 and bus.blend == nil then
					own += 1
				end
			end)
			if heads then
				truthy(shown > 0, "Show.Heads: no frame with every head aimed by the core")
			else
				truthy(shown == 0 and own > 0, "Show.Heads off: a head aimed on the bus outside a moment")
			end
		end
	end
)

-- a world under a staff cue with the heads at the test's places, each lit as built (its spotlight, beams and lens), the
-- hooked ClubRig and RaveRig running
local LEASE_PLACES = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
local function leaseWorld(opts: any)
	local w = world(opts)
	put(w.music, "TimeLength", FRAMES * DT)
	for i, q in LEASE_PLACES do
		local pan = new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads))
		local tilt = new("Model", "Tilt", pan)
		data[pan].attrs.Pivot = cframe(v3(q[1], 14, q[2]))
		data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
		local lens = new("Part", "Lens", tilt, { CFrame = cframe(v3(q[1], 12, q[2])), Transparency = 0 })
		new("SpotLight", "SpotLight", lens, { Enabled = true, Brightness = 3 })
		new("Attachment", "Origin", lens, { Position = Vector3.zero })
		new("Attachment", "End", lens, { Position = Vector3.zero })
		new("Beam", "Core", lens, { Enabled = true })
		new("Beam", "Glow", lens, { Enabled = true })
	end
	run(w, "ClubRig", rigSrc)
	run(w, "RaveRig", raveSrc)
	return w
end

test(
	"leases: with Show.Heads on, Off keeps the level and darkens the heads (aims kept), the loop and the strobes",
	function()
		for _, track in { TRACK_HARD, TRACK_CLUB } do
			local w = leaseWorld({ track = track, tempo = 120, cue = "Off", kit = withHeads(true) })
			local glows = {}
			for _, d in methods.GetDescendants(w.rig) do
				if d.Name == "Glow" and d.ClassName == "Part" then
					table.insert(glows, d)
				end
			end
			local bus, driven, aimed = ClubRave.bus, 0, 0
			play(w, 0, FRAMES, false, function(f: any)
				if f < 2 then
					return -- the first ask and ClubRig's answer
				end
				truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnLoop, track .. ": Off asks the loop alone")
				for _, h in w.rig.Heads:GetChildren() do
					local lens = h.Pan.Tilt.Lens
					truthy(lens.SpotLight.Brightness == 0, track .. ": frame " .. f .. " " .. h.Name .. " lit")
					near(lens.Transparency, RIG_ATTRS.Dim, track .. ": frame " .. f .. " " .. h.Name .. "'s lens")
				end
				for _, s in w.rig.Strobes:GetChildren() do
					truthy(s.Lens.SpotLight.Brightness == 0, track .. ": frame " .. f .. " " .. s.Name .. " lit")
				end
				if bus.active then
					driven += 1
					local n = 0
					for i in LEASE_PLACES do
						truthy(
							bus.heads[i] == 0,
							track .. ": head " .. i .. " on the bus at " .. tostring(bus.heads[i])
						)
						if (bus.aim[i] :: any) ~= nil then
							n += 1
						end
					end
					for lens, v in bus.pars do
						truthy(v == 0, track .. ": " .. tostring(lens) .. " on the bus at " .. v)
					end
					if n == #LEASE_PLACES then
						aimed += 1
					end
					for _, g in glows do
						near(g.Transparency, RIG_ATTRS.Dim, track .. ": frame " .. f .. " a loop glow lit")
					end
				end
			end)
			truthy(driven > 0 and aimed > 0, track .. ": the heads never aimed on the bus under Off")
		end
	end
)

test("leases: with Show.Heads on, Strobe keeps the level; ClubRig flashes the heads at most FLASH_CAP_RATE", function()
	local w = leaseWorld({ track = TRACK_HARD, tempo = 120, cue = "Strobe", kit = withHeads(true) })
	local bus, driven, starts, lit = ClubRave.bus, 0, {}, false
	play(w, 0, FRAMES, false, function(f: any)
		-- the heads' light is followed from the first frame, so a flash already on at frame 2 is no new start
		local b = w.rig.Heads.Head_1.Pan.Tilt.Lens.SpotLight.Brightness
		local on, was = b > 0, lit
		lit = on
		if f < 2 then
			return -- the first ask and ClubRig's answer
		end
		truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnAll, "Strobe at Rave asks all")
		if bus.active then
			driven += 1
		end
		for _, h in w.rig.Heads:GetChildren() do
			truthy(h.Pan.Tilt.Lens.SpotLight.Brightness == b, "frame " .. f .. ": the heads flash apart")
		end
		if on and not was then
			table.insert(starts, f)
		end
	end)
	truthy(driven > 0, "the bus never driven under the Strobe lease")
	truthy(#starts > FRAMES * DT * Kit.Detail.FLASH_CAP_RATE / 2, "the heads flashed " .. #starts .. " times")
	for k = 2, #starts do
		truthy(
			(starts[k] - starts[k - 1]) * DT >= 1 / Kit.Detail.FLASH_CAP_RATE - 1e-9,
			"head flashes at frames " .. starts[k - 1] .. " and " .. starts[k]
		)
	end
end)

-- whole-rig truth for the Strobe cue: each strobe lens's and its SpotLight's flash start frames over STROBE_SECONDS at
-- frame time dt, and the frames its lens shows apart from the first strobe's
local STROBE_SECONDS = 4
type StrobeRun = { lens: { number }, light: { number }, apart: number }
local function strobeStarts(w: any, dt: number): { StrobeRun }
	local out: { StrobeRun } = {}
	local fixtures = {}
	for i, m in w.rig.Strobes:GetChildren() do
		out[i] = { lens = {}, light = {}, apart = 0 }
		fixtures[i] = m.Lens
	end
	local wasLens, wasLight = {}, {}
	local frames = math.round(STROBE_SECONDS / dt)
	-- a frame's writes are read before the next frame; one more frame reads the last
	play(w, 0, frames + 1, false, function(f: number)
		if f == 0 then
			return
		end
		for i, lens in fixtures do
			local on, bright = lens.Transparency == 0, lens.SpotLight.Brightness > 0
			if on and not wasLens[i] then
				table.insert(out[i].lens, f)
			end
			if bright and not wasLight[i] then
				table.insert(out[i].light, f)
			end
			if on ~= (fixtures[1].Transparency == 0) then
				out[i].apart += 1
			end
			wasLens[i], wasLight[i] = on, bright
		end
	end, dt)
	return out
end

-- a lamp's flash start frames at frame time dt keep the strict gap (brief 55 item 23): each at least 1 / FLASH_CAP_RATE
-- after the last, on the first frame the gap allows (one frame more for the summed clock's rounding), and at most the
-- cap's count over STROBE_SECONDS; what names them in a failure
local function strictStarts(starts: { number }, dt: number, what: string)
	local gap = 1 / Kit.Detail.FLASH_CAP_RATE
	local most = math.ceil(gap / dt - 1e-9) + 1
	truthy(#starts >= math.floor(STROBE_SECONDS / (gap + dt)), what .. ": " .. #starts .. " starts")
	truthy(#starts <= Kit.Detail.FLASH_CAP_RATE * STROBE_SECONDS, what .. ": " .. #starts .. " starts")
	for k = 2, #starts do
		local apart = starts[k] - starts[k - 1]
		truthy(apart * dt >= gap - 1e-9 and apart <= most, what .. ": starts " .. apart .. " frames apart")
	end
end

for _, dt in { 1 / 60, 1 / 30 } do
	local fps = math.round(1 / dt)
	for _, case in
		{
			{ name = "ClubRig alone", rave = false, track = TRACK_CLUB },
			{ name = "with RaveRig", rave = true, track = TRACK_HARD },
		}
	do
		test(
			string.format(
				"the Strobe cue at %d, %s: every lens flashes on its strict gap at the cap, all together",
				fps,
				case.name
			),
			function()
				local w
				if case.rave then
					w = leaseWorld({ track = case.track, tempo = 120, cue = "Strobe", kit = withHeads(true) })
				else
					w = world({ track = case.track, tempo = 120, cue = "Strobe" })
					run(w, "ClubRig", rigSrc)
				end
				local counts = strobeStarts(w, dt)
				truthy(#counts > 0, "no strobes")
				for i, c in counts do
					print(
						string.format(
							"      %d, %s, lens %d: %d lens starts, %d light starts in %d s, %d frames apart",
							fps,
							case.name,
							i,
							#c.lens,
							#c.light,
							STROBE_SECONDS,
							c.apart
						)
					)
					strictStarts(c.lens, dt, "lens " .. i)
					strictStarts(c.light, dt, "light " .. i)
					truthy(c.apart == 0, "lens " .. i .. " flashes apart on " .. c.apart .. " frames")
				end
			end
		)
	end
end

test("leases: with every show switch off, Off and Strobe ask nothing and leave the bus off", function()
	for _, cue in { "Off", "Strobe" } do
		local w = leaseWorld({ track = TRACK_HARD, tempo = 120, cue = cue, kit = withHeads(false) })
		play(w, 0, 5 * 60, false, function()
			truthy(
				data[w.rig].attrs[CLIENT.Rave_Own] ~= CLIENT.Rave_OwnLoop
					and data[w.rig].attrs[CLIENT.Rave_Own] ~= CLIENT.Rave_OwnAll,
				cue .. ": asked"
			)
			truthy(not ClubRave.bus.active, cue .. ": the bus on")
		end)
	end
end)

test("leases: the show switches are Kit.ClubLife.Show's booleans", function()
	for _, name in ClubRave.SHOW_SWITCHES do
		truthy(type(Kit.ClubLife.Show[name]) == "boolean", "Kit.ClubLife.Show." .. name)
	end
end)

local RIG_PATH = "game%.Workspace%.Dalbit%.Building%.Eclipse%.Rig%."
-- a rig write the frame checks read: its line's pattern (frame, value) and a filter to the lines on its target
type RigWrite = { line: string, on: ({ string }) -> { string } }
local function rigWrite(at: string): RigWrite
	local target = "^" .. RIG_PATH .. at .. "$"
	return {
		line = "^(%d+) %S+ " .. RIG_PATH .. at .. "=(%S+)$",
		on = RaveRoblox.onTarget(target),
	}
end
local HEAD_COLOR = rigWrite("Heads%.Head_1%.Pan%.Tilt%.Lens%.SpotLight%.Color")
local HEAD_BRIGHT = rigWrite("Heads%.Head_1%.Pan%.Tilt%.Lens%.SpotLight%.Brightness")
local STROBE_LIT = rigWrite("Strobes%.Strobe_1%.Lens%.SpotLight%.Brightness")
local FLASH_FRAMES = math.ceil(Kit.ClubLife.Show.Flash.OnSeconds / DT) -- the frames a flash stays lit

-- the frames a rig write matched where keep(value) holds
local function framesOf(lines: { string }, write: RigWrite, keep: (string) -> boolean): { number }
	local out = {}
	for _, line in write.on(lines) do
		local f: any, v: any = string.match(line, write.line)
		if f ~= nil and keep(v) then
			table.insert(out, tonumber(f) :: number)
		end
	end
	return out
end
local function isWhite(v: string): boolean
	return v == tostring(RIG_ATTRS.White)
end
local function isLit(v: string): boolean
	return tonumber(v) > 0
end
-- the lines that write the strobes
local strobeLines = RaveRoblox.onTarget(RIG_PATH .. "Strobes%.")
-- the door's leak and the VIP inlay's tiles (a world's opts.room)
local LEAK_T = rigWrite("DoorLeak%.Transparency")
local TILE_T = rigWrite("VipDance%.DanceTile%.Transparency")
local function isAny(_: string): boolean
	return true
end
-- the PREV trace compare: for each run in RUNS (a world's opts, with the heads and Kit given), both handler orders,
-- today's ClubRig with RaveRig and PREV's with RaveRig write the same lines, frame by frame. check(opts, lines, what)
-- runs on today's lines first. A bus field ClubRig's hook reads, nil meaning ClubRig's own, is checked by a run whose
-- opts leave that field nil.
local PREV_RUNS: { any } = {
	{ track = TRACK_HARD, tempo = 120 },
	{ track = TRACK_HARD },
	{ track = TRACK_CLUB, event = true },
	{ track = TRACK_CLUB },
	{ track = TRACK_HARD, calm = true },
	{ track = TRACK_HARD, event = true, cue = "Strobe" },
}
local function samePrev(kit, check: ((opts: any, lines: { string }, what: string) -> ())?)
	for _, reversed in { false, true } do
		for _, run0 in PREV_RUNS do
			local opts: any = table.clone(run0)
			opts.heads, opts.kit, opts.room, opts.floorCap = FLASH_HEADS, kit, true, true
			local what = opts.track
				.. (opts.tempo and " tempo" or "")
				.. (opts.event and " event" or "")
				.. (opts.calm and " calm" or "")
				.. (opts.cue and " " .. opts.cue or "")
				.. (reversed and " reversed" or "")
			local now = writes(opts, { "ClubRig", "RaveRig" }, reversed)
			if check ~= nil then
				check(opts, now, what)
			end
			sameLogs(now, writes(opts, { "Prev", "RaveRig" }, reversed), what)
			clearBus()
		end
	end
end

test(
	"headDown and the room's fields nil: today's ClubRig with RaveRig, heads, leak and inlay writes what PREV's does",
	function()
		samePrev(withHeads(false), function(opts: any, lines: any, what: any)
			truthy(#framesOf(lines, HEAD_COLOR, isWhite) > 0 or opts.calm, what .. ": the heads never flashed")
			local bus = ClubRave.bus
			truthy(bus.headDown == nil, what .. ": headDown left on the bus with Show.Heads off")
			truthy(
				bus.strobe == nil and bus.wash == nil and bus.led == nil and bus.vip == nil and bus.haze == nil,
				what .. ": a room field on the bus"
			)
			-- the leak and the inlay are in the compare
			truthy(
				#framesOf(lines, LEAK_T, isAny) > 0 and #framesOf(lines, TILE_T, isAny) > 0,
				what .. ": no leak or tile write"
			)
		end)
	end
)

test(
	"headDown: ClubRig flashes the heads on the bus's headDown, its strobes on the cue map's drops; nil is PREV's",
	function()
		-- ClubRig alone under RaveRig's ask (Rave_OwnAll, no beat flash), the bus scripted each frame: every head at half
		-- level in the room's colour (so white is a flash), ClubRig's own aims, speed and cone opening, and headDown true
		-- over [on, off) frames (a drop flash, headBoost nil) and [beatOn, beatOff) (a beat flash at headBoost BOOST), false
		-- elsewhere (or nil throughout)
		local on, off, beatOn, beatOff, BOOST, LEVEL = 10 * 60, 11 * 60, 15 * 60, 16 * 60, 2, 0.5
		local function run1(src: string, scripted: boolean, keep: any?): { string }
			local w = world({ track = TRACK_HARD, heads = FLASH_HEADS, floorCap = true })
			data[w.rig].attrs[CLIENT.Rave_Own] = CLIENT.Rave_OwnAll
			run(w, "ClubRig", src)
			local bus = ClubRave.bus
			openLog(keep)
			play(w, 0, FRAMES, false, function(f: any)
				clearBus()
				bus.active, bus.shaft = true, 0
				bus.speed, bus.open, bus.openRange = nil, nil, nil
				for i in FLASH_HEADS do
					bus.heads[i], bus.headWhite[i] = LEVEL, false
				end
				local beat = f >= beatOn and f < beatOff
				bus.headDown = if scripted then f >= on and f < off or beat else nil
				bus.headBoost = if scripted and beat then BOOST else nil
			end)
			local out = closeLog()
			clearBus()
			return out
		end
		-- the test map's drops (4 s and 22 s), each DropTime long: ClubRig's own
		local drops = { { 4 * 60, (4 + RIG_ATTRS.DropTime) * 60 }, { 22 * 60, (22 + RIG_ATTRS.DropTime) * 60 } }
		local function inDrop(f: number): boolean
			for _, d in drops do
				if f >= d[1] and f < d[2] + FLASH_FRAMES then
					return true
				end
			end
			return false
		end
		local now = run1(rigSrc, true, keepAny(HEAD_COLOR.on, HEAD_BRIGHT.on, strobeLines))
		local heads = framesOf(now, HEAD_COLOR, isWhite)
		truthy(
			#heads > 0 and heads[1] == on,
			"the heads' first flash at frame " .. tostring(heads[1]) .. ", not " .. on
		)
		local inBeat = false
		for _, f in heads do
			local beat = f >= beatOn and f < beatOff + FLASH_FRAMES
			inBeat = inBeat or beat
			truthy(f >= on and f < off + FLASH_FRAMES or beat, "a head flash off headDown at frame " .. f)
		end
		truthy(inBeat, "no head flash on the beat flash's headDown")
		-- a drop flash at the heads' own brightness, dark between its flashes; a beat flash BOOST times as bright, the heads
		-- at their bus level between (a beat the cap holds back is left out)
		local flash, white = RIG_ATTRS.HeadBrightness * RIG_ATTRS.HeadFlash, {}
		for _, f in heads do
			white[f] = true
		end
		for _, line in HEAD_BRIGHT.on(now) do
			local f: any, v: any = string.match(line, HEAD_BRIGHT.line)
			f, v = tonumber(f), tonumber(v)
			if f ~= nil and f >= on and f < off then
				near(v, if white[f] then flash else 0, "a drop flash's head at frame " .. f)
			elseif f ~= nil and f >= beatOn and f < beatOff then
				near(
					v,
					if white[f] then flash * BOOST else RIG_ATTRS.HeadBrightness * LEVEL,
					"a beat flash's head at frame " .. f
				)
			end
		end
		local strobes = framesOf(now, STROBE_LIT, isLit)
		local seen = {}
		for _, f in strobes do
			truthy(inDrop(f), "a strobe flash off the cue map's drops at frame " .. f)
			seen[f < 13 * 60 and 1 or 2] = true
		end
		truthy(seen[1] and seen[2], "the strobes missed a cue map drop")
		-- the strobes as PREV's ClubRig writes them, and with headDown nil every write PREV's
		local prevNow = run1(prevSrc, true, keepAny(HEAD_COLOR.on, strobeLines))
		sameLogs(strobeLines(now), strobeLines(prevNow), "the strobes beside PREV's")
		sameLogs(run1(rigSrc, false), run1(prevSrc, false), "headDown nil beside PREV's")
		-- PREV's heads flash on the cue map's drops instead
		for _, f in framesOf(prevNow, HEAD_COLOR, isWhite) do
			truthy(inDrop(f), "PREV's head flash off the cue map's drops at frame " .. f)
		end
	end
)

test(
	"headDown on the bus: Show.Heads times it on the heads' own drop and beat flashes; off, nil; the strobes PREV's",
	function()
		local list = RaveShow.trackCues(Kit.ClubLife.Show.Cues, ClubWarn.new("test", function() end))(
			TRACK_HARD,
			TrackData[TRACK_HARD]
		)
		local starts = {}
		for _, c in assert(list, "the hard track has a heads' list") do
			if
				(c.kind == ClubRave.CUE.DROP or c.kind == ClubRave.CUE.BURST)
				and c.t < FRAMES * DT - RIG_ATTRS.DropTime
			then
				table.insert(starts, c.t)
			end
		end
		truthy(#starts > 0, "no heads' drop in the run")
		-- a heads' drop's flashes: its drop flash (DropTime), then its beat flashes through the level's FlashBeats (Event's
		-- the longer, for a peak drop)
		local beatLen = ClubRave.tempoBeat(120, Kit.Detail.FLASH_CALM_RATE)
		local span = math.max(CLIENT.Rave_Rave_FlashBeats, CLIENT.Rave_Event_FlashBeats) * beatLen
			+ Kit.ClubLife.Show.Flash.OnSeconds
		-- a run of ClubRig (src) with RaveRig, Show.Heads on or off: its writes, the song times RaveRig had headDown true
		-- and the frames it had any headDown
		local function run1(src: string, heads: boolean, keep: any): ({ string }, { number }, number, { number })
			local w = world({
				track = TRACK_HARD,
				tempo = 120,
				heads = FLASH_HEADS,
				kit = withHeads(heads),
				floorCap = true,
			})
			put(w.music, "TimeLength", FRAMES * DT)
			run(w, "ClubRig", src)
			run(w, "RaveRig", raveSrc)
			local bus, down, set, beats = ClubRave.bus, {}, 0, {}
			openLog(keep)
			play(w, 0, FRAMES, false, function(f: any)
				-- RaveRig's values from the frame before (this runs before the frame's handlers)
				if bus.headDown ~= nil then
					set += 1
				end
				truthy(bus.headBoost == nil or bus.headDown == true, "headBoost without headDown at frame " .. f)
				if bus.headDown == true then
					table.insert(down, (f - 1) * DT)
				end
				if bus.headBoost ~= nil then
					table.insert(beats, (f - 1) * DT)
				end
			end)
			local lines = closeLog()
			clearBus()
			return lines, down, set, beats
		end
		local _, _, offSet = run1(rigSrc, false, keepAny())
		truthy(offSet == 0, "Show.Heads off: headDown on the bus in " .. offSet .. " frames")
		local lines, down, _, beats = run1(rigSrc, true, strobeLines)
		truthy(#down > 0, "Show.Heads: headDown never on the bus")
		for _, pos in down do
			local inside = false
			for _, t in starts do
				inside = inside or pos >= t - 2 * DT and pos < t + span + 2 * DT
			end
			truthy(inside, "headDown off the heads' drops at " .. pos)
		end
		-- the beat flashes: some, and none inside a drop flash
		truthy(#beats > 0, "Show.Heads: no heads' beat flash")
		for _, pos in beats do
			for _, t in starts do
				truthy(
					not (pos >= t + 2 * DT and pos < t + RIG_ATTRS.DropTime - 2 * DT),
					"a beat boost in a drop flash at " .. pos
				)
			end
		end
		for _, t in starts do
			local hit = false
			for _, pos in down do
				hit = hit or pos >= t and pos < t + RIG_ATTRS.DropTime
			end
			truthy(hit, "no headDown on the heads' drop at " .. t)
		end
		-- the strobes keep the cue map's drops: PREV's ClubRig beside the same RaveRig writes them the same
		sameLogs(strobeLines(lines), strobeLines((run1(prevSrc, true, strobeLines))), "the strobes beside PREV's")
	end
)

-- ---------------------------------------------------------------- the room's families on the bus (brief 41 item 20)
-- ClubRig alone under RaveRig's ask (Rave_OwnAll, no beat flash), the leak and the inlay in the room, the bus scripted
-- each frame as the headDown runs script it (every head at half level in the room's colour, ClubRig's own aims and
-- cones), and set(bus, f), if given, adding the room's fields over [BUS_ON, BUS_OFF) (opts.window: {on, off}; opts.keep
-- the log's keep; the rest of opts the world's). The mock logs property and
-- attribute writes only: the heads' CFrames (BulkMoveTo), Emit, Clear and the raycasts are not seen, and warn is silent.
local BUS_ON, BUS_OFF = 8 * 60, 12 * 60 -- between the test map's drops (4 s and 22 s)
local BUS_FRAMES = BUS_OFF + 2 * 60
local function busRun(src: string, set: ((bus: any, f: number) -> ())?, opts: { [string]: any }?): { string }
	local o = { track = TRACK_HARD, heads = FLASH_HEADS, room = true }
	local on, off = BUS_ON, BUS_OFF
	local given: { [string]: any } = opts or {}
	for k, v in given do
		if k == "window" then
			on, off = v[1], v[2]
		else
			o[k] = v
		end
	end
	local w = world(o)
	data[w.rig].attrs[CLIENT.Rave_Own] = CLIENT.Rave_OwnAll
	run(w, "ClubRig", src)
	local bus = ClubRave.bus
	openLog(given.keep)
	play(w, 0, BUS_FRAMES, false, function(f: any)
		clearBus()
		bus.active, bus.shaft = true, 0
		bus.speed, bus.open, bus.openRange = nil, nil, nil
		for i in FLASH_HEADS do
			bus.heads[i], bus.headWhite[i] = 0.5, false
		end
		if set ~= nil and f >= on and f < off then
			set(bus, f)
		end
	end)
	local out = closeLog()
	clearBus()
	return out
end
-- by frame, the values a target's writes took in order (target: a pattern on the written "path.Property")
local function valuesOf(lines: { string }, target: string): { [number]: { string } }
	local out = {}
	for _, line in RaveRoblox.onTarget(target)(lines) do
		local f: any, _, v: any = string.match(line, "^(%d+) %S+ ([^=]+)=(.*)$")
		if f ~= nil then
			local k = assert(tonumber(f))
			out[k] = out[k] or {}
			table.insert(out[k], v)
		end
	end
	return out
end
local RIG_AT = "^" .. RIG_PATH
local DIM = RIG_ATTRS.Dim
local FLASH_GAP = 1 / Kit.Detail.FLASH_CAP_RATE
local RAMP_GAP = 1 / Kit.Detail.FLASH_CALM_RATE
local TILES_ONLY = { keep = TILE_T.on }

-- every room field set
local function allRoomFields(bus: any)
	local ROLE, LED = ClubRave.bus.ROLE, ClubRave.bus.LED
	bus.strobe = true
	bus.wash = { from = ROLE.White, to = ROLE.Blue, mix = 0.5 }
	bus.led = { [LED.Wall] = { 1, 1 }, [LED.Glass] = { 1, 1 }, [LED.Leak] = { 1 } }
	bus.vip = { 1, 1, 1 }
	bus.haze = { pit = 3, field = 1, patch = 1, mist = 0, role = ROLE.White, burst = 1 }
end

test("room fields: with none set (and every one set under reduce motion) ClubRig writes what PREV's does", function()
	local AT_FLOOR = { floorCap = true }
	sameLogs(
		busRun(rigSrc, nil, AT_FLOOR),
		busRun(prevSrc, nil, AT_FLOOR),
		"the scripted cones, no room field, beside PREV's"
	)
	-- reduce motion hands the room back: every field set, every write PREV's
	local calm = { calm = true, floorCap = true }
	sameLogs(busRun(rigSrc, allRoomFields, calm), busRun(prevSrc, nil, calm), "reduce motion beside PREV's")
end)

test("the split: under a scripted bus today's ClubRig writes what SPLIT's does, poses too", function()
	local ROLE, LED = ClubRave.bus.ROLE, ClubRave.bus.LED
	local function motion(bus: any, f: any)
		bus.speed, bus.open, bus.openRange, bus.accel, bus.blend = 0.5, 0.7, 0.4, 2, 0.5
		for i in FLASH_HEADS do
			bus.aim[i] = v3(3 * i - 10, -2, 12 - 4 * i)
		end
		bus.headWhite[2] = true
		bus.shaft = 0.6
		bus.headDown = f % 30 < 4
		bus.headBoost = if f % 60 < 4 then 2 else nil
	end
	local function roles(bus: any, f: any)
		bus.wash = { from = ROLE.Wash, to = if f % 120 < 60 then ROLE.Accent else "Unknown", mix = (f % 90) / 90 }
		bus.led = { [LED.Wall] = { 0.25 }, [LED.Face] = { 0.5, 0.75 }, [LED.Glass] = { [2] = 0.3 } }
		bus.vip = { [1] = (f % 20) / 20, [3] = 1 }
		bus.haze = { pit = 1.5, field = 0.5, patch = 0, mist = 0.4, role = ROLE.Wash }
		bus.strobe = f % 50 < 10
	end
	local function openOnly(bus: any)
		bus.openRange = 0.3
	end
	withPoses(function()
		local sets: { any } = {
			{ "none" },
			{ "all", allRoomFields :: any },
			{ "motion", motion :: any },
			{ "roles", roles :: any },
			{ "openRange", openOnly :: any },
		}
		for _, set in sets do
			for _, o in { {}, { calm = true }, { cue = "Scan" }, { cue = "Hold" }, { cue = "Off" } } do
				local opts = table.clone(o)
				opts.angles, opts.floorCap = true, true
				local what = set[1] .. (o.calm and " calm" or "") .. (o.cue and " " .. o.cue or "")
				local now, before = busRun(rigSrc, set[2], opts), busRun(splitSrc, set[2], opts)
				truthy(hasPoses(now) and hasPoses(before), what .. ": no poses logged")
				sameLogs(now, before, what)
			end
		end
	end)
end)

test("room strobe: the strobes flash on the bus's strobe through ClubRig's flash gate; false holds a drop's", function()
	local lines = busRun(rigSrc, function(bus: any)
		bus.strobe = true
	end, { keep = STROBE_LIT.on })
	local lit, starts = {}, {}
	for _, f in framesOf(lines, STROBE_LIT, isLit) do
		lit[f] = true
	end
	for f in lit do
		if not lit[f - 1] then
			table.insert(starts, f)
		end
	end
	table.sort(starts)
	local inWindow = 0
	for k, f in starts do
		if f >= BUS_ON and f < BUS_OFF then
			inWindow += 1
		else
			-- outside the window only the cue map's 4 s drop flashes them
			truthy(f >= 4 * 60 and f < (4 + RIG_ATTRS.DropTime) * 60 + FLASH_FRAMES, "a strobe flash at frame " .. f)
		end
		if k > 1 then
			truthy((f - starts[k - 1]) * DT >= FLASH_GAP - 1e-9, "two strobe flashes within a flash gap at frame " .. f)
		end
	end
	-- held on, the gate lets one through each flash gap
	local most = math.floor((BUS_OFF - BUS_ON) * DT / FLASH_GAP) + 1
	truthy(
		inWindow >= most - 1 and inWindow <= most,
		"the strobe's flashes in the window: " .. inWindow .. " of " .. most
	)
	-- false over the 4 s drop: the strobes stay dark through it, the heads still flash on it (their own path)
	local over = { window = { 3 * 60, 6 * 60 }, keep = keepAny(STROBE_LIT.on, HEAD_COLOR.on) }
	local held = busRun(rigSrc, function(bus: any)
		bus.strobe = false
	end, over)
	truthy(#framesOf(busRun(rigSrc, nil, over), STROBE_LIT, isLit) > 0, "the drop never flashed the strobes")
	truthy(#framesOf(held, STROBE_LIT, isLit) == 0, "a strobe flash with the bus's strobe false")
	truthy(#framesOf(held, HEAD_COLOR, isWhite) > 0, "the heads lost the drop's flash")
end)

test(
	"room wash: the heads, pars and the glowsticks' colour take the bus's roles' mix; Accent with none is ClubRig's",
	function()
		local ROLE, MIX = ClubRave.bus.ROLE, 0.25
		local lines = busRun(rigSrc, function(bus: any)
			bus.wash = { from = ROLE.White, to = ROLE.Blue, mix = MIX }
		end)
		local light = tostring(RIG_ATTRS.White:Lerp(RIG_ATTRS.WashB, MIX))
		local lens = tostring(RIG_ATTRS.LensWhite:Lerp(RIG_ATTRS.LensB, MIX))
		local targets = {
			{ RIG_AT .. "Pars%.Par_1%.Lens%.SpotLight%.Color$", light },
			{ RIG_AT .. "Pars%.Par_1%.Lens%.Color$", lens },
			{ RIG_AT .. "Heads%.Head_1%.Pan%.Tilt%.Lens%.SpotLight%.Color$", light },
			{ RIG_AT .. "Heads%.Head_1%.Pan%.Tilt%.Lens%.Color$", lens },
		}
		for _, q in targets do
			local by = valuesOf(lines, q[1])
			for f = BUS_ON, BUS_OFF - 1 do
				truthy(
					by[f] ~= nil and by[f][1] == q[2],
					q[1] .. " at frame " .. f .. ": " .. tostring(by[f] and by[f][1])
				)
			end
			truthy(by[BUS_OFF] ~= nil and by[BUS_OFF][1] ~= q[2], q[1] .. ": the bus's wash after its window")
		end
		-- ClubRig publishes what it shows for the glowsticks (ClubLife's StickWashAttribute)
		local stick = valuesOf(lines, "%.ClubLife@" .. Kit.ClubLife.StickWashAttribute .. "$")
		truthy(stick[BUS_ON] ~= nil and stick[BUS_ON][1] == light, "the glowsticks' colour off the bus's wash")
		-- Accent with no accent on the rig, or a role ClubRig has no colour for: its own wash
		local own = busRun(rigSrc)
		sameLogs(
			busRun(rigSrc, function(bus: any)
				bus.wash = { from = ROLE.Accent, to = ROLE.White, mix = MIX }
			end),
			own,
			"an Accent wash with no accent"
		)
		sameLogs(
			busRun(rigSrc, function(bus: any)
				bus.wash = { from = "NoSuchRole", to = ROLE.White, mix = MIX }
			end),
			own,
			"an unknown role"
		)
		-- Wash to Wash is the wash as ClubRig shows it
		sameLogs(
			busRun(rigSrc, function(bus: any)
				bus.wash = { from = ROLE.Wash, to = ROLE.Wash, mix = MIX }
			end),
			own,
			"Wash to Wash"
		)
	end
)

test(
	"room led: the walls' panels, the glass's lines and the leak show the bus's levels by the LED rule; gaps own",
	function()
		local LED = ClubRave.bus.LED
		local WALL, GLASS, LEAK = 0.3, 0.7, 0.4
		local levels = { [LED.Wall] = { WALL }, [LED.Glass] = { [2] = GLASS }, [LED.Leak] = { LEAK } }
		local lines = busRun(rigSrc, function(bus: any)
			bus.led = levels
		end)
		local own = busRun(rigSrc)
		-- n writes a frame; want[k] the k-th's value, nil for ClubRig's own
		local function check(target: string, n: number, want: { string? }, what: string)
			local by, was = valuesOf(lines, target), valuesOf(own, target)
			for f = BUS_ON, BUS_OFF - 1 do
				truthy(by[f] ~= nil and #by[f] == n, what .. ": the writes at frame " .. f)
				for k = 1, n do
					-- a level the bus gives, else ClubRig's own write at that frame
					local v = want[k] or was[f][k]
					truthy(by[f][k] == v, what .. " " .. k .. " at frame " .. f .. ": " .. by[f][k] .. " vs " .. v)
				end
			end
		end
		-- the wall's panels in their order: Col 1 (panel (1 - 1) * Cols + 1), then Col 2 (none on the bus)
		check(RIG_AT .. "LedWall%.Panel%.Transparency$", 2, { fmt(DIM * (1 - WALL)), nil }, "the wall's panels")
		check(RIG_AT .. "LedWall%.LedBacking%.Light%.Brightness$", 1, { nil }, "the wall's backing light")
		-- the glass's lines by Order: line 1 its own, line 2 the bus's
		check(RIG_AT .. "GlassLines%.Line%.Transparency$", 2, { nil, fmt(DIM * (1 - GLASS)) }, "the glass's lines")
		-- the leak and its light follow the bus's level
		check(RIG_AT .. "DoorLeak%.Transparency$", 1, { fmt(DIM * (1 - LEAK)) }, "the leak")
		check(RIG_AT .. "DoorLeak%.Light%.Brightness$", 1, { fmt(RIG_ATTRS.LeakBrightness * LEAK) }, "the leak's light")
		-- no colour write on any of them
		local onRoomColour = RaveRoblox.targetFilter(function(target: string): boolean
			return string.find(target, "LedWall%.[%w%.]*Color$") ~= nil
				or string.find(target, "GlassLines%.[%w%.]*Color$") ~= nil
				or string.find(target, "DoorLeak%.[%w%.]*Color$") ~= nil
		end)
		for _, line in onRoomColour(lines) do
			truthy(
				not string.find(line, "LedWall%.[%w%.]*Color=")
					and not string.find(line, "GlassLines%.[%w%.]*Color=")
					and not string.find(line, "DoorLeak%.[%w%.]*Color="),
				"a colour write: " .. line
			)
		end
	end
)

test("room vip: the inlay's tiles take the bus's levels through its own flash gate; the rest their own", function()
	local WINDOW = BUS_OFF - BUS_ON
	local GAP_FRAMES = math.round(FLASH_GAP / DT)
	truthy(math.abs(FLASH_GAP / DT - GAP_FRAMES) < 1e-6, "the flash gap is whole frames: " .. FLASH_GAP / DT)
	local own = valuesOf(busRun(rigSrc, nil, TILES_ONLY), RIG_AT .. "VipDance%.DanceTile%.Transparency$")
	-- tile 1 asked to flash full once every `every` frames: full at most once a flash gap, held-back rises ramping; the
	-- flashes it shows and the held-back rises it ramps
	local function askEvery(every: number): (number, number)
		local lines = busRun(rigSrc, function(bus: any, f: any)
			bus.vip = { if f % every == 0 then 1 else 0 }
		end, TILES_ONLY)
		local by = valuesOf(lines, RIG_AT .. "VipDance%.DanceTile%.Transparency$")
		local full, ramped, last = 0, 0, nil
		local rampT = fmt(DIM * (1 - DT / RAMP_GAP))
		for f = BUS_ON, BUS_OFF - 1 do
			local v = by[f][1]
			if v == fmt(0) then
				full += 1
				truthy(
					last == nil or (f - last) * DT >= FLASH_GAP - 1e-9,
					"two tile flashes within a flash gap at frame " .. f
				)
				last = f
			elseif v == rampT then
				ramped += 1
			else
				truthy(v == fmt(DIM), "tile 1 at frame " .. f .. ": " .. v)
			end
			-- tiles 2 and 3 have no level on the bus: their own glow
			truthy(by[f][2] == own[f][2] and by[f][3] == own[f][3], "an unset tile off its own glow at frame " .. f)
		end
		-- after the window, every tile its own again
		for f = BUS_OFF, BUS_FRAMES - 1 do
			truthy(by[f][1] == own[f][1], "tile 1 off its own glow after the window at frame " .. f)
		end
		return full, ramped
	end
	-- asks every other frame come faster than a gap: a flash starts on the first ask a whole gap after the last, so
	-- every askedGap frames (a gap rounded up to the asks), and the asks between are held back and ramp
	local ASK = 2
	local askedGap = math.ceil(GAP_FRAMES / ASK) * ASK
	local reach = math.ceil(WINDOW / askedGap)
	local full, ramped = askEvery(ASK)
	truthy(full >= reach - 1 and full <= reach, "tile 1's flashes: " .. full .. " of " .. reach)
	truthy(ramped > 0, "no held-back rise ramped")
	-- one ask a gap: the gate lets each through
	local most = math.floor(WINDOW * DT / FLASH_GAP) + 1
	full = askEvery(GAP_FRAMES)
	truthy(full >= most - 1 and full <= most, "tile 1's flashes, one ask a gap: " .. full .. " of " .. most)
	-- a steady level shows as the LED rule
	local steady = valuesOf(
		busRun(rigSrc, function(bus: any)
			bus.vip = { 0.5, 0.5, 0.5 }
		end, TILES_ONLY),
		RIG_AT .. "VipDance%.DanceTile%.Transparency$"
	)
	for k = 1, ROOM_TILES do
		truthy(steady[BUS_ON + 30][k] == fmt(DIM * (1 - 0.5)), "a steady tile level " .. k)
	end
end)

test("room vip: each tile takes its Build number's level by position, its children shuffled and one missing", function()
	-- the Build's tiles 3 and 1 as the inlay's children, in that order (tile 2 not streamed in)
	local levels = { 0.2, 0.5, 0.8 }
	local steady = valuesOf(
		busRun(rigSrc, function(bus: any)
			bus.vip = levels
		end, { tiles = { 3, 1 }, keep = TILE_T.on }),
		RIG_AT .. "VipDance%.DanceTile%.Transparency$"
	)
	local f = BUS_ON + 30
	truthy(steady[f] ~= nil and #steady[f] == 2, "two tiles written at frame " .. f)
	truthy(steady[f][1] == fmt(DIM * (1 - levels[3])), "child 1 (the Build's tile 3): " .. steady[f][1])
	truthy(steady[f][2] == fmt(DIM * (1 - levels[1])), "child 2 (the Build's tile 1): " .. steady[f][2])
end)

test(
	"room haze: the pit, the field, the patches and the mist run at the bus's zones' rates in its role's colour",
	function()
		local ROLE = ClubRave.bus.ROLE
		local PIT, FIELD, MIST = 2, 0.5, 0.25
		local lines = busRun(rigSrc, function(bus: any)
			bus.haze = { pit = PIT, field = FIELD, patch = 0, mist = MIST, role = ROLE.White, burst = 0 }
		end)
		-- the mock's pit emitter is built at Rate 4, its mist at 1
		local PIT_BUILT, MIST_BUILT = 4, 1
		local pit = valuesOf(lines, RIG_AT .. "Wash%.HazeWash%.Haze%.Rate$")
		local color = valuesOf(lines, RIG_AT .. "Wash%.HazeWash%.Haze%.Color$")
		local mist = valuesOf(lines, RIG_AT .. "Wash%.HazeWash%.Mist%.Rate$")
		local fieldRates = valuesOf(lines, RIG_AT .. "Wash%.HazeField%.HazeField%.Rate$")
		local patchRates = valuesOf(lines, RIG_AT .. "Wash%.HazePatch%.HazePatch%.Rate$")
		for f = BUS_ON, BUS_OFF - 1 do
			-- burst 0: no lift
			near(tonumber(pit[f][1]), PIT_BUILT * PIT, "the pit's rate at frame " .. f)
			local sum = 0
			for _, v in fieldRates[f] do
				sum += tonumber(v) :: number
			end
			near(sum, PIT_BUILT * FIELD, "the field's rate at frame " .. f)
			for _, v in (patchRates[f] or {}) :: { any } do
				near(tonumber(v), 0, "a patch's rate at frame " .. f)
			end
		end
		truthy(color[BUS_ON] ~= nil and color[BUS_ON][1] == "CS" .. tostring(RIG_ATTRS.White), "the haze's role colour")
		truthy(mist[BUS_ON] ~= nil and tonumber(mist[BUS_ON][1]) == MIST_BUILT * MIST, "the mist's rate")
		-- after the window, ClubRig's own: the mist back to MistShare of its build rate
		truthy(
			mist[BUS_OFF] ~= nil and tonumber(mist[BUS_OFF][1]) == MIST_BUILT * CLIENT.RaveHaze_MistShare,
			"the mist's own rate after the window"
		)
		-- the burst's lift: full, the pit at 1 + HazeBurst of its rate
		local lifted = valuesOf(
			busRun(rigSrc, function(bus: any)
				bus.haze = { pit = PIT, field = FIELD, patch = 0, mist = MIST, role = ROLE.White, burst = 1 }
			end),
			RIG_AT .. "Wash%.HazeWash%.Haze%.Rate$"
		)
		near(tonumber(lifted[BUS_ON][1]), PIT_BUILT * PIT * (1 + RIG_ATTRS.HazeBurst), "the burst's lift on the pit")
	end
)

test("cones: Mirror off (Kit's): every cone its own place, so a cone and its mirror flash apart", function()
	-- heads in mirrored pairs about the middle line (z 0), one on it
	local places = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
	local w = world({ track = TRACK_HARD, tempo = 120 })
	data[w.life].attrs[ClubRave.CONE_PREFIX .. "Mirror"] = false
	for i, q in places do
		local tilt = new("Model", "Tilt", new("Model", "Pan", new("Model", "Head_" .. i, w.rig.Heads)))
		data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
	end
	run(w, "RaveRig", raveSrc)
	local bus, apart, driven = ClubRave.bus, 0, 0
	play(w, 0, FRAMES, false, function()
		data[w.rig].attrs[CLIENT.Rave_Yield] = data[w.rig].attrs[CLIENT.Rave_Own]
		if bus.active then
			driven += 1
			for _, pair in { { 2, 3 }, { 4, 5 }, { 6, 7 } } do
				if bus.heads[pair[1]] ~= bus.heads[pair[2]] then
					apart += 1
				end
			end
		end
	end)
	truthy(driven > 0 and apart > 0, "a cone and its mirror never apart")
end)

suite.finish()
