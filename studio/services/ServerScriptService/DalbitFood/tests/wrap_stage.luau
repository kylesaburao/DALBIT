-- The new-wrapper stand-ins the tools' Roblox-side offline tests share (tool_grip, tool_pose): Instance, CFrame,
-- Vector3, typeof, fadeOut (an Animator's stopped tracks done fading) and a module loader, for a server module's source
-- loaded on them (as studio/club/tests/djgear.luau loads Club). Not a suite itself (no run line); each test file
-- requires it.
--   Every stand-in Instance is one record behind any number of wrappers: each read of an Instance (a child, a parent,
-- a part, a playing track) hands out a new wrapper, as Roblox does once the old wrapper has been collected. So a table
-- keyed by a wrapper misses on the next read, and only what lives on the Instance itself (its attributes, its
-- children, its tracks) is found again. The collection itself can't happen offline (the stand-ins are plain tables,
-- held for as long as a test holds them); the new wrapper per read is what it leaves behind.
--   CFrame is a translation only (the offsets under test have no rotation): CFrame.Angles is the identity, and
-- CFrame.fromMatrix keeps only its position (the turn a grip gives is ToolGrip's, tested in tool_seat.luau).
local Stage = {}

-- ---------------------------------------------------------------- Vector3
local V3 = {}
V3.__index = V3
V3.__eq = function(a, b)
	return math.abs(a.X - b.X) < 1e-9 and math.abs(a.Y - b.Y) < 1e-9 and math.abs(a.Z - b.Z) < 1e-9
end
V3.__mul = function(a, k)
	return setmetatable({ X = a.X * k, Y = a.Y * k, Z = a.Z * k }, V3)
end
V3.__tostring = function(a)
	return string.format("Vector3(%g, %g, %g)", a.X, a.Y, a.Z)
end
local Vector3 = {
	new = function(x, y, z)
		return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
	end,
}
Vector3.zero = Vector3.new(0, 0, 0)

-- ---------------------------------------------------------------- CFrame
local CF = {}
local function cframe(x, y, z)
	return setmetatable({ x = x, y = y, z = z }, CF)
end
local CFMethods = {}
function CFMethods.ToObjectSpace(self, other)
	return cframe(other.x - self.x, other.y - self.y, other.z - self.z)
end
CF.__index = function(self, k)
	if k == "Position" then
		return Vector3.new(self.x, self.y, self.z)
	elseif k == "Rotation" then
		return cframe(0, 0, 0)
	elseif k == "XVector" then
		return Vector3.new(1, 0, 0)
	elseif k == "YVector" then
		return Vector3.new(0, 1, 0)
	elseif k == "ZVector" then
		return Vector3.new(0, 0, 1)
	end
	return CFMethods[k]
end
CF.__eq = function(a, b)
	return math.abs(a.x - b.x) < 1e-9 and math.abs(a.y - b.y) < 1e-9 and math.abs(a.z - b.z) < 1e-9
end
CF.__mul = function(a, b)
	return cframe(a.x + b.x, a.y + b.y, a.z + b.z)
end
CF.__add = function(a, v)
	return cframe(a.x + v.X, a.y + v.Y, a.z + v.Z)
end
CF.__tostring = function(a)
	return string.format("CFrame(%g, %g, %g)", a.x, a.y, a.z)
end
local CFrame = {
	-- CFrame.new(x, y, z), or CFrame.new(position) from a Vector3
	new = function(x, y, z)
		if getmetatable(x) == V3 then
			return cframe(x.X, x.Y, x.Z)
		end
		return cframe(x or 0, y or 0, z or 0)
	end,
}
CFrame.identity = CFrame.new(0, 0, 0)
CFrame.Angles = function(_x, _y, _z)
	return cframe(0, 0, 0)
end
CFrame.fromMatrix = function(pos, _right, _up, _back)
	return cframe(pos.X, pos.Y, pos.Z)
end

-- ---------------------------------------------------------------- Instance: one record, a new wrapper at every read
local REC = {} -- the wrapper's key to its record
local wrap
local function unwrap(v)
	if type(v) == "table" and rawget(v, REC) ~= nil then
		return rawget(v, REC)
	end
	return v
end
local function isRecord(v)
	return type(v) == "table" and v.isRecord == true
end
local function record(class, name)
	return { isRecord = true, ClassName = class, Name = name or class, attrs = {}, children = {}, tracks = {} }
end

local methods = {}
function methods.FindFirstChild(self, name)
	for _, c in unwrap(self).children do
		if c.Name == name then
			return wrap(c)
		end
	end
	return nil
end
function methods.FindFirstChildOfClass(self, class)
	for _, c in unwrap(self).children do
		if c.ClassName == class then
			return wrap(c)
		end
	end
	return nil
end
function methods.GetChildren(self)
	local out = {}
	for _, c in unwrap(self).children do
		table.insert(out, wrap(c))
	end
	return out
end
function methods.GetDescendants(self)
	local out = {}
	local function walk(r)
		for _, c in r.children do
			table.insert(out, wrap(c))
			walk(c)
		end
	end
	walk(unwrap(self))
	return out
end
function methods.IsA(self, class)
	local r = unwrap(self)
	return r.ClassName == class or (class == "BasePart" and r.ClassName == "Part")
end
function methods.GetAttribute(self, name)
	return unwrap(self).attrs[name]
end
function methods.SetAttribute(self, name, value)
	unwrap(self).attrs[name] = value
end
function methods.GetPivot(self)
	local r = unwrap(self)
	if r.ClassName == "Model" then
		local primary = r.PrimaryPart or r.children[1]
		return if r.pivot ~= nil then r.pivot else primary.CFrame
	end
	return r.CFrame
end
function methods.PivotTo(self, cf)
	unwrap(self).pivot = cf
end
-- a model's `height` when a test set one (a look standing for its real build), else its parts' bounding box
function methods.GetExtentsSize(self)
	local r = unwrap(self)
	if r.height ~= nil then
		return Vector3.new(1, r.height, 1)
	end
	local lo, hi = nil, nil
	for _, d in methods.GetDescendants(self) do
		local p = unwrap(d)
		if p.ClassName == "Part" then
			local c, h = p.CFrame, p.Size * 0.5
			local a = { c.x - h.X, c.y - h.Y, c.z - h.Z }
			local b = { c.x + h.X, c.y + h.Y, c.z + h.Z }
			lo = lo or table.clone(a)
			hi = hi or table.clone(b)
			for i = 1, 3 do
				lo[i], hi[i] = math.min(lo[i], a[i]), math.max(hi[i], b[i])
			end
		end
	end
	if lo == nil then
		return Vector3.new(0, 0, 0)
	end
	return Vector3.new(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3])
end
function methods.Destroy(self)
	wrap(unwrap(self)).Parent = nil
end
-- an Animator's: a loaded track (its Animation the record of the one passed), the tracks playing; a track's Play and
-- Stop. As on Roblox, a stopped track fades out: Stop sets its WeightTarget to 0 and it stays listed as playing until
-- the fade ends (Stage.fadeOut, time passing)
function methods.LoadAnimation(self, animation)
	local track = record("AnimationTrack")
	track.Animation = unwrap(animation)
	track.IsPlaying = false
	track.WeightTarget = 0
	table.insert(unwrap(self).tracks, track)
	return wrap(track)
end
function methods.GetPlayingAnimationTracks(self)
	local out = {}
	for _, t in unwrap(self).tracks do
		if t.IsPlaying then
			table.insert(out, wrap(t))
		end
	end
	return out
end
function methods.Play(self)
	local track = unwrap(self)
	track.IsPlaying = true
	track.WeightTarget = 1
end
function methods.Stop(self)
	unwrap(self).WeightTarget = 0
end

-- time passing on an Animator: every stopped track's fade ends, and it no longer plays
local function fadeOut(animator)
	for _, t in unwrap(animator).tracks do
		if t.WeightTarget <= 0 then
			t.IsPlaying = false
		end
	end
end

local Meta = {}
Meta.__index = function(self, k)
	if methods[k] ~= nil then
		return methods[k]
	end
	local v = rawget(self, REC)[k]
	return if isRecord(v) then wrap(v) else v
end
Meta.__newindex = function(self, k, v)
	local r = rawget(self, REC)
	v = unwrap(v)
	if k == "Parent" then
		local old = r.Parent
		if old ~= nil then
			local i = table.find(old.children, r)
			if i ~= nil then
				table.remove(old.children, i)
			end
		end
		if v ~= nil then
			table.insert(v.children, r)
		end
	end
	r[k] = v
end
Meta.__eq = function(a, b)
	return rawget(a, REC) == rawget(b, REC)
end
wrap = function(r)
	return setmetatable({ [REC] = r }, Meta)
end

local Instance = {
	new = function(class)
		return wrap(record(class))
	end,
}
local function typeof(v)
	if type(v) == "table" and rawget(v, REC) ~= nil then
		return "Instance"
	elseif getmetatable(v) == CF then
		return "CFrame"
	elseif getmetatable(v) == V3 then
		return "Vector3"
	end
	return type(v)
end

-- a new wrapper of the same Instance (what a read after a collection hands out)
local function again(v)
	return wrap(unwrap(v))
end

-- a module's source loaded on the stand-ins: `requires` maps each require path it makes to a module, `extra` adds
-- globals (game, Enum); its warnings go into `warnings`
local function load(src, name, requires, extra, warnings)
	local globals = {
		require = function(path)
			return assert(requires[path], name .. ": no stand-in for require(" .. tostring(path) .. ")")
		end,
		CFrame = CFrame,
		Vector3 = Vector3,
		Instance = Instance,
		typeof = typeof,
		warn = function(message)
			table.insert(warnings, message)
		end,
	}
	for k, v in extra or {} do
		globals[k] = v
	end
	local f = assert(loadstring(src, name))
	setfenv(f, setmetatable(globals, { __index = _G }))
	return f()
end

Stage.CFrame = CFrame
Stage.Vector3 = Vector3
Stage.Instance = Instance
Stage.typeof = typeof
Stage.unwrap = unwrap
Stage.again = again
Stage.fadeOut = fadeOut
Stage.load = load
return Stage
