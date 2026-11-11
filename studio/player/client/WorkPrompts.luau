--!strict
-- The shift's prompts in the world (6c-design.md decisions 5 and 8 to 11), WorkHud's: the station prompts and the time
-- clock's WORK words.
-- The station prompts. Each of the State's job.offers with no target (rules.prompted: the bars, tableside and the front
-- roles; a targeted offer is a work tool's press on its pick box, WorkTools') is a ProximityPrompt made on this client only, in the default look
-- (HousePrompts draws it), on an Attachment in an invisible anchored part Client.PromptPart studs across at the offer's
-- point, in the client's own Folder Client.PromptFolder in Workspace, which never replicates: ActionText the offer's
-- word (rules.offerWord), HoldDuration its hold, MaxActivationDistance Client.StationReach, no line of sight needed (the
-- stations stand inside counters and hoods). A press sends (WorkNames.Request.Do, verb, id). A Step offer whose step
-- THE LINE holds (LineRules.holdOf; its HoldDuration, rules.offerHold, is the band's capTo through WorkConfig.Cook
-- .Holds) also sends (WorkNames.Request.Hold, verb, id) when the hold begins, and its one Do goes on the release
-- (PromptButtonHoldEnded) or on the full hold (Triggered), whichever comes first (WorkHoldPress); every other prompt
-- sends its Do on Triggered. Kept by the offer's id and rebuilt only when what it shows changes (rules.diff).
-- The time clock's prompt. The server builds each clock with a ProximityPrompt named Client.ClockPrompt under Workspace
-- .<Client.ClockFolder> whose ActionText is CLOCK IN; while the player is on shift this client's copy of it reads
-- Client.ClockPromptOnShift (WORK: it opens the panel with the chip lit), and the server's words come back off shift.
--   WorkPrompts.new(state, scope) -> Prompts
--   prompts.render(view)      the offers and the clock's words for the State's view (nil: none, off shift)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkPrompts. Mirror of studio/player/client/WorkPrompts.luau in the
-- project folder.
local Scope = require("../DalbitShared/Scope")
local LineRules = require("../DalbitLine/LineRules")
local WorkNames = require("../DalbitWork/WorkNames")
local WorkClientNames = require("./WorkClientNames")
local WorkHoldPress = require("./WorkHoldPress")
local WorkState = require("./WorkState")
local WorkView = require("./WorkView")

local WorkPrompts = {}

local CLASS = WorkClientNames.Class

export type Prompts = { render: (view: WorkView.View?) -> () }

function WorkPrompts.new(state: WorkState.State, scope: Scope.Scope): Prompts
	local T, rules = state.T, state.rules
	local folder = Instance.new("Folder")
	folder.Name = T.PromptFolder
	folder.Parent = workspace
	scope:add(folder)
	local shown: { [string]: string } = {}
	local parts: { [string]: BasePart } = {}

	local function drop(id: string)
		local part: BasePart? = parts[id]
		if part ~= nil then
			part:Destroy()
		end
		parts[id], shown[id] = nil, nil
	end
	local function make(o: WorkView.OfferRaw)
		drop(o.id)
		local at = rules.offerPoint(o)
		local part = Instance.new("Part")
		part.Name = o.id
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Transparency = 1
		part.Size = Vector3.one * T.PromptPart
		part.CFrame = CFrame.new(at[1], at[2], at[3])
		local attachment = Instance.new("Attachment")
		attachment.Parent = part
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = rules.offerWord(o)
		prompt.HoldDuration = rules.offerHold(o)
		prompt.MaxActivationDistance = T.StationReach
		prompt.RequiresLineOfSight = false
		-- the prompt is destroyed with its part, which disconnects these
		if o.step ~= nil and LineRules.holdOf(o.step) ~= nil then
			local latch = WorkHoldPress.new()
			local function press()
				if latch.finish() then
					state.send(WorkNames.Request.Do, o.verb, o.id)
				end
			end
			prompt.PromptButtonHoldBegan:Connect(function()
				latch.began()
				state.send(WorkNames.Request.Hold, o.verb, o.id)
			end)
			prompt.PromptButtonHoldEnded:Connect(press)
			prompt.Triggered:Connect(press)
		else
			prompt.Triggered:Connect(function()
				state.send(WorkNames.Request.Do, o.verb, o.id)
			end)
		end
		prompt.Parent = attachment
		part.Parent = folder
		parts[o.id], shown[o.id] = part, rules.offerKey(o)
	end

	-- the clocks' prompts, each with the words the server gave it
	local clocks: { [ProximityPrompt]: string } = {}
	local onShift = false
	local function setClock(prompt: ProximityPrompt)
		prompt.ActionText = if onShift then T.ClockPromptOnShift else clocks[prompt]
	end
	local function found(inst: Instance)
		if inst.Name == T.ClockPrompt and inst:IsA(CLASS.ProximityPrompt) then
			local prompt = inst :: ProximityPrompt
			clocks[prompt] = prompt.ActionText
			setClock(prompt)
		end
	end
	local watched = false
	local function watch(clockFolder: Instance)
		if watched then
			return
		end
		watched = true
		scope:add(clockFolder.DescendantAdded:Connect(found))
		scope:add(clockFolder.DescendantRemoving:Connect(function(inst: Instance)
			if inst:IsA(CLASS.ProximityPrompt) then
				clocks[inst :: ProximityPrompt] = nil
			end
		end))
		for _, inst in clockFolder:GetDescendants() do
			found(inst)
		end
	end
	local clockFolder = workspace:FindFirstChild(T.ClockFolder)
	if clockFolder ~= nil then
		watch(clockFolder)
	end
	scope:add(workspace.ChildAdded:Connect(function(c: Instance)
		if c.Name == T.ClockFolder then
			watch(c)
		end
	end))

	local prompts = {} :: Prompts
	function prompts.render(view: WorkView.View?)
		local now = view ~= nil and view.shift ~= nil
		if now ~= onShift then
			onShift = now
			for prompt in clocks do
				setClock(prompt)
			end
		end
		local list: { WorkView.OfferRaw } = {}
		if view ~= nil and view.shift ~= nil and view.job ~= nil then
			list = rules.prompted(view.job.offers)
		end
		local d = rules.diff(shown, list)
		for _, id in d.remove do
			drop(id)
		end
		for _, o in d.add do
			make(o)
		end
		for _, o in d.change do
			make(o)
		end
	end
	return prompts
end

return WorkPrompts
