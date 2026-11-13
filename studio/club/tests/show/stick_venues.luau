--!strict
-- Offline test of the glowsticks over the venues (brief 46 item 51): the real StickColor script and VenueStickWash on small
-- stand-ins for the place. It checks ECLIPSE's sticks are ClubLife's alone, wherever the player is outside the stadium: a
-- stick in ECLIPSE's box takes ClubLife's wash whatever the stadium publishes, a stick outside is its own colour, none in
-- the box stays its own until ClubRig has published; and that in the stadium a stick in its box takes the stadium's wash,
-- one from its crowd folder too, a stick outside its box its own, its own before a wash arrives, and ClubLife's values
-- while its Configuration hasn't arrived. VenueStickWash: writes the wash once per change on the attribute the venue's
-- Configuration names, waits for a Configuration warned once, and clear takes it off. ECLIPSE's writer, ClubRigLook, is
-- rave.luau's (its "ClubRig publishes what it shows for the glowsticks"). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stick_venues.luau studio/club/client/StickColor.client.luau studio/club/client/StickTone.luau studio/club/client/VenueStickWash.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The boxes, colours and
-- names are the test's own but the attribute names, which are ClubClientNames'.
local stickSrc, toneSrc, washSrc = ...
local ClubClientNames = require("../../client/ClubClientNames")
local ClubThrowNames = require("../../client/ClubThrowNames")
local ClubWarn = require("../../client/ClubWarn")
local ClubZone = require("../../client/ClubZone")

local C, G = ClubClientNames.Config, ClubClientNames.Geometry

local failed, passed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print((if ok then "PASS " else "FAIL ") .. what)
end

-- a signal the test fires
local function signal(): any
	local s: any = { conns = {} }
	function s.Connect(self: any, fn: (...any) -> ()): any
		local c: any = { fn = fn, live = true }
		function c.Disconnect(me: any)
			me.live = false
		end
		table.insert(self.conns, c)
		return c
	end
	function s.Fire(self: any, ...: any)
		for _, c: any in table.clone(self.conns) do
			if c.live then
				c.fn(...)
			end
		end
	end
	return s
end

-- a stand-in Instance: a name, attributes and children
local function inst(class: string, name: string, parent: any): any
	local x: any = { ClassName = class, Name = name, Parent = parent, attrs = {}, kids = {}, ChildAdded = signal() }
	function x.GetAttribute(self: any, a: string): any
		return self.attrs[a]
	end
	function x.SetAttribute(self: any, a: string, v: any)
		self.attrs[a] = v
	end
	function x.GetChildren(self: any): { any }
		return self.kids
	end
	function x.FindFirstChild(self: any, n: string): any
		for _, k in self.kids do
			if k.Name == n then
				return k
			end
		end
		return nil
	end
	function x.WaitForChild(self: any, n: string): any
		return assert(self:FindFirstChild(n), n)
	end
	function x.FindFirstChildOfClass(self: any, cn: string): any
		for _, k in self.kids do
			if k.ClassName == cn then
				return k
			end
		end
		return nil
	end
	function x.IsA(self: any, cn: string): boolean
		return self.ClassName == cn
	end
	if parent ~= nil then
		table.insert(parent.kids, x)
	end
	return x
end

local Color3Mock = {
	new = function(r: number, g: number, b: number): any
		return { R = r, G = g, B = b }
	end,
}
local function vec(x: number, y: number, z: number): any
	return { X = x, Y = y, Z = z }
end

local STICK = "Stick"
local workspaceMock = inst("Workspace", "Workspace", nil)
local replicated = inst("ReplicatedStorage", "ReplicatedStorage", nil)
local runService: any = { RenderStepped = signal() }
local localPlayer: any = inst("Player", "Me", nil)
local playersMock: any = {
	LocalPlayer = localPlayer,
	GetPlayers = function(_: any): { any }
		return { localPlayer }
	end,
}
local gameMock: any = {
	GetService = function(_: any, name: string): any
		if name == "Players" then
			return playersMock
		elseif name == "ReplicatedStorage" then
			return replicated
		end
		assert(name == "RunService", name)
		return runService
	end,
}

-- each scan is one resume of the script's scan thread; task.wait yields it
local scanThread: thread? = nil
local taskMock: any = {
	spawn = function(fn: () -> ())
		scanThread = coroutine.create(fn)
		assert(coroutine.resume(scanThread :: thread))
	end,
	wait = function(_: number)
		coroutine.yield()
	end,
}
local function rescan()
	assert(coroutine.resume(scanThread :: thread))
end

local warnings: { string } = {}
local function loadInto(src: string, name: string, modules: { [string]: any }): any
	local function requireFn(x: string): any
		local key = string.match(x, "^%./(.+)$")
		local m = modules[key :: string]
		assert(m ~= nil, name .. " requires " .. x)
		return m
	end
	local f = assert(loadstring(src, name))
	setfenv(
		f,
		setmetatable({
			game = gameMock,
			workspace = workspaceMock,
			script = { Destroying = signal() },
			require = requireFn,
			task = taskMock,
			Color3 = Color3Mock,
			warn = function(m: string)
				table.insert(warnings, m)
			end,
		}, { __index = getfenv() }) :: any
	)
	return f()
end

-- the venues
local WASH_ATTR = "WashColor"
local OWN, OWN_LIGHT = Color3Mock.new(0.5, 0, 0.5), Color3Mock.new(0.4, 0, 0.4)
local CLUB_WASH, STADIUM_WASH = Color3Mock.new(0, 0, 1), Color3Mock.new(1, 0, 0)
local CLUB_POINT, STADIUM_POINT = vec(0, 0, 0), vec(1000, 0, 0)
local function venueConfig(name: string, centre: any, crowd: string): any
	local c = inst("Configuration", name, replicated)
	c.attrs[G.ClubMin] = vec(centre.X - 10, -10, -10)
	c.attrs[G.ClubMax] = vec(centre.X + 10, 10, 10)
	c.attrs[C.CrowdFolder] = crowd
	c.attrs[C.StickName] = STICK
	c.attrs[C.StickScan] = 1
	c.attrs[C.StickFade] = 1
	c.attrs[C.StickColor] = OWN
	c.attrs[C.StickLightColor] = OWN_LIGHT
	c.attrs[C.StickWashAttribute] = WASH_ATTR
	c.attrs[C.ReduceMotion] = "Calm"
	return c
end
local life = venueConfig(ClubClientNames.Inst.ClubLife, CLUB_POINT, "ClubCrowd")
local STADIUM = "StadiumLife"
local stadium = venueConfig(STADIUM, STADIUM_POINT, "StadiumCrowd")
stadium.Parent = nil
table.remove(replicated.kids, table.find(replicated.kids, stadium))
local configHere: any = nil
local hereId: string? = nil
local hereStub = {
	at = function(_: any): string?
		return hereId
	end,
	config = function(_: string): any
		return configHere
	end,
	-- each venue's frame at the identity (Kit.world's terms): plan x = X, plan y = -Z, plan z = Y; the boxes are the
	-- test's own plate boxes, the same both ways round
	toPlate = function(_: any, p: any): (number, number, number)
		return p.X, -p.Z, p.Y
	end,
}

local tone = loadInto(toneSrc, "StickTone", { ClubZone = ClubZone })
loadInto(stickSrc, "StickColor", {
	ClubClientNames = ClubClientNames,
	ClubThrowNames = ClubThrowNames,
	StickTone = tone,
	VenueHere = hereStub,
	VenueNames = { Default = "eclipse" },
})

-- a body in a crowd folder holding a stick at a point
local function crowdStick(folderName: string, point: any): any
	local folder = workspaceMock:FindFirstChild(folderName)
	if folder == nil then
		folder = inst("Folder", folderName, workspaceMock)
	end
	local body = inst("Model", "Body", folder)
	local stick = inst("BasePart", STICK, body)
	stick.Position, stick.Color = point, OWN
	inst("PointLight", "Light", stick).Color = OWN_LIGHT
	return stick
end
local function same(a: any, b: any): boolean
	return a.R == b.R and a.G == b.G and a.B == b.B
end
-- enough frames for any fade to finish, at a rescan
local function settle()
	rescan()
	for _ = 1, 3 do
		runService.RenderStepped:Fire(1)
	end
end
localPlayer.Character = inst("Model", "Character", nil)
local playerRoot = inst("BasePart", ClubClientNames.Character.RootPart, localPlayer.Character)
playerRoot.Position = CLUB_POINT

local clubStick = crowdStick("ClubCrowd", CLUB_POINT)
local stadiumStick = crowdStick("StadiumCrowd", STADIUM_POINT)

-- ECLIPSE's own, the player at the club or nowhere
hereId = "eclipse"
settle()
check(same(clubStick.Color, OWN), "at ECLIPSE: a stick is its own colour until ClubRig has published a wash")
life.attrs[WASH_ATTR] = CLUB_WASH
stadium.attrs[WASH_ATTR] = STADIUM_WASH
settle()
check(same(clubStick.Color, CLUB_WASH), "at ECLIPSE: a stick in its box takes ClubLife's wash, not the stadium's")
check(same(clubStick:FindFirstChildOfClass("PointLight").Color, CLUB_WASH), "and its light")
check(same(stadiumStick.Color, OWN), "a stadium crowd's stick isn't scanned from ECLIPSE")
hereId = nil
settle()
check(same(clubStick.Color, CLUB_WASH), "in no venue: ClubLife's, as before")
hereId = "eclipse"
life.attrs[WASH_ATTR] = nil
settle()
check(same(clubStick.Color, OWN), "at ECLIPSE: no wash published, its own colour")
life.attrs[WASH_ATTR] = CLUB_WASH

-- the stadium
hereId = "hanmadang"
playerRoot.Position = STADIUM_POINT
settle()
check(
	same(stadiumStick.Color, OWN),
	"in the stadium with its Configuration not there: ClubLife's box, the stick outside it"
)
configHere = stadium
settle()
check(same(stadiumStick.Color, STADIUM_WASH), "in the stadium: its crowd's stick takes the stadium's wash")
check(same(stadiumStick:FindFirstChildOfClass("PointLight").Color, STADIUM_WASH), "and its light")
check(same(clubStick.Color, OWN), "ECLIPSE's box isn't the stadium's: a stick there fades to its own")
local held = inst("BasePart", STICK, localPlayer.Character)
held.Position, held.Color = STADIUM_POINT, OWN
settle()
check(same(held.Color, STADIUM_WASH), "a player's held stick in the stadium takes the stadium's wash")
stadium.attrs[WASH_ATTR] = nil
settle()
check(same(stadiumStick.Color, OWN), "in the stadium: no wash yet, its own colour")

-- back at ECLIPSE: nothing kept from the stadium
hereId = "eclipse"
settle()
check(same(clubStick.Color, CLUB_WASH), "back at ECLIPSE: ClubLife's wash again")

-- VenueStickWash
table.clear(warnings)
local washModule = loadInto(washSrc, "VenueStickWash", {
	ClubClientNames = ClubClientNames,
	ClubWarn = ClubWarn,
	["Show/ShowTypes"] = {},
})
local noted = 0
local function note(m: string)
	noted += 1
	table.insert(warnings, m)
end
local p = washModule.new(STADIUM, note)
local RED = { x = 1, y = 0, z = 0 }
washModule.write(p, RED)
washModule.write(p, RED)
check(noted == 1, "no Configuration yet: warned once, and tried again")
stadium.Parent = replicated
table.insert(replicated.kids, stadium)
local sets = 0
local realSet = stadium.SetAttribute
stadium.SetAttribute = function(self: any, a: string, v: any)
	sets += 1
	realSet(self, a, v)
end
washModule.write(p, RED)
check(
	same(stadium.attrs[WASH_ATTR], Color3Mock.new(1, 0, 0)),
	"the wash lands on the attribute the Configuration names"
)
washModule.write(p, { x = 1, y = 0, z = 0 })
check(sets == 1, "the same colour isn't written again")
washModule.write(p, { x = 0, y = 1, z = 0 })
check(sets == 2 and stadium.attrs[WASH_ATTR].G == 1, "a changed colour is")
washModule.clear(p)
check(stadium.attrs[WASH_ATTR] == nil, "clear takes it off, so the sticks go back to their own colour")
local nameless = washModule.new(nil, note)
noted = 0
washModule.write(nameless, RED)
washModule.write(nameless, RED)
check(noted == 1, "a venue naming no Configuration: warned once")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} test(s) failed`)
end
