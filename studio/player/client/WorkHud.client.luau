-- The WORK panel, the ON SHIFT pill, the job card, the PASS card and the station prompts (phase 6c2;
-- docs/detail-notes/6c/6c2-plan.md "Slice 2 contract"; 6c-design.md decisions 5, 7, 8, 9, 10 and 14), on each client,
-- for every player. Everything it shows is the player's State from the WORK server (WorkState, the one listener), and
-- every word is Config's (Kit.Work.Client) or a menu item's name (MenuData); the rules are WorkView's.
-- The WORK panel (a time clock's CLOCK IN prompt opens it: State's open). One black-glass panel at the screen's centre:
-- WORK and a CLOSE chip, then the groups in Kit.Work.Groups' order, each its word over a grid of WorkColumns chips,
-- each chip its word at the left and OPEN or FULL at the right. An OPEN chip is at rest and a tap clocks in
-- (("ClockIn", chip)); on shift a tap on another OPEN chip clocks out and in there (("ClockOut"), then ("ClockIn",
-- chip)); a FULL chip is dimmed and takes no tap; the chip on shift is lit. CLOSE shuts it at once and sends ("Close");
-- it stays shut until the server's State has shut it too, so a State already on its way doesn't open it again.
-- The ON SHIFT pill. While State has a shift: a black-glass pill at the top centre, ON SHIFT, the chip's word and a CLOCK
-- OUT chip (("ClockOut")), WorkView.pillTop under the band the MOON toast and the staff's banner take. It fades out over
-- LineFade when the shift ends. A passing line (job.line, or the State's own line: CLOCKED OUT on the idle clock-out)
-- shows in a smaller pill a RowGap under it for LineSeconds and fades over LineFade, each new line once.
-- The job card and the PASS card. One black-glass panel at the left edge's middle while State's job has a card or a
-- pass: its heading (the card's verb, else the shift's chip) and the card's table at the right, then the card (the dish,
-- the steps as chips with the current one lit and those done dimmed, how a drink came out), then the PASS card: PLATES
-- (each plate a chip with its dish; a tap picks it, lit, or unpicks it) and TICKETS (each ticket its dish and table, a
-- tap matching the picked plate to it: ("Match", plate, ticket), and a CALL chip: ("Call", ticket), lit once called). A
-- wrong match (JobRules.match) blinks both rings lit for Flash seconds; the server takes nothing for it.
-- The station prompts. Each of State's job.offers is a ProximityPrompt made on this client only, in the default look, on
-- an Attachment in an invisible anchored part PromptPart studs across at the offer's point (in the client's own Folder
-- PromptFolder in Workspace, which never replicates): ActionText the offer's word (WorkView.offerWord), HoldDuration its
-- hold, MaxActivationDistance StationReach, no line of sight needed (the stations stand inside counters and hoods); a
-- press sends ("Do", verb, id). Kept by the offer's id and rebuilt only when what it shows changes (WorkView.diff).
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale. Nothing waits on the WORK server: the HUD builds
-- itself when Config arrives.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.WorkHud. Mirror of
-- studio/player/client/WorkHud.client.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local folder = script.Parent
local HudText = require(folder:WaitForChild("HudText"))
local MoonRules = require(folder:WaitForChild("MoonRules"))
local WorkView = require(folder:WaitForChild("WorkView"))
local WorkState = require(folder:WaitForChild("WorkState"))
local WorkUi = require(folder:WaitForChild("WorkUi"))
local MenuData = require(ReplicatedStorage:WaitForChild("DalbitFood"):WaitForChild("MenuData"))
local JobRules = require(ReplicatedStorage:WaitForChild(WorkView.FOLDER):WaitForChild("JobRules"))

local T = WorkState.T
local send = WorkState.send
local ITEMS = MenuData.items

local started = false
local function start()
	if started or not WorkState.ready() then
		return
	end
	started = true
	local ui = WorkUi.new(T)
	local gui = ui.gui("DalbitWork")
	local chipH: number = T.ChipHeight
	local fade = TweenInfo.new(T.LineFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local flash = TweenInfo.new(T.Flash, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	-- the measured widths (HudText.width yields, so they arrive a moment after the GUI)
	local workW: number?, stepW: number?, dishW: number?, callW: number?
	local render: () -> ()

	-- ------------------------------------------------------------ the WORK panel
	local work = ui.panel(gui, "Work", "Centre")
	local workHead = ui.row(work.header, chipH)
	local workTitle = HudText.new("TextLabel", workHead, { text = T.Title, size = "Title", role = "Primary" })
	workTitle.Size = UDim2.fromScale(1, 1)
	workTitle.TextXAlignment = ui.LEFT
	local dismissed = false -- CLOSE tapped: shut until State shuts it too

	-- a chip with its word at the left and its state at the right
	local function stateChip(parent: Instance, c)
		local b, ring = ui.chip(nil, "", 0)
		b.Size = UDim2.fromScale(1, 1)
		b.Active = c.tap ~= nil
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.ChipPaddingX), UDim.new(0, T.ChipPaddingX)
		inset.Parent = b
		local role = if c.look == "Lit" then "Primary" elseif c.look == "Rest" then "Secondary" else "Disabled"
		local word = HudText.new("TextLabel", b, { text = c.word, role = role })
		word.Size = UDim2.fromScale(1, 1)
		word.TextXAlignment = ui.LEFT
		local state = HudText.new("TextLabel", b, { text = c.state or "", role = role })
		state.Size = UDim2.fromScale(1, 1)
		state.TextXAlignment = ui.RIGHT
		HudText.ringRole(ring, c.look)
		ui.place(b, parent)
		if c.tap then
			b.Activated:Connect(function()
				if c.tap == "Switch" then
					send("ClockOut")
				end
				send("ClockIn", c.id)
			end)
		end
	end

	local function renderWork(view)
		local shown = view ~= nil and view.open and not dismissed and workW ~= nil
		work.frame.Visible = shown
		if not shown then
			return
		end
		ui.clear(work.body)
		local first = true
		for _, g in WorkView.groups(view, WorkState.chips(), T) do
			if not first then
				ui.rule(work.body)
			end
			first = false
			ui.note(work.body, "Primary", g.word)
			local grid = ui.grid(work.body, workW :: number, T.WorkColumns)
			for _, c in g.chips do
				stateChip(grid, c)
			end
		end
		work.fit()
	end

	-- ------------------------------------------------------------ the ON SHIFT pill and the line pill
	-- a pill at the top centre: a CanvasGroup (so it fades whole) holding a fully round glass sheet inset by the edge
	-- line's width (it clips), its words and chips across it RowGap apart
	local function pill(name: string): (CanvasGroup, Frame, UIScale)
		local p = Instance.new("CanvasGroup")
		p.Name = name
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.AutomaticSize = Enum.AutomaticSize.X
		p.Size = UDim2.fromOffset(0, chipH + 2 * T.RowGap + 2 * T.RingWidth)
		p.BackgroundTransparency = 1
		p.GroupTransparency = 1
		p.Visible = false
		ui.pad(p, T.RingWidth)
		local s = Instance.new("UIScale")
		s.Parent = p
		local sheet = Instance.new("Frame")
		sheet.AutomaticSize = Enum.AutomaticSize.X
		sheet.Size = UDim2.fromScale(0, 1)
		HudText.plate(sheet, "Panel")
		ui.corner(sheet, ui.ROUND)
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.PanelPadding), UDim.new(0, T.RowGap)
		inset.PaddingTop, inset.PaddingBottom = UDim.new(0, T.RowGap), UDim.new(0, T.RowGap)
		inset.Parent = sheet
		local across = ui.list(sheet, T.RowGap, true)
		across.VerticalAlignment = Enum.VerticalAlignment.Center
		sheet.Parent = p
		p.Parent = gui
		return p, sheet, s
	end
	local function pillWord(sheet: Frame, role: string): TextLabel
		local t = HudText.new("TextLabel", nil, { text = "", role = role })
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, chipH)
		ui.place(t, sheet)
		return t
	end

	local shiftPill, shiftSheet, shiftScale = pill("OnShift")
	local onShiftWord = pillWord(shiftSheet, "Secondary")
	HudText.text(onShiftWord, T.OnShift)
	local chipWord = pillWord(shiftSheet, "Primary")
	local clockOut, clockOutRing = ui.chip(nil, T.ClockOut, 0)
	ui.chipState(clockOut, clockOutRing, "Rest")
	ui.place(clockOut, shiftSheet)
	clockOut.Activated:Connect(function()
		send("ClockOut")
	end)
	-- the line pill: words only, so its right inset matches its left
	local linePill, lineSheet, lineScale = pill("Line")
	local lineInset = lineSheet:FindFirstChildOfClass("UIPadding") :: UIPadding
	lineInset.PaddingRight = lineInset.PaddingLeft
	local lineWord = pillWord(lineSheet, "Primary")

	local pillShown = false
	local function showShift(word: string?)
		if word then
			HudText.text(chipWord, word)
		end
		local on = word ~= nil
		if on == pillShown then
			return
		end
		pillShown = on
		if on then
			shiftPill.Visible = true
			TweenService:Create(shiftPill, fade, { GroupTransparency = 0 }):Play()
		else
			local t = TweenService:Create(shiftPill, fade, { GroupTransparency = 1 })
			t.Completed:Connect(function()
				if not pillShown then
					shiftPill.Visible = false
				end
			end)
			t:Play()
		end
	end

	local lineShown = 0 -- counts the lines shown, so an older line's fade leaves a newer one be
	local function showLine(words: string)
		lineShown += 1
		local mine = lineShown
		HudText.text(lineWord, words)
		linePill.Visible = true
		TweenService:Create(linePill, fade, { GroupTransparency = 0 }):Play()
		task.delay(T.LineSeconds, function()
			if lineShown ~= mine then
				return
			end
			local t = TweenService:Create(linePill, fade, { GroupTransparency = 1 })
			t.Completed:Connect(function()
				if lineShown == mine then
					linePill.Visible = false
				end
			end)
			t:Play()
		end)
	end

	local function placePills()
		local s = ui.scale()
		shiftScale.Scale, lineScale.Scale = s, s
		local top = WorkView.pillTop(T)
		shiftPill.Position = UDim2.new(0.5, 0, 0, top * s)
		linePill.Position = UDim2.new(0.5, 0, 0, (top + chipH + 2 * T.RowGap + 2 * T.RingWidth + T.RowGap) * s)
	end
	ui.rescaled:Connect(placePills)
	placePills()

	-- ------------------------------------------------------------ the job card and the PASS card
	local card = ui.panel(gui, "Job", "Left")
	local cardHead = ui.row(card.header, T.LabelHeight)
	local cardTitle = ui.label(cardHead, ui.LEFT, "Primary", "")
	local cardTable = ui.label(cardHead, ui.RIGHT, "Secondary", "")
	local picked: any = nil -- the PASS card's picked plate

	-- a wrong match: both rings lit for Flash, then back to rest over Flash
	local function blink(rings: { UIStroke })
		for _, r in rings do
			HudText.ringRole(r, "Lit")
		end
		task.delay(T.Flash, function()
			for _, r in rings do
				if r.Parent then
					HudText.ringRole(r, "Rest", flash)
				end
			end
		end)
	end

	local function renderCard(view)
		local job = view and view.shift and view.job
		local c = job and WorkView.card(job.card, ITEMS, T)
		local p = job and WorkView.pass(job.pass, picked, ITEMS, T)
		local shown = (c ~= nil or p ~= nil) and stepW ~= nil and dishW ~= nil and callW ~= nil
		card.frame.Visible = shown
		if not shown then
			return
		end
		picked = p and p.picked
		local contentW = math.max(WorkView.panelWidth(stepW :: number, T.WorkColumns, T),
			(dishW :: number) + T.RowGap + (callW :: number) + 2 * T.PanelPadding)
		card.setWidth(contentW)
		HudText.text(cardTitle, if c then c.title else (WorkView.chipWord(WorkState.chips(), view.shift.chip) or ""))
		HudText.text(cardTable, (c and c.table) or "")
		ui.clear(card.body)
		if c then
			if c.dish then
				ui.note(card.body, "Primary", c.dish)
			end
			if #c.steps > 0 then
				local grid = ui.grid(card.body, stepW :: number, T.WorkColumns)
				for _, s in c.steps do
					local b, ring = ui.chip(nil, s.word, 0)
					b.Active = false
					ui.chipState(b, ring, s.look)
					ui.place(b, grid)
				end
			end
			if c.look then
				ui.note(card.body, "Secondary", c.look)
			end
		end
		if p then
			if c then
				ui.rule(card.body)
			end
			if #p.plates == 0 and #p.tickets == 0 then
				ui.note(card.body, "Disabled", T.PassEmpty)
			end
			local plateRings: { [any]: UIStroke } = {}
			if #p.plates > 0 then
				ui.note(card.body, "Primary", T.Plates)
				for _, plate in p.plates do
					local b, ring = ui.chip(nil, plate.word, dishW :: number)
					ui.chipState(b, ring, plate.look)
					ui.place(b, card.body)
					plateRings[plate.id] = ring
					b.Activated:Connect(function()
						picked = WorkView.pick(picked, "Plate", plate.id)
						render()
					end)
				end
			end
			if #p.tickets > 0 then
				ui.note(card.body, "Primary", T.Tickets)
				for _, ticket in p.tickets do
					local r = ui.row(card.body, chipH)
					local b, ring = ui.chip(nil, "", dishW :: number)
					b.Position = UDim2.fromScale(0, 0)
					local inset = Instance.new("UIPadding")
					inset.PaddingLeft, inset.PaddingRight = UDim.new(0, T.ChipPaddingX), UDim.new(0, T.ChipPaddingX)
					inset.Parent = b
					local role = if picked ~= nil then "Primary" else "Secondary"
					local dish = HudText.new("TextLabel", b, { text = ticket.word or "", role = role })
					dish.Size = UDim2.fromScale(1, 1)
					dish.TextXAlignment = ui.LEFT
					local tab = HudText.new("TextLabel", b, { text = ticket.table or "", role = role })
					tab.Size = UDim2.fromScale(1, 1)
					tab.TextXAlignment = ui.RIGHT
					b.Parent = r
					b.Activated:Connect(function()
						local after, plate = WorkView.pick(picked, "Ticket", ticket.id)
						picked = after
						if plate ~= nil then
							send("Match", plate, ticket.id)
							if not JobRules.match(plate, ticket.id) then
								-- the blink plays out on these chips before they are drawn anew
								blink({ ring, plateRings[plate] })
								task.delay(2 * T.Flash, render)
								return
							end
						end
						render()
					end)
					local call = ui.rightChip(r, T.Call, callW :: number, if ticket.called then "Lit" else "Rest")
					call.Activated:Connect(function()
						send("Call", ticket.id)
					end)
				end
			end
		end
		card.fit()
	end

	-- ------------------------------------------------------------ the station prompts
	local prompts = Instance.new("Folder")
	prompts.Name = T.PromptFolder
	prompts.Parent = workspace
	local shownOffers: { [any]: string } = {}
	local offerParts: { [any]: BasePart } = {}

	local function dropOffer(id: any)
		local part = offerParts[id]
		if part then
			part:Destroy()
		end
		offerParts[id], shownOffers[id] = nil, nil
	end
	local function makeOffer(o)
		dropOffer(o.id)
		local at = WorkView.offerPoint(o) :: { number }
		local part = Instance.new("Part")
		part.Name = tostring(o.id)
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Transparency = 1
		part.Size = Vector3.one * T.PromptPart
		part.CFrame = CFrame.new(at[1], at[2], at[3])
		local attachment = Instance.new("Attachment")
		attachment.Parent = part
		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Default
		prompt.ActionText = WorkView.offerWord(o, T)
		prompt.HoldDuration = WorkView.offerHold(o, T)
		prompt.MaxActivationDistance = T.StationReach
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(function()
			send("Do", o.verb, o.id)
		end)
		prompt.Parent = attachment
		part.Parent = prompts
		offerParts[o.id], shownOffers[o.id] = part, WorkView.offerKey(o, T)
	end
	local function renderOffers(view)
		local list = (view and view.shift and view.job and view.job.offers) or {}
		local d = WorkView.diff(shownOffers, list, T)
		for _, id in d.remove do
			dropOffer(id)
		end
		for _, o in d.add do
			makeOffer(o)
		end
		for _, o in d.change do
			makeOffer(o)
		end
	end

	-- ------------------------------------------------------------ State
	local lastLine: string? = nil
	render = function()
		local view = WorkState.view()
		if view and not view.open then
			dismissed = false
		end
		renderWork(view)
		showShift(view and view.shift and (WorkView.chipWord(WorkState.chips(), view.shift.chip) or view.shift.chip))
		renderCard(view)
		renderOffers(view)
		local now = WorkView.line(view)
		local new = WorkView.lineNew(lastLine, now)
		lastLine = now
		if new then
			showLine(new)
		end
	end

	-- the widths, then the CLOSE chip and the first render
	task.spawn(function()
		local words, states = {}, { T.Open, T.Full }
		for _, c in WorkState.chips() do
			table.insert(words, c.word)
		end
		local wordW, stateW = 0, 0
		for _, w in words do
			wordW = math.max(wordW, HudText.width(w, "Chip"))
		end
		for _, w in states do
			stateW = math.max(stateW, HudText.width(w, "Chip"))
		end
		workW = MoonRules.chipWidth(wordW + T.ChipPaddingX + stateW, T)
		local closeW = ui.widest({ T.Close }, "Chip")
		local clockOutW = ui.widest({ T.ClockOut }, "Chip")
		local steps = {}
		for name, value in WorkState.configValues() do
			if string.sub(name, 1, 5) == "Step_" and type(value) == "string" then
				table.insert(steps, value)
			end
		end
		stepW = ui.widest(steps, "Chip")
		local dishes = { T.PassEmpty }
		for _, item in ITEMS do
			table.insert(dishes, item.name)
		end
		for name, value in WorkState.configValues() do
			if string.sub(name, 1, 6) == "Class_" and type(value) == "string" then
				table.insert(dishes, value)
			end
		end
		-- a ticket chip holds its dish and its table side by side
		dishW = ui.widest(dishes, "Chip") + ui.widest({ T.TableSample }, "Chip")
		callW = ui.widest({ T.Call }, "Chip")
		work.setWidth(WorkView.panelWidth(workW :: number, T.WorkColumns, T))
		local close = ui.rightChip(workHead, T.Close, closeW, "Rest")
		close.Activated:Connect(function()
			dismissed = true
			work.frame.Visible = false
			send("Close")
		end)
		clockOut.Size = UDim2.fromOffset(clockOutW, chipH)
		render()
	end)

	WorkState.changed:Connect(function()
		render()
	end)
	render()
end

WorkState.configChanged:Connect(start)
start()
