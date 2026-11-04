--!strict
-- A venue rig with no ClubRig script, rendered from its venue's show session (brief 42 answers 143 and 144; the
-- stadium's, built by studio/context/SeoulProduction.luau from seoul_production_fixtures.py): VenueRigSession's rig.
-- It finds the rig's fixture models as they stream in (each model under the rig carrying StadiumRigNames.Attr.Family)
-- and drops them as they leave, and each frame poses and lights them from the session frame. A head is the model named
-- by a manifest fixture's bindingKey (StadiumHeads); a laser is any other fixture model with a lens and beam targets
-- (StadiumLasers), matched to the room's laser frame whose projectorId is its name. So the plan's family values (data
-- the client tables don't carry) are never compared.
--   StadiumRig.new(root, deps) -> Rig
--     the rig over root (the rig model), its fixture models present now bound at the first frame. deps.manifest is the
--     venue's manifest (its heads by bindingKey and fixture id), deps.heads and deps.lasers their values
--     (StadiumHeads.Values, StadiumLasers.Values), deps.warn Roblox's warn (each reason warned once)
--   StadiumRig.watch(rig, scope)
--     the rig's DescendantAdded and DescendantRemoving connected into scope: a fixture model whose parts change is
--     bound again at the next frame (its pose kept), one that left the rig dropped
--   StadiumRig.render(rig, frame, dt)
--     binds what changed, then the frame (VenueShow.Frame): each head intent (frame.heads, frame.headCount) on the head
--     whose manifest fixture id it names (StadiumHeads.step and light), every head dark while the frame has none; the
--     room's laser frames (VenueStep.lasers) on their lasers, every laser dark while the frame has none; then one
--     workspace:BulkMoveTo of every head part that moved. An intent or laser frame naming no bound fixture is skipped,
--     warned once
--   StadiumRig.rest(rig)
--     every head at its rest and dark, every laser dark with its beams' ends as built: the rig as built
--   StadiumRig.counts(rig) -> (heads, lasers)
--     the heads and lasers bound
-- Allocation per frame: none but the moved parts' frames (CFrames) and a NumberSequence per new level step and full
-- transparency, made once. State: each rig's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumRig. Mirror of studio/club/client/StadiumRig.luau.
local StadiumHeads = require("./StadiumHeads")
local StadiumLasers = require("./StadiumLasers")
local StadiumRigNames = require("./StadiumRigNames")
local VenueShow = require("./VenueShow")
local VenueStep = require("./VenueStep")
local ShowTypes = require("./Show/ShowTypes")
local Scope = require("../DalbitShared/Scope")

type Head = StadiumHeads.Head
type Laser = StadiumLasers.Laser

local MODULE = "StadiumRig"
local A = StadiumRigNames.Attr

export type Deps = {
	manifest: ShowTypes.Manifest,
	heads: StadiumHeads.Values,
	lasers: StadiumLasers.Values,
	warn: (message: string) -> (),
}
export type Rig = {
	root: Model,
	deps: Deps,
	-- the manifest's heads: index by bindingKey and by fixture id
	byKey: { [string]: number },
	byId: { [string]: number },
	heads: { [number]: Head },
	lasers: { [string]: Laser },
	headCount: number,
	laserCount: number,
	dirty: { [Model]: boolean },
	parts: { BasePart },
	frames: { CFrame },
	seqs: { [number]: { [number]: NumberSequence } },
	headsLit: boolean,
	lasersLit: boolean,
	warned: { [string]: boolean },
	seq: StadiumHeads.Seq,
	warnOnce: StadiumHeads.Warn,
}

local StadiumRig = {}

-- the fixture model inst belongs to (the nearest model up to the rig carrying the family attribute), or nil
local function fixtureOf(root: Model, inst: Instance): Model?
	local x: Instance? = inst
	while x ~= nil and x ~= root do
		if x:IsA("Model") and x:GetAttribute(A.Family) ~= nil then
			return x
		end
		x = x.Parent
	end
	return nil
end

local function mark(rig: Rig, inst: Instance)
	local model = fixtureOf(rig.root, inst)
	if model ~= nil then
		rig.dirty[model] = true
	end
end

function StadiumRig.new(root: Model, deps: Deps): Rig
	local rig: Rig
	local warned: { [string]: boolean } = {}
	local seqs: { [number]: { [number]: NumberSequence } } = {}
	rig = {
		root = root,
		deps = deps,
		byKey = {},
		byId = {},
		heads = {},
		lasers = {},
		headCount = 0,
		laserCount = 0,
		dirty = {},
		parts = {},
		frames = {},
		seqs = seqs,
		headsLit = false,
		lasersLit = false,
		warned = warned,
		-- a beam's Transparency at a level step, made once per full transparency and step
		seq = function(t: number, level: number): NumberSequence
			local byLevel = seqs[t]
			if byLevel == nil then
				byLevel = {}
				seqs[t] = byLevel
			end
			local found: NumberSequence? = byLevel[level]
			if found ~= nil then
				return found
			end
			local made = NumberSequence.new(1 - (1 - t) * level)
			byLevel[level] = made
			return made
		end,
		warnOnce = function(key: string, message: string)
			if warned[key] == nil then
				warned[key] = true
				deps.warn(MODULE .. ": " .. message)
			end
		end,
	}
	for i, f in deps.manifest.fixtures do
		rig.byKey[f.bindingKey], rig.byId[f.id] = i, i
	end
	for _, d in root:GetDescendants() do
		mark(rig, d)
	end
	return rig
end

function StadiumRig.watch(rig: Rig, scope: Scope.Scope)
	scope:add(rig.root.DescendantAdded:Connect(function(d: Instance)
		mark(rig, d)
	end))
	scope:add(rig.root.DescendantRemoving:Connect(function(d: Instance)
		mark(rig, d)
	end))
end

-- one changed fixture model bound again, or dropped when it left the rig
local function bind(rig: Rig, model: Model)
	local inRig = model:IsDescendantOf(rig.root)
	local index = rig.byKey[model.Name]
	if index ~= nil then
		local fixture = rig.deps.manifest.fixtures[index]
		local old = rig.heads[index]
		local new = if inRig then StadiumHeads.bind(model, fixture, old, rig.warnOnce) else nil
		if inRig and model:GetAttribute(A.Id) ~= fixture.id then
			rig.warnOnce(model.Name .. ":id", "head " .. model.Name .. "'s " .. A.Id .. " isn't its manifest id")
		end
		rig.headCount += (if new ~= nil then 1 else 0) - (if old ~= nil then 1 else 0)
		if new ~= nil then
			rig.heads[index] = new
		else
			rig.heads[index] = nil
		end
		return
	end
	local old = rig.lasers[model.Name]
	local new = if inRig then StadiumLasers.bind(model, rig.warnOnce) else nil
	rig.laserCount += (if new ~= nil then 1 else 0) - (if old ~= nil then 1 else 0)
	if new ~= nil then
		rig.lasers[model.Name] = new
	else
		rig.lasers[model.Name] = nil
	end
end

local function refresh(rig: Rig)
	if next(rig.dirty) == nil then
		return
	end
	local dirty = rig.dirty
	rig.dirty = {}
	for model in dirty do
		bind(rig, model)
	end
end

local function heads(rig: Rig, frame: VenueShow.Frame, dt: number)
	local values = rig.deps.heads
	if frame.headCount == 0 then
		if rig.headsLit then
			rig.headsLit = false
			for _, h in rig.heads do
				StadiumHeads.dark(h, values, rig.seq)
			end
		end
		return
	end
	rig.headsLit = true
	for i = 1, frame.headCount do
		local intent = frame.heads[i]
		local index = rig.byId[intent.fixtureId]
		local h = if index ~= nil then rig.heads[index] else nil
		if h ~= nil then
			StadiumHeads.step(h, intent, dt, rig.parts, rig.frames)
			StadiumHeads.light(h, intent, values, rig.seq)
		else
			rig.warnOnce(
				"head",
				"an intent names a head that isn't bound (not streamed in, or not built); it is skipped"
			)
		end
	end
end

local function lasers(rig: Rig, frame: VenueShow.Frame)
	local list = VenueStep.lasers(frame)
	if list == nil then
		if rig.lasersLit then
			rig.lasersLit = false
			for _, l in rig.lasers do
				StadiumLasers.dark(l)
			end
		end
		return
	end
	rig.lasersLit = true
	for _, f in list do
		local l = rig.lasers[f.projectorId]
		if l ~= nil then
			StadiumLasers.write(l, f, rig.deps.lasers, rig.seq, rig.warnOnce)
		else
			rig.warnOnce(
				"laser",
				"a laser frame names a laser that isn't bound (not streamed in, or not built); it is skipped"
			)
		end
	end
end

-- the frame's moved parts in one move
local function move(rig: Rig)
	if #rig.parts > 0 then
		workspace:BulkMoveTo(rig.parts, rig.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	table.clear(rig.parts)
	table.clear(rig.frames)
end

function StadiumRig.render(rig: Rig, frame: VenueShow.Frame, dt: number)
	refresh(rig)
	heads(rig, frame, dt)
	lasers(rig, frame)
	move(rig)
end

function StadiumRig.rest(rig: Rig)
	refresh(rig)
	for _, h in rig.heads do
		StadiumHeads.rest(h, rig.parts, rig.frames)
		StadiumHeads.dark(h, rig.deps.heads, rig.seq)
	end
	for _, l in rig.lasers do
		StadiumLasers.rest(l)
	end
	rig.headsLit, rig.lasersLit = false, false
	move(rig)
end

function StadiumRig.counts(rig: Rig): (number, number)
	return rig.headCount, rig.laserCount
end

return table.freeze(StadiumRig)
