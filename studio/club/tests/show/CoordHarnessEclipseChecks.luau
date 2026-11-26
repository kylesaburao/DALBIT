--!strict
-- CoordHarnessEclipseChecks: the ECLIPSE harness's named checks over a played window's shots (CoordHarnessEclipseCases.run),
-- each judged on what a player sees (CoordHarnessEclipseRead's characters) against the spec (CoordOracle through
-- CoordHarnessEclipseCases.expected). Not a suite. Each returns a Check for CoordHarnessEclipseCases.report, whose
-- evidence names the family, its failing frames, the most fixtures at fault on one frame and the first and last times.
--   blackBeat(run, fromS, toS)          every family dark on every frame in [fromS, toS): lasers, heads (light or beams),
--                                       strobes, pars, LED and landing lights
--   hit(run, dropS, ids)                the first frame at or after dropS: every head and strobe white, the lasers BURST's
--                                       hit lights (CoordOracle, tick 0) lit and white
--   flashes(run, dropS, toS, ids)       after dropS while BURST plays: no head white where the pattern's Heads role isn't
--   lag(run, manifest)                  each planned head move (CoordVenueHeads' aim changing) settles in ClubRig's pose
--                                       within one frame of the plan's landing (rendered within LAG_TOL of where it
--                                       rests)
--   invariants(run, Kit, fromS?, toS?)  no "made dark" head move warned, lit laser beams within the engine's BeamCap, and
--                                       no emitter flashing faster than Kit.Detail.FLASH_CAP_RATE in any second (frames in
--                                       [fromS, toS) when given)
--   playing(run, runs, fromS, toS)      on each run with a pattern in [fromS, toS) (CoordHarnessEclipseCases.songRuns; held
--                                       runs not judged): the rig's pattern attribute, when set, the run's past SETTLE
--                                       frames, and shown on some frame
--   shown(run, fromS, toS)              the rig's pattern attribute set on every frame in [fromS, toS)
--   calm(run)                           REDUCE MOTION: no strobe edge and no white on any family
--   form(run, ids, phases, Kit, reduced)  heads, strobes, pars and lasers (lit lasers and beams per laser) take the
--                                       pattern's form (CoordOracle, reduced or not) on every settled frame: the
--                                       lit set, and a lit head's or par's level (Brightness over its Kit.Light preset's)
--                                       within LEVEL_TOL of the spec's
--   still(run, fromS, toS)              each lit laser beam's direction constant in its laser's frame from fromS to toS
--                                       (fails too when no lit beam was compared)
--   perEighth(run, ids, phase)          the lasers' lit set (beams per laser) changes inside each eighth of the phase the
--                                       spec's (CoordOracle) changes on, and in no other; the phase's first eighth (its
--                                       handover, item 25) not judged
--   headAims(run)                       each head's lens light points where its rendered pan and tilt send it (ClubRig's
--                                       pose; theta 0 straight down) within AIM_DEG: the fake's turning frames' control
--   landing(run, fromS, toS, Kit)       lit lights in the landing form (Read's formLights) equal the lit heads plus the lit
--                                       pars, up to Kit.ShowCoord.Landing.Budget (INDEX.md "Landing light": ECLIPSE 16)
--   headLandings(run, fromS, toS)       every lit head owned by a landing Folder light, and every lit Folder light in the
--                                       landing form
--   oneLight(run, fromS, toS)           one light a spot: the landing Folder's lit lights equal the lit heads and pars with
--                                       their own light off, so no fixture keeps its own light under a landing light
-- A phase is { pattern, startS, fromS, toS, variant? }: frames in [fromS, toS) are judged against the pattern started at
-- startS. A settled frame is one whose expected state is the same SETTLE frames either side (a change in the spec is
-- given that long to show).
local Cases = require("./CoordHarnessEclipseCases")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordOracle = require("./CoordOracle")
local Read = require("./CoordHarnessEclipseRead")

local CoordHarnessEclipseChecks = {}

local FAM = Read.Fam
local CHAR = Read.Char
local LAYER = CoordNames.Layer
type Run = Cases.Run
type Check = Cases.Check
type Evidence = Cases.Evidence
type Shot = Read.Shot

export type Phase = { pattern: string, startS: number, fromS: number, toS: number, variant: string? }

-- the evidence families beyond the census's: the heads' beams and the landing lights
local HEAD_BEAMS, LANDING = "headBeams", "landing"
-- a rendered head pose within this many radians of where it rests has landed (half a degree)
local LAG_TOL = math.rad(0.5)
-- a planned pose changing by more than this many radians in a frame is moving
local MOVE_EPS = 1e-6
-- the most frames a head may trail its plan's landing (the frame itself)
local LAG_MAX = 1
-- a laser beam's direction may turn this many degrees and count as still (the recipe's AimRecordDeg)
local STILL_DEG = 0.1
-- a lit head's or par's level may differ from the spec's by this share of full (its light's Brightness over its Kit.Light
-- preset's)
local LEVEL_TOL = 0.1
-- the frames either side of a spec change not judged
local SETTLE = 2
-- the head-move warning CoordVenueHeads gives a lit move it makes dark
local MADE_DARK = "made dark"
-- an eighth note, in beats
local EIGHTH = 1 / 2
-- a head's lens light may point this many degrees off the direction its pose's pan and tilt give
local AIM_DEG = 0.01

local function count(chars: string, c: string): number
	local _, n = string.gsub(chars, c, c)
	return n
end

local function lit(chars: string): number
	return #chars - count(chars, CHAR.Dark)
end

local function within(s: Shot, fromS: number, toS: number): boolean
	return s.t >= fromS and s.t < toS
end

local function check(name: string, evidence: { Evidence }, detail: string?): Check
	local ok = true
	for _, e in evidence do
		ok = ok and e.frames == 0
	end
	return { name = name, ok = ok, evidence = evidence, detail = detail }
end

function CoordHarnessEclipseChecks.blackBeat(run: Run, fromS: number, toS: number, name: string): Check
	local fails: { [string]: { { number } } } = {}
	local families = table.clone(Read.Families)
	table.insert(families, HEAD_BEAMS)
	table.insert(families, LANDING)
	for _, fam in families do
		fails[fam] = {}
	end
	local frames = 0
	for _, s in run.shots do
		if within(s, fromS, toS) then
			frames += 1
			for _, fam in Read.Families do
				local n = lit(s.chars[fam])
				if n > 0 then
					table.insert(fails[fam], { s.t, n })
				end
			end
			if s.headBeams > 0 then
				table.insert(fails[HEAD_BEAMS], { s.t, s.headBeams })
			end
			if s.landing > 0 then
				table.insert(fails[LANDING], { s.t, s.landing })
			end
		end
	end
	local evidence: { Evidence } = {}
	for _, fam in families do
		table.insert(evidence, Cases.evidence(fam, fails[fam]))
	end
	if frames == 0 then
		table.insert(
			evidence,
			{ family = "window", frames = 1, worst = 0, first = fromS, last = toS, note = "no frame" }
		)
	end
	return check(name, evidence, string.format("%d frames in [%.3f, %.3f)", frames, fromS, toS))
end

-- the lasers' lit beams per laser against the oracle's beams: how many lasers differ
local function laserDiffers(chars: string, ids: { string? }, want: { [string]: CoordOracle.Light }): number
	local beams: { [string]: number } = {}
	for k = 1, #chars do
		local id = ids[k]
		if id ~= nil then
			beams[id] = (beams[id] or 0) + (if string.sub(chars, k, k) ~= CHAR.Dark then 1 else 0)
		end
	end
	local wrong = 0
	for id, n in beams do
		local light = want[id]
		if n ~= (if light ~= nil then light.beams else 0) then
			wrong += 1
		end
	end
	return wrong
end

-- the oracle's lit ids of a layer at a state
local function litIds(state: CoordOracle.State, layer: string): { [string]: CoordOracle.Light }
	return state[layer] or {}
end

function CoordHarnessEclipseChecks.hit(run: Run, dropS: number, ids: { [string]: { string? } }, name: string): Check
	local first: Shot? = nil
	for _, s in run.shots do
		if s.t >= dropS then
			first = s
			break
		end
	end
	if first == nil then
		return check(name, { { family = "window", frames = 1, worst = 0, note = "no frame at the drop" } })
	end
	local s: Shot = first
	local want = Cases.expected(CoordOracle.Pattern.Burst, 0, false, nil)
	local evidence: { Evidence } = {}
	for _, fam in { FAM.Heads, FAM.Strobes } do
		local chars = s.chars[fam]
		local short = #chars - count(chars, CHAR.White)
		table.insert(
			evidence,
			Cases.evidence(
				fam,
				if short > 0 then { { s.t, short } } else {},
				string.format("white %d of %d", count(chars, CHAR.White), #chars)
			)
		)
	end
	-- the lasers: each laser lights the hit's beams (CoordOracle's count, none for a laser it leaves dark), every one white
	local lasers = litIds(want, LAYER.Lasers)
	local chars = s.chars[FAM.Lasers]
	local wrong = laserDiffers(chars, ids[FAM.Lasers], lasers) + count(chars, CHAR.Lit)
	local spec = 0
	for _, light in lasers do
		spec += light.beams
	end
	table.insert(
		evidence,
		Cases.evidence(
			FAM.Lasers,
			if wrong > 0 then { { s.t, wrong } } else {},
			string.format(
				"lit beams %d, white %d, spec beams %d (worst = lasers off the count plus beams not white)",
				lit(chars),
				count(chars, CHAR.White),
				spec
			)
		)
	)
	return check(name, evidence, string.format("frame at %.3f s (drop %.3f s)", s.t, dropS))
end

function CoordHarnessEclipseChecks.flashes(
	run: Run,
	dropS: number,
	toS: number,
	ids: { [string]: { string? } },
	name: string
): Check
	local fails: { { number } } = {}
	local edges = 0
	local last: string? = nil
	for _, s in run.shots do
		if within(s, dropS, toS) and s.attrs.pattern == CoordOracle.Pattern.Burst then
			local want =
				litIds(Cases.expected(CoordOracle.Pattern.Burst, Cases.tick(dropS, s.t), false, nil), LAYER.Heads)
			local chars = s.chars[FAM.Heads]
			local wrong = 0
			for k, id in ids[FAM.Heads] do
				local light = if id ~= nil then want[id] else nil
				if string.sub(chars, k, k) == CHAR.White and (light == nil or light.role ~= CoordOracle.Role.White) then
					wrong += 1
				end
			end
			if wrong > 0 then
				table.insert(fails, { s.t, wrong })
			end
			if last ~= nil then
				for k = 1, #chars do
					if string.sub(last, k, k) == CHAR.Dark and string.sub(chars, k, k) ~= CHAR.Dark then
						edges += 1
					end
				end
			end
			last = chars
		end
	end
	return check(
		name,
		{ Cases.evidence(FAM.Heads, fails, string.format("head light-up edges %d", edges)) },
		string.format("BURST from %.3f s to %.3f s", dropS, toS)
	)
end

-- the wrapped difference of two angles
local function turn(a: number, b: number): number
	local d = (a - b) % (2 * math.pi)
	return if d > math.pi then d - 2 * math.pi else d
end

local function moved(p: { number }, q: { number }): number
	return math.max(math.abs(turn(p[1], q[1])), math.abs(p[2] - q[2]))
end

function CoordHarnessEclipseChecks.lag(run: Run, manifest: any, name: string): Check
	local fails: { { number } } = {}
	local lags: { number } = {}
	local shots = run.shots
	for n, f in manifest.fixtures do
		local number = assert(tonumber(string.match(f.bindingKey, "%d+") or ""), "a head's build number") :: number
		-- the planned moves' landings: the last frame of each run of frames whose planned pose changed
		-- and each move's first moving frame
		local landings: { number } = {}
		local starts: { number } = {}
		local moving = false
		for i = 2, #shots do
			local p, q = shots[i].planned[n], shots[i - 1].planned[n]
			local now = p ~= nil and q ~= nil and moved(p, q) > MOVE_EPS
			if moving and not now then
				table.insert(landings, i - 1)
			elseif now and not moving then
				table.insert(starts, i)
			end
			moving = now
		end
		local nextStart = 1
		for _, land in landings do
			-- the hold after the landing: to the frame before the next move's start, or the window's end
			while starts[nextStart] ~= nil and starts[nextStart] <= land do
				nextStart += 1
			end
			local holdEnd: number = if starts[nextStart] ~= nil then starts[nextStart] - 1 else #shots
			local rest = shots[holdEnd].rendered[number]
			local settled: number? = nil
			if rest ~= nil then
				for i = holdEnd, land, -1 do
					local r = shots[i].rendered[number]
					if r == nil or moved(r, rest) > LAG_TOL then
						break
					end
					settled = i
				end
			end
			local lag = if settled ~= nil then settled - land else holdEnd - land
			table.insert(lags, lag)
			if lag > LAG_MAX then
				table.insert(fails, { shots[land].t, lag })
			end
		end
	end
	table.sort(fails, function(a, b)
		return a[1] < b[1]
	end)
	table.sort(lags)
	local detail = if #lags > 0
		then string.format(
			"%d moves, lag frames min %d median %d max %d",
			#lags,
			lags[1],
			lags[(#lags + 1) // 2],
			lags[#lags]
		)
		else "no planned head move in the window"
	local evidence = { Cases.evidence(FAM.Heads, fails, "worst = lag in frames") }
	if #lags == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no planned head move" })
	end
	return check(name, evidence, detail)
end

-- rising edges per emitter of a family's characters, as { t } lists
local function edgesOf(shots: { Shot }, fam: string): { [number]: { number } }
	local out: { [number]: { number } } = {}
	local last: string? = nil
	for _, s in shots do
		local chars = s.chars[fam]
		if last ~= nil then
			for k = 1, #chars do
				if string.sub(last, k, k) == CHAR.Dark and string.sub(chars, k, k) ~= CHAR.Dark then
					out[k] = out[k] or {}
					table.insert(out[k], s.t)
				end
			end
		end
		last = chars
	end
	return out
end

function CoordHarnessEclipseChecks.invariants(run: Run, Kit: any, name: string, fromS: number?, toS: number?): Check
	local shots = run.shots
	if fromS ~= nil and toS ~= nil then
		shots = {}
		for _, s in run.shots do
			if within(s, fromS, toS) then
				table.insert(shots, s)
			end
		end
	end
	local warned: { { number } } = {}
	for _, m in run.world.w.warns do
		if string.find(m, MADE_DARK, 1, true) ~= nil then
			table.insert(warned, { 0, 1 })
		end
	end
	local cap = Kit.LaserEngine.Engine.BeamCap[Kit.ShowVenues.eclipse.Id]
	local over: { { number } } = {}
	for _, s in shots do
		local n = lit(s.chars[FAM.Lasers])
		if n > cap then
			table.insert(over, { s.t, n })
		end
	end
	local evidence = {
		Cases.evidence("made dark", warned),
		Cases.evidence(FAM.Lasers, over, "lit beams over the cap " .. cap),
	}
	local rate = Kit.Detail.FLASH_CAP_RATE
	for _, fam in Read.Families do
		local fast: { { number } } = {}
		for k, times in edgesOf(shots, fam) do
			local j = 1
			for i = 1, #times do
				while times[i] - times[j] >= 1 do
					j += 1
				end
				if i - j + 1 > rate then
					table.insert(fast, { times[i], k })
				end
			end
		end
		table.sort(fast, function(a, b)
			return a[1] < b[1]
		end)
		table.insert(evidence, Cases.evidence(fam, fast, "flashes over " .. rate .. " a second (worst = emitter)"))
	end
	return check(name, evidence)
end

function CoordHarnessEclipseChecks.playing(
	run: Run,
	runs: { Cases.SongSpan },
	fromS: number,
	toS: number,
	name: string
): Check
	local wrong: { { number } } = {}
	local unshown: { { number } } = {}
	local judged = 0
	local notes: { string } = {}
	local shots = run.shots
	for _, span in runs do
		local from, to = math.max(span.startS, fromS), math.min(span.endS, toS)
		if span.pattern ~= nil and not span.held and to > from then
			judged += 1
			local shown = false
			-- the run's frames past SETTLE frames from its line
			local seen, unset = 0, 0
			for _, s in shots do
				if within(s, from, to) then
					seen += 1
					local p = s.attrs.pattern
					if seen > SETTLE and p == nil then
						unset += 1
					end
					if seen > SETTLE and p ~= nil and p ~= span.pattern then
						table.insert(wrong, { s.t, 1 })
					elseif p == span.pattern then
						shown = true
					end
				end
			end
			if not shown then
				table.insert(unshown, { from, 1 })
			end
			table.insert(
				notes,
				string.format("%s %.1f-%.1f s unset %d of %d", span.pattern :: string, from, to, unset, seen)
			)
		end
	end
	local evidence = {
		Cases.evidence("rig attribute", wrong, "frames whose CoordPattern isn't the run's pattern"),
		Cases.evidence("rig attribute", unshown, "runs whose pattern the rig never shows"),
	}
	if judged == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no run with a pattern" })
	end
	return check(
		name,
		evidence,
		string.format(
			"[%.3f, %.3f), %d runs with a pattern (frames with no attribute: %s)",
			fromS,
			toS,
			judged,
			table.concat(notes, "; ")
		)
	)
end

function CoordHarnessEclipseChecks.shown(run: Run, fromS: number, toS: number, name: string): Check
	local missing: { { number } } = {}
	for _, s in run.shots do
		if within(s, fromS, toS) and s.attrs.pattern == nil then
			table.insert(missing, { s.t, 1 })
		end
	end
	return check(
		name,
		{ Cases.evidence("rig attribute", missing, "frames with no CoordPattern") },
		string.format("[%.3f, %.3f)", fromS, toS)
	)
end

function CoordHarnessEclipseChecks.calm(run: Run, name: string): Check
	local evidence: { Evidence } = {}
	local strobeEdges: { { number } } = {}
	for k, times in edgesOf(run.shots, FAM.Strobes) do
		for _, t in times do
			table.insert(strobeEdges, { t, k })
		end
	end
	table.sort(strobeEdges, function(a, b)
		return a[1] < b[1]
	end)
	table.insert(evidence, Cases.evidence("strobe edges", strobeEdges, "worst = strobe"))
	for _, fam in Read.Families do
		local white: { { number } } = {}
		for _, s in run.shots do
			local n = count(s.chars[fam], CHAR.White)
			if n > 0 then
				table.insert(white, { s.t, n })
			end
		end
		table.insert(evidence, Cases.evidence(fam, white, "white"))
	end
	return check(name, evidence)
end

-- the family's characters' lit set against the oracle's at one state: how many fixtures differ
local function differs(chars: string, ids: { string? }, want: { [string]: CoordOracle.Light }): number
	local wrong = 0
	for k = 1, #chars do
		local id = ids[k]
		local on = id ~= nil and want[id] ~= nil
		if on ~= (string.sub(chars, k, k) ~= CHAR.Dark) then
			wrong += 1
		end
	end
	return wrong
end

local function stateKey(state: CoordOracle.State): string
	local parts = {}
	for _, layer in { LAYER.Lasers, LAYER.Heads, LAYER.Strobes, LAYER.Wash } do
		local ids = {}
		for id, light in litIds(state, layer) do
			table.insert(ids, id .. ":" .. tostring(light.beams))
		end
		table.sort(ids)
		table.insert(parts, table.concat(ids, ","))
	end
	return table.concat(parts, "|")
end

-- the lamps' levels against the oracle's: how many lit fixtures stand off their level by more than LEVEL_TOL
local function levelDiffers(
	levels: { number },
	full: number,
	ids: { string? },
	want: { [string]: CoordOracle.Light }
): number
	local wrong = 0
	for k, v in levels do
		local id = ids[k]
		local light = if id ~= nil then want[id] else nil
		if light ~= nil and v > 0 and math.abs(v / full - light.level) > LEVEL_TOL then
			wrong += 1
		end
	end
	return wrong
end

function CoordHarnessEclipseChecks.form(
	run: Run,
	ids: { [string]: { string? } },
	phases: { Phase },
	Kit: any,
	reduced: boolean,
	name: string
): Check
	local layers = {
		[FAM.Heads] = LAYER.Heads,
		[FAM.Strobes] = LAYER.Strobes,
		[FAM.Pars] = LAYER.Wash,
		[FAM.Lasers] = LAYER.Lasers,
	}
	local order = { FAM.Lasers, FAM.Heads, FAM.Strobes, FAM.Pars }
	local fails: { [string]: { { number } } } = {}
	for _, fam in order do
		fails[fam] = {}
	end
	local judged = 0
	local shots = run.shots
	local keys: { string? } = {}
	local states: { CoordOracle.State? } = {}
	for i, s in shots do
		for _, ph in phases do
			if within(s, ph.fromS, ph.toS) then
				local state = Cases.expected(ph.pattern, Cases.tick(ph.startS, s.t), reduced, ph.variant)
				states[i], keys[i] = state, stateKey(state)
			end
		end
	end
	for i, s in shots do
		local state = states[i]
		local settled = state ~= nil
		for j = i - SETTLE, i + SETTLE do
			if keys[j] ~= keys[i] then
				settled = false
			end
		end
		if settled and state ~= nil then
			judged += 1
			for _, fam in order do
				local want = litIds(state, layers[fam])
				local wrong = if fam == FAM.Lasers
					then laserDiffers(s.chars[fam], ids[fam], want)
					else differs(s.chars[fam], ids[fam], want)
				if fam == FAM.Heads then
					wrong += levelDiffers(s.headLevels, Kit.Light.ClubHead.Brightness, ids[fam], want)
				elseif fam == FAM.Pars then
					wrong += levelDiffers(s.parLevels, Kit.Light.ClubPar.Brightness, ids[fam], want)
				end
				if wrong > 0 then
					table.insert(fails[fam], { s.t, wrong })
				end
			end
		end
	end
	local evidence: { Evidence } = {}
	for _, fam in order do
		table.insert(
			evidence,
			Cases.evidence(fam, fails[fam], "fixtures off the form's lit set or level (lasers: beams)")
		)
	end
	if judged == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no settled frame" })
	end
	return check(name, evidence, string.format("%d settled frames judged", judged))
end

function CoordHarnessEclipseChecks.still(run: Run, fromS: number, toS: number, name: string): Check
	local first: { [number]: { number } } = {}
	local fails: { { number } } = {}
	local worstDeg = 0
	local compared = 0
	for _, s in run.shots do
		if within(s, fromS, toS) then
			local chars = s.chars[FAM.Lasers]
			local turned = 0
			for k, dir in s.aims do
				if string.sub(chars, k, k) ~= CHAR.Dark then
					local was = first[k]
					if was == nil then
						first[k] = dir
					else
						compared += 1
						local dot = math.clamp(was[1] * dir[1] + was[2] * dir[2] + was[3] * dir[3], -1, 1)
						local deg = math.deg(math.acos(dot))
						worstDeg = math.max(worstDeg, deg)
						if deg > STILL_DEG then
							turned += 1
						end
					end
				end
			end
			if turned > 0 then
				table.insert(fails, { s.t, turned })
			end
		end
	end
	local evidence = { Cases.evidence(FAM.Lasers, fails, string.format("beams turned; worst %.2f degrees", worstDeg)) }
	if compared == 0 then
		table.insert(
			evidence,
			{ family = "window", frames = 1, worst = 0, first = fromS, last = toS, note = "no lit beam compared" }
		)
	end
	return check(name, evidence, string.format("[%.3f, %.3f), %d lit beam frames compared", fromS, toS, compared))
end

-- the lasers' lit set (lit beams per laser id) as a key, the rig's from a shot's characters and the spec's from a state
local function riggedSet(chars: string, ids: { string? }): string
	local beams: { [string]: number } = {}
	for k = 1, #chars do
		local id = ids[k]
		if id ~= nil and string.sub(chars, k, k) ~= CHAR.Dark then
			beams[id] = (beams[id] or 0) + 1
		end
	end
	local parts = {}
	for id, n in beams do
		table.insert(parts, id .. ":" .. n)
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

local function specSet(state: CoordOracle.State): string
	local parts = {}
	for id, light in litIds(state, LAYER.Lasers) do
		table.insert(parts, id .. ":" .. light.beams)
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

function CoordHarnessEclipseChecks.perEighth(run: Run, ids: { [string]: { string? } }, ph: Phase, name: string): Check
	-- per eighth from the pattern's start: whether the spec's lit set changes on its line, and whether the rig's changed
	-- inside it
	local eighthTicks = math.floor(CoordOracle.TICKS_PER_BEAT * EIGHTH)
	local specChanges: { [number]: boolean } = {}
	local rigChanged: { [number]: boolean } = {}
	local seen: { [number]: number } = {}
	local last: string? = nil
	for _, s in run.shots do
		if within(s, ph.fromS, ph.toS) then
			local e = Cases.tick(ph.startS, s.t) // eighthTicks
			-- the pattern's first eighth is its handover (item 25), with no spec eighth before it
			if e >= 1 and seen[e] == nil then
				seen[e] = s.t
				local here = specSet(Cases.expected(ph.pattern, e * eighthTicks, false, ph.variant))
				local before = specSet(Cases.expected(ph.pattern, (e - 1) * eighthTicks, false, ph.variant))
				specChanges[e] = here ~= before
			end
		end
		local set = riggedSet(s.chars[FAM.Lasers], ids[FAM.Lasers])
		if within(s, ph.fromS, ph.toS) and last ~= nil and set ~= last then
			rigChanged[Cases.tick(ph.startS, s.t) // eighthTicks] = true
		end
		last = set
	end
	local missed: { { number } } = {}
	local extra: { { number } } = {}
	local eighths, changing = 0, 0
	for e, t in seen do
		eighths += 1
		if specChanges[e] then
			changing += 1
			if not rigChanged[e] then
				table.insert(missed, { t, 1 })
			end
		elseif rigChanged[e] then
			table.insert(extra, { t, 1 })
		end
	end
	local byTime = function(a: { number }, b: { number }): boolean
		return a[1] < b[1]
	end
	table.sort(missed, byTime)
	table.sort(extra, byTime)
	local evidence = {
		Cases.evidence(FAM.Lasers, missed, "eighths the spec's lit set changes on and the rig's doesn't"),
		Cases.evidence(FAM.Lasers, extra, "eighths the rig's lit set changes in and the spec's doesn't"),
	}
	if changing == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no eighth the spec changes on" })
	end
	return check(name, evidence, string.format("%d eighths, the spec changes on %d", eighths, changing))
end

-- a head's light direction at pan phi and tilt theta (ClubRigHeads' pose: theta 0 straight down, phi about world +Y)
local function poseDir(phi: number, theta: number): { number }
	return { -math.sin(theta) * math.sin(phi), -math.cos(theta), -math.sin(theta) * math.cos(phi) }
end

function CoordHarnessEclipseChecks.headAims(run: Run, name: string): Check
	local fails: { { number } } = {}
	local compared, worstDeg = 0, 0
	for _, s in run.shots do
		local wrong = 0
		for k, e in run.census.heads do
			local r, aim = s.rendered[e.number], s.headAims[k]
			if r ~= nil and aim ~= nil then
				compared += 1
				local d = poseDir(r[1], r[2])
				local dot = math.clamp(d[1] * aim.X + d[2] * aim.Y + d[3] * aim.Z, -1, 1)
				local deg = math.deg(math.acos(dot))
				worstDeg = math.max(worstDeg, deg)
				if deg > AIM_DEG then
					wrong += 1
				end
			end
		end
		if wrong > 0 then
			table.insert(fails, { s.t, wrong })
		end
	end
	local evidence =
		{ Cases.evidence(FAM.Heads, fails, string.format("lens aims off the pose; worst %.3f degrees", worstDeg)) }
	if compared == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no head pose compared" })
	end
	return check(name, evidence, string.format("%d head frames compared", compared))
end

-- the frames to judge a landing check on: lit heads, lit pars and real lights each
local function landingFrames(run: Run, fromS: number, toS: number): { { number } }
	local out = {}
	for _, s in run.shots do
		if within(s, fromS, toS) then
			table.insert(out, {
				s.t,
				lit(s.chars[FAM.Heads]),
				lit(s.chars[FAM.Pars]),
				s.formLights,
				s.owned,
				s.landing,
				s.landingForm,
				s.parsOwned,
			})
		end
	end
	return out
end

function CoordHarnessEclipseChecks.landing(run: Run, fromS: number, toS: number, Kit: any, name: string): Check
	local short: { { number } } = {}
	local over: { { number } } = {}
	local most, mostWant = 0, 0
	local budget = Kit.ShowCoord.Landing.Budget
	for _, f in landingFrames(run, fromS, toS) do
		local want = math.min(f[2] + f[3], budget)
		most, mostWant = math.max(most, f[4]), math.max(mostWant, want)
		if f[4] < want then
			table.insert(short, { f[1], want - f[4] })
		elseif f[4] > want then
			table.insert(over, { f[1], f[4] - want })
		end
	end
	local evidence = {
		Cases.evidence(
			LANDING,
			short,
			string.format(
				"lit lights in the landing form under lit heads plus lit pars; most %d of %d wanted",
				most,
				mostWant
			)
		),
		Cases.evidence(LANDING, over, "lit lights in the landing form over lit heads plus lit pars"),
	}
	if mostWant == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no lit head or par" })
	end
	return check(name, evidence, string.format("[%.3f, %.3f)", fromS, toS))
end

function CoordHarnessEclipseChecks.headLandings(run: Run, fromS: number, toS: number, name: string): Check
	local fails: { { number } } = {}
	local most = 0
	for _, f in landingFrames(run, fromS, toS) do
		most = math.max(most, f[2])
		-- every lit head owned by a light of the Folder, and every lit light of the Folder in the form
		local off = math.abs(f[2] - f[5]) + (f[6] - f[7])
		if off > 0 then
			table.insert(fails, { f[1], off })
		end
	end
	local evidence = {
		Cases.evidence(
			FAM.Heads,
			fails,
			"lit heads whose landing isn't a real light in the landing form (worst = heads)"
		),
	}
	if most == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no lit head" })
	end
	return check(name, evidence, string.format("[%.3f, %.3f), most lit heads %d", fromS, toS, most))
end

function CoordHarnessEclipseChecks.oneLight(run: Run, fromS: number, toS: number, name: string): Check
	local fails: { { number } } = {}
	local most = 0
	for _, f in landingFrames(run, fromS, toS) do
		most = math.max(most, f[6])
		-- each lit Folder light stands for one lit head or par whose own light is off
		local off = math.abs(f[6] - (f[5] + f[8]))
		if off > 0 then
			table.insert(fails, { f[1], off })
		end
	end
	local evidence = {
		Cases.evidence(
			LANDING,
			fails,
			"landing Folder lights not matched by a lit head or par with its own light off (worst = lights)"
		),
	}
	if most == 0 then
		table.insert(evidence, { family = "window", frames = 1, worst = 0, note = "no landing light lit" })
	end
	return check(name, evidence, string.format("[%.3f, %.3f), most landing lights %d", fromS, toS, most))
end

return table.freeze(CoordHarnessEclipseChecks)
