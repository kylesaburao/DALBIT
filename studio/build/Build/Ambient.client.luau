-- The shared client motion script (item 19.4; README section 13): slow, small ambient motion on each client, never on
-- the server, so nothing replicates and the snapshot stays stable. Build.motion clones it once into a Building's
-- root, sets every Kit.Motion value as an attribute on its parent and enables it (RunContext Client). It finds the
-- moving pieces by their CollectionService tags (the attributes FlickerTag, FanTag, SwayTag, SteamTag), follows them
-- as they stream in and out (GetInstanceAddedSignal / GetInstanceRemovedSignal), assumes no parent model, keeps each
-- piece's rest state and moves only those within the Range attribute of the camera. Per effect: fire lights
-- flicker between FlickerMin and their rest brightness, fans' Blades models turn about their Pivot attribute at
-- FanSpeed, tree canopies lean SwayAngle either way over SwayPeriod, and stone-pot steam emitters take the Steam
-- values. Phase 5c2 step 12 writes the effects' bodies; 5c3 extends it.
-- Mirror of studio/build/Build/Ambient.client.luau in the project folder.
local RunService = game:GetService("RunService")
if not RunService:IsClient() then
	return
end
local CollectionService = game:GetService("CollectionService")

local root = script.Parent
local function value(name)
	return root:GetAttribute(name)
end

-- tracked pieces per effect: piece -> its rest state
local tracked = {}

-- one effect: the tag attribute naming its pieces, what to keep of a piece at rest, and how to move it at time t
local effects = {
	Flicker = {
		tag = "FlickerTag",
		rest = function(piece)
			return { brightness = piece:IsA("Light") and piece.Brightness or nil }
		end,
		step = function(_piece, _rest, _t) end,
	},
	Fan = {
		tag = "FanTag",
		rest = function(piece)
			return { pivot = piece:GetAttribute("Pivot") }
		end,
		step = function(_piece, _rest, _t) end,
	},
	Sway = {
		tag = "SwayTag",
		rest = function(piece)
			return { cframe = piece:IsA("BasePart") and piece.CFrame or nil }
		end,
		step = function(_piece, _rest, _t) end,
	},
	Steam = {
		tag = "SteamTag",
		rest = function(_piece)
			return {}
		end,
		step = function(_piece, _rest, _t) end,
	},
}

local connections = {}
local function watch(name, effect)
	local tag = value(effect.tag)
	if type(tag) ~= "string" then
		return
	end
	tracked[name] = {}
	local function add(piece)
		if piece:IsDescendantOf(root) then
			tracked[name][piece] = effect.rest(piece)
		end
	end
	for _, piece in CollectionService:GetTagged(tag) do
		add(piece)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(function(piece)
		tracked[name][piece] = nil
	end))
end

for name, effect in effects do
	watch(name, effect)
end

-- a piece's position, for the camera range: a part's, a model's pivot, else its parent part's
local function where(piece)
	if piece:IsA("BasePart") then
		return piece.Position
	elseif piece:IsA("Model") then
		return piece:GetPivot().Position
	end
	local p = piece:FindFirstAncestorWhichIsA("BasePart")
	return p and p.Position
end

local start = os.clock()
RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	local range = value("Range")
	if not camera or type(range) ~= "number" then
		return
	end
	local eye = camera.CFrame.Position
	local t = os.clock() - start
	for name, pieces in tracked do
		local effect = effects[name]
		for piece, rest in pieces do
			local at = where(piece)
			if at and (at - eye).Magnitude <= range then
				effect.step(piece, rest, t)
			end
		end
	end
end)

script.Destroying:Connect(function()
	for _, c in connections do
		c:Disconnect()
	end
end)
