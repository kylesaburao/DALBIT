--!strict
-- Called from work.luau with the live work config and Kit. From the repository root:
-- python3 studio/gates/luau_bundle.py studio/player/tests/work.luau studio/build/Plan.luau kit
local WorkConfig = require("../../services/ReplicatedStorage/DalbitWork/WorkConfig")
local Names = require("../../services/ReplicatedStorage/DalbitWork/WorkNames")
local N = require("../client/HudNames")
local Layout = require("../client/HudLayout")
local Regions = require("../client/HudRegions")
local Matrix = require("./screen_matrix")
local Edge = require("../client/EdgeSlot")
local Shared = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local Pages = require("../client/WorkPages")
local Sheet = require("../client/WorkSheet")
local View = require("../client/WorkView")
return function(Kit: { [string]: any }, Work: WorkConfig.Config)
	local T: View.Values = Work.Client
	local D = Kit.Display
	local rules = View.new(Names, T, Work.Chips)
	local function check(page: Sheet.Page)
		for _, compact in { false, true } do
			local style = {
				Pad = if compact then D.ScreenCompactPad else D.ScreenPad,
				Inner = if compact then D.ScreenCompactInner else D.ScreenInner,
				Target = D.ScreenTarget,
				Gap = D.ScreenGap,
				Action = if compact then D.ScreenCompactAction else D.ScreenAction,
				Meta = if compact then D.ScreenCompactMeta else D.ScreenMeta,
				SectionGap = if compact then D.ScreenCompactSectionGap else D.ScreenSectionGap,
			}
			local w = Sheet.width(page, style, compact)
			local plan = Sheet.plan(page, style, w)
			if page.rows[1] and page.rows[1].summaries then
				local before = plan.cells[2]
				local foot = 2 * style.Pad + style.Target + style.Gap + before.y + before.h
				local short = Sheet.plan(page, style, w, foot + style.Gap + style.Meta)
				assert(short.height == foot and short.body == plan.body, "orphaned heading or lost scroll canvas")
			end
			for _, available in { 210, 219 } do
				local short = Sheet.plan(page, style, w, available)
				assert(short.minimum <= available, "short screen lost body")
				assert(#short.cells == #plan.cells, "footer actions lost")
			end
			for i, c in plan.cells do
				assert(c.x >= 0 and c.x + c.w <= w - 2 * style.Pad, "cell outside body")
				assert(c.y + c.h <= (if c.row == 0 then plan.footer else plan.body), "row clipped")
				if c.index ~= nil then
					assert(c.w >= style.Target and c.h >= style.Target, "small target")
				end
				for j = 1, i - 1 do
					local prior = plan.cells[j]
					if (c.row == 0) == (prior.row == 0) then
						assert(c.x >= prior.x + prior.w or c.y >= prior.y + prior.h, "overlap")
					end
				end
			end
			local screen = {
				w = w + style.Gap * 2,
				h = plan.height * 2,
				safe = { left = 0, right = 0, top = 0, bottom = 0 },
				movement = {},
			}
			local anchor = Layout.anchor()
			local before = Layout.panel(screen, screen.w, w, plan.height, style.Gap, anchor, screen.h / 2)
			local after = Layout.panel(screen, screen.w, w, screen.h, style.Gap, anchor, nil)
			assert(before.y == after.y and after.y + after.h == screen.h - style.Gap, "top moved on expansion")
		end
	end
	local function noop() end
	local selected = ""
	local function record(key: string)
		selected = key
	end
	local staff = Sheet.page("STAFF", "STAFF ONLY", nil, nil)
	staff.wide = true
	local category = Sheet.categories(staff)
	local time = category("TIME", "NIGHT", function()
		record("TIME")
	end)
	local visit = category("VISIT", "", function()
		record("VISIT")
	end)
	local values = assert(staff.rows[1].summaries, "missing summaries")
	assert(values[time] == "NIGHT" and values[visit] == "" and staff.header.trailing == nil, "staff states")
	Sheet.line(staff, "VENUES", nil, N.Tier.Meta)
	Sheet.categories(staff)("MUSIC", "4 PLAYING", noop)
	check(staff)
	visit.onActivated()
	assert(tostring(selected) == "VISIT", "wrong category")
	local callbacks = { word = string.upper, add = record, close = noop, undo = noop, finish = record }
	local taps: { string } = {}
	local function bar(): Sheet.Page
		return Pages.bar(T, rules, nil, nil, taps, callbacks)
	end
	local empty = bar()
	check(empty)
	local function actions(row: Sheet.Row): { Sheet.Action }
		return assert(row.actions, "expected actions")
	end
	assert(assert(empty.footer, "methods")[1].state == N.ButtonState.Unavailable, "empty order")
	actions(empty.rows[2])[1].onActivated()
	assert(selected == rules.list(T.BackBar)[1], "wrong ingredient")
	for _ = 1, T.MaxTaps do
		taps = rules.tap(taps, selected)
	end
	local full = bar()
	check(full)
	assert(actions(full.rows[2])[1].state == N.ButtonState.Unavailable, "cap")
	assert(#actions(full.rows[1]) == T.MaxTaps, "tray")
	assert(full.footer, "methods")[1].onActivated()
	assert(selected == rules.list(T.Methods)[1], "wrong method")
	local host = Pages.host(
		T,
		T.Title,
		rules.host({
			open = true,
			pending = {
				{ party = "GUEST", id = 1, size = 2, tables = { 3, 4 } },
				{ party = "SECOND", id = 2, size = 1, tables = {} },
			},
		}),
		noop,
		function(id, key)
			selected = tostring(id) .. tostring(key)
		end
	)
	assert(host ~= nil, "open host hidden")
	check(host)
	actions(host.rows[2])[2].onActivated()
	assert(selected == "14", "assignment")
	assert(Pages.host(T, T.Title, nil, noop, noop) == nil, "lost role")
	local shift = { clockOut = noop, stay = noop, plate = noop, ticket = noop, call = noop }
	local pass = rules.pass({ plates = { { id = 1, dish = "TEST" } }, tickets = { { id = 2, player = true } } }, 1, {})
	local active = Pages.shift(T, T.Title, nil, pass, nil, shift)
	assert(active ~= nil, "pass hidden")
	check(active)
	local s = {
		Inner = D.ScreenCompactInner,
		Target = D.ScreenTarget,
		Gap = D.ScreenGap,
		Pad = D.ScreenCompactPad,
		Action = D.ScreenCompactAction,
		Meta = D.ScreenCompactMeta,
		SectionGap = D.ScreenCompactSectionGap,
	}
	local fixed = Sheet.plan(full, s, Sheet.width(full, s, true), 1024)
	assert(fixed.cells[1].fixed, "tray did not pin")
	local called = Sheet.page("DJ LINE", nil, nil, nil)
	Sheet.line(called, "YOU'RE UP")
	called.footer = { Sheet.action("TAKE THE DECKS", noop) }
	for _, device in Matrix.Screens do
		if not device.phone then
			continue
		end
		local safe = Matrix.insets(device, D, Kit.MoonPanel.TopbarReference)
		local w, h = device.w, device.h
		local screen = { w = w, h = h, touch = true, phone = true, scale = Shared.scale(h, D), safe = safe }
		local jump = Edge.jumpRule(w - safe.right, h - safe.bottom, Kit.Player)
		local movement: { [string]: Regions.Rect } = {
			Stick = {
				x = 0,
				y = h * (1 - D.ThumbstickHeightShare),
				w = w * D.ThumbstickWidthShare,
				h = h * D.ThumbstickHeightShare,
			},
			Jump = { x = jump.x, y = jump.y, w = jump.size, h = jump.size },
		}
		local _, count = Edge.index(D.EdgeButtons, "", {})
		local right = w
			- safe.right
			- Edge.extent(count, h - safe.top - safe.bottom, screen.scale, D, jump.y - safe.top, safe.right)
			- s.Gap
		for _, page in { active, called } do
			local claims: { [string]: Regions.Claim } = {}
			for key, box in movement do
				claims[key] = {
					reservation = true,
					region = Regions.Region.Touch,
					at = box,
					size = box,
					visible = true,
					priority = 100,
				}
			end
			local claim = Sheet.side(screen, movement, D, page, s, right, 2 * (s.Pad + s.Target) + s.Gap, 40)
			assert(claim, "no claim " .. device.name)
			claims.Service = claim
			local boxes = Regions.solve(screen, claims, D)
			assert(boxes.Service, "lost service " .. device.name)
		end
	end
	check(Pages.endShift(T, T.Title, T.Close, shift))
	assert(Pages.shift(T, nil, nil, pass, nil, shift) == nil, "lost shift")
	local chips = {}
	for _, chip in Work.Chips do
		table.insert(chips, { id = chip.id, state = Names.State.Open })
	end
	local groups = rules.groups(rules.state({ chips = chips }), nil)
	local clock = Pages.clock(T, groups, {}, {
		close = noop,
		choose = function(chip)
			record(chip.id)
		end,
		lock = record,
	})
	check(clock)
	actions(clock.rows[2])[1].onActivated()
	assert(selected == groups[1].chips[1].id, "clock in")
	local lock = { key = "Dj", moon = 100, robux = 10, pass = true }
	local words = {
		passName = "PASS",
		price = tostring,
		robux = tostring,
		number = tostring,
		confirm = Kit.MoonPanel.Confirm,
		cancel = Kit.MoonPanel.Cancel,
		guard = Kit.MoonPanel.ConfirmGuardSeconds,
	}
	for _, elapsed in { 0, words.guard } do
		local model = rules.lockRow(
			nil,
			lock,
			{ balance = lock.moon, canBuy = false, confirming = true, askedFor = elapsed },
			words
		)
		local p = Pages.lock(T, model, lock, { back = noop, cancel = noop, confirm = noop, ask = noop, pass = noop })
		check(p)
		assert(
			(assert(p.footer, "confirmation")[2].state == N.ButtonState.Unavailable) == (elapsed < words.guard),
			"guard"
		)
	end
	print("PASS service windows, targets, opening anchor, callbacks and eligibility")
end
