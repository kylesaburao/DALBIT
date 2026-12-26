--!strict
-- The loading screen's rules (studio/first/LoadingScreen.luau), pure: no Roblox API, the facts and Kit.Loading's values
-- passed in.
--
-- Ready. The world has streamed in round the spawn when the game is loaded and the local character has a Humanoid that
-- stands on a floor or sits in a seat. A seated Humanoid's FloorMaterial reads Air, so a seat counts as a floor: the
-- seat is a part, and a part streams to the client before the character can sit on it.
--
-- The wordmark's geometry (the HUD spec's panel 18). Its box holds 달빛's line over MOONLIGHT's, gap px apart, each
-- line a band its text size tall; the box is aspect times its height wide. Sizes are px at the spec's screen height
-- (Kit.Loading.ReferenceHeight). The box is drawn at drawScale of its size and its UIScale makes up the rest, so on a
-- screen it stands at the screen's height over the reference height, less when that would make it wider than
-- markWidth of the screen's width. Its AnchorPoint and Position put its middle on the screen's middle, and a UIScale
-- scales it about that point, so it stays centred at every scale.
--
-- The glow (brief 36 answer 14: a faint second ring, no blur). Behind each line a stack of `layers` round plates, each
-- a step wider than the one inside it, out to the line's glow reach past its ink; together they reach the line's peak
-- opacity at the middle and fade out step by step, a soft haze round the words and never a second copy of them.
--
-- API:
--   run(deps, maxWait): arm a deadline before starting one isolated worker. A late
--   dependency can finish loading for other clients of the module but never mount the sheet or mark.
--   show returns the time until fully held. fade returns its duration, independent of Tween completion.
--   LoadingRules.fadeTime(seconds, reduced) -> seconds: reduced motion shows the mark immediately.
--   LoadingRules.ready(facts) -> boolean: the world is in round the spawn.
--   LoadingRules.box(marks) -> (width, height): the wordmark's box, px at the reference height.
--   LoadingRules.lineCentres(marks) -> (korean, latin): each line's middle, px down the box at the reference height.
--   LoadingRules.fit(marks, screenW, screenH) -> number?: the box's UIScale (its size on screen over its drawn size),
--     nil while the screen has no size.
--   LoadingRules.onScreen(marks, screenW, screenH) -> Rect?: the box as the player sees it, px from the screen's top
--     left, nil while the screen has no size.
--   LoadingRules.inkWidth(boundsX, boundsY, band) -> number: a line's ink width, px at the reference height, from its
--     label's TextBounds (either space: only their ratio is read) and its band's height; 0 before the text is laid out.
--   LoadingRules.glowPlate(inkW, band, reach, layer, layers) -> (width, height): glow plate `layer` (1 innermost) of
--     `layers` round a line's ink, px at the reference height.
--   LoadingRules.glowTransparency(peak, layers) -> number: each plate's transparency, so the stack is `peak` opaque
--     where all of them overlap.
-- ModuleScript at ReplicatedFirst.LoadingRules, beside LoadingScreen. Test (run from the repo root):
--     python3 studio/gates/luau_bundle.py studio/first/tests/loading_rules.luau kit studio/npc/tests/kit.luau

-- What the loading screen reads each frame: game:IsLoaded(), whether the local character has a Humanoid, whether
-- that Humanoid's FloorMaterial is not Air, and whether its SeatPart is set.
export type Facts = {
	loaded: boolean,
	hasHumanoid: boolean,
	onFloor: boolean,
	seated: boolean,
}

-- Kit.Loading's wordmark values: the text sizes and the gap, px at referenceHeight; the box's width over its height;
-- its widest share of the screen's width; and the share of its size it is drawn at.
export type Marks = {
	korean: number,
	latin: number,
	gap: number,
	aspect: number,
	markWidth: number,
	referenceHeight: number,
	drawScale: number,
}

-- A box on the screen, px from its top left.
export type Rect = {
	left: number,
	top: number,
	width: number,
	height: number,
}

export type Lifecycle = {
	now: () -> number,
	after: (number, () -> ()) -> (),
	spawn: (() -> ()) -> (),
	step: () -> (),
	playerGui: () -> boolean,
	mount: () -> (),
	loaded: () -> boolean,
	load: () -> boolean,
	show: () -> number,
	ready: () -> boolean,
	fade: () -> number,
	destroy: () -> (),
	report: (string) -> (),
}

local function run(deps: Lifecycle, maxWait: number)
	local deadline = deps.now() + maxWait
	local closed = false
	local function close(reason: string?)
		if closed then
			return
		end
		closed = true
		deps.destroy()
		if reason ~= nil then
			deps.report(reason)
		end
	end
	local function timeout()
		close("loading deadline reached")
	end
	local function available(): boolean
		if deps.now() >= deadline then
			timeout()
		end
		return not closed
	end
	local function await(check: () -> boolean): boolean
		while available() do
			if check() then
				return available()
			end
			deps.step()
		end
		return false
	end
	local function start()
		if not await(deps.playerGui) then
			return
		end
		deps.mount()
		if not await(deps.loaded) then
			return
		end
		if not deps.load() then
			close("missing display or HUD dependencies")
			return
		end
		if not available() then
			return
		end
		local held = deps.now() + deps.show()
		if await(function()
			return deps.now() >= held and deps.ready()
		end) then
			local duration = deps.fade()
			if duration > 0 then
				deps.after(duration, function()
					close(nil)
				end)
			else
				close(nil)
			end
		end
	end
	deps.after(maxWait, timeout)
	deps.spawn(function()
		local ok, err = pcall(function()
			start()
		end)
		if not ok then
			close(tostring(err))
		end
	end)
end

local function fadeTime(seconds: number, reduced: boolean): number
	return if reduced then 0 else seconds
end

local function ready(facts: Facts): boolean
	return facts.loaded and facts.hasHumanoid and (facts.onFloor or facts.seated)
end

local function box(marks: Marks): (number, number)
	local h = marks.korean + marks.gap + marks.latin
	return h * marks.aspect, h
end

local function lineCentres(marks: Marks): (number, number)
	return marks.korean / 2, marks.korean + marks.gap + marks.latin / 2
end

local function fit(marks: Marks, screenW: number, screenH: number): number?
	if screenW <= 0 or screenH <= 0 then
		return nil
	end
	local boxW = box(marks)
	return math.min(screenH / marks.referenceHeight, marks.markWidth * screenW / boxW) / marks.drawScale
end

local function onScreen(marks: Marks, screenW: number, screenH: number): Rect?
	local scale = fit(marks, screenW, screenH)
	if scale == nil then
		return nil
	end
	local boxW, boxH = box(marks)
	local w, h = boxW * marks.drawScale * scale, boxH * marks.drawScale * scale
	return { left = (screenW - w) / 2, top = (screenH - h) / 2, width = w, height = h }
end

local function inkWidth(boundsX: number, boundsY: number, band: number): number
	if boundsX <= 0 or boundsY <= 0 then
		return 0
	end
	return band * boundsX / boundsY
end

local function glowPlate(inkW: number, band: number, reach: number, layer: number, layers: number): (number, number)
	local pad = 2 * reach * layer / layers
	return inkW + pad, band + pad
end

local function glowTransparency(peak: number, layers: number): number
	return (1 - peak) ^ (1 / layers)
end

return table.freeze({
	run = run,
	ready = ready,
	fadeTime = fadeTime,
	box = box,
	lineCentres = lineCentres,
	fit = fit,
	onScreen = onScreen,
	inkWidth = inkWidth,
	glowPlate = glowPlate,
	glowTransparency = glowTransparency,
})
