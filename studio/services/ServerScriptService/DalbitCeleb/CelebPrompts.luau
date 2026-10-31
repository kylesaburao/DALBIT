-- The players' prompts on a visiting star (phase 6b2, decision 52; ModuleScript ServerScriptService.DalbitCeleb
-- .CelebPrompts): the Celeb runtime's prompts adapter. On a star's root an Attachment (Kit.Celeb.Prompts.PointName)
-- PromptHeight above it holds one ProximityPrompt per action in Prompts.order (WAVE, PHOTO, AUTOGRAPH, TOAST), each on
-- its own keyboard and gamepad key, so they never take another's key or the seats' E; the star's name is their object
-- text. They stand in a column on the screen, Prompts.Stack apart through their UIOffset (rise). TOAST is shown only
-- while the star's party is seated and reaches the next table (ToastDistance). A press is checked again here (a living
-- character within the prompt's distance plus Prompts.Reach of its point) and handed to the runtime (Celeb.interact),
-- which applies its own rules (who may toast, the gap between presses).
--
--   CelebPrompts.rise(i, n, step) -> number   pure: the UIOffset Y of the i-th of n prompts in a column `step` px
--       apart centred on their Attachment (Kit.Celeb.Prompts.Stack), the first at the positive end
--   CelebPrompts.new(cfg, onPress) -> { offer(model, starId, opts) }   cfg Kit.Celeb; onPress(player, starId, action);
--       offer makes the prompts on model the first time and sets which show: opts.open false hides them all (a visit
--       sent home), else every one but TOAST, which shows while opts.seated
local CelebPrompts = {}

function CelebPrompts.rise(i: number, n: number, step: number): number
	return ((n + 1) / 2 - i) * step
end

function CelebPrompts.new(cfg, onPress)
	local P = cfg.Prompts
	local made = setmetatable({}, { __mode = "k" }) -- model -> { action -> ProximityPrompt }

	local function make(model: Model, starId: string)
		local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		if not (root and root:IsA("BasePart")) then
			return nil
		end
		local point = Instance.new("Attachment")
		point.Name = P.PointName
		point.Position = Vector3.new(0, P.Height, 0)
		point.Parent = root
		local set = {}
		for i, action in P.order do
			local a = P[action]
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = P.Name .. action
			prompt.UIOffset = Vector2.new(0, CelebPrompts.rise(i, #P.order, P.Stack))
			prompt.ActionText = a.text
			prompt.ObjectText = cfg.Stars[starId].name
			prompt.KeyboardKeyCode = (Enum.KeyCode :: any)[a.key]
			prompt.GamepadKeyCode = (Enum.KeyCode :: any)[a.pad]
			prompt.HoldDuration = P.HoldDuration
			prompt.MaxActivationDistance = if action == "Toast" then P.ToastDistance else P.Distance
			prompt.RequiresLineOfSight = P.LineOfSight
			prompt.Enabled = false
			prompt.Triggered:Connect(function(player: Player)
				local character = player.Character
				local h = character and character:FindFirstChildOfClass("Humanoid")
				local r = character and character:FindFirstChild("HumanoidRootPart")
				if not (h and h.Health > 0 and r and point.Parent) then
					return
				end
				if (r.Position - point.WorldPosition).Magnitude > prompt.MaxActivationDistance + P.Reach then
					return
				end
				local ok, err = pcall(onPress, player, starId, action)
				if not ok then
					warn("CelebPrompts: " .. tostring(err))
				end
			end)
			prompt.Parent = point
			set[action] = prompt
		end
		return set
	end

	local function offer(model: Model, starId: string, opts)
		if not (model and model.Parent) then
			return
		end
		local set = made[model]
		if not set then
			if opts.open == false then
				return
			end
			set = make(model, starId)
			if not set then
				return
			end
			made[model] = set
		end
		for action, prompt in set do
			local on = opts.open ~= false and (action ~= "Toast" or opts.seated == true)
			if prompt.Enabled ~= on then
				prompt.Enabled = on
			end
		end
	end

	return { offer = offer }
end

return CelebPrompts
