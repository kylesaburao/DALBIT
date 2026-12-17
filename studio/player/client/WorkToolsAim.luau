--!strict
-- WorkToolsAim: the work tools' pick boxes and the aim's pick (brief 61 item 88; mech-design.md section 2 "Targets"),
-- WorkTools' part. It keeps every BasePart under workspace[WorkGearNames.Folder] (found as it appears) with its key
-- (WorkGearRules.targetKey of its Attr.TargetKind and Attr.TargetId, read again when either changes) and what the key
-- takes now (resolve, a WorkToolsRules.resolve over the State); only a box with a current use is a candidate, centred on
-- the box or on the offer's point (centre). A pick casts the viewport point's ray at the folder alone and hands the
-- candidates to WorkGearRules.pick, with the gamepad's assist or not, reach measured from the character's root. The
-- pick fills reused records, so a frame's pick makes no tables.
--
--   WorkToolsAim.new(scope, opts) -> Aim
--     opts.reach, opts.tolerance        WorkConfig.Client.StationReach and WorkGearConfig.Aim.Tolerance
--     opts.resolve(key) -> Resolved?    what the key takes now
--     opts.centre(r, boxCentre) -> Vec  WorkToolsRules' centre
--   aim.refresh()                       resolves every box again (the State changed)
--   aim.partOf(key) -> BasePart?        the first live box of that key
--   aim.resolvedOf(key?) -> Resolved?   what that key's box takes now
--   aim.pickAt(x, y, assist, root) -> string?   the key a press at viewport (x, y) takes
--   aim.inReach(key, root) -> boolean   the key's live box is within reach of root
--   aim.row(camera, root) -> { string } the live keys in reach and on screen, left to right
-- Types: Aim, Opts. ModuleScript at ReplicatedStorage.DalbitPlayer.WorkToolsAim. Mirror of
-- studio/player/client/WorkToolsAim.luau.
local Scope = require("../DalbitShared/Scope")
local WorkGearNames = require("../DalbitWork/WorkGearNames")
local WorkGearRules = require("../DalbitWork/WorkGearRules")
local WorkToolsRules = require("./WorkToolsRules")

local WorkToolsAim = {}

type Resolved = WorkToolsRules.Resolved
type Box = { key: string?, resolved: Resolved?, centre: { number }, conns: { RBXScriptConnection } }

export type Opts = {
	reach: number,
	tolerance: number,
	resolve: (key: string) -> Resolved?,
	centre: (r: Resolved, boxCentre: { number }) -> { number },
}
export type Aim = {
	refresh: () -> (),
	partOf: (key: string) -> BasePart?,
	resolvedOf: (key: string?) -> Resolved?,
	pickAt: (x: number, y: number, assist: boolean, root: BasePart?) -> string?,
	inReach: (key: string, root: BasePart?) -> boolean,
	row: (camera: Camera, root: BasePart?) -> { string },
}

local ATTR = WorkGearNames.Attr
local BASE_PART = "BasePart"

local function setVec(v: { number }, p: Vector3)
	v[1], v[2], v[3] = p.X, p.Y, p.Z
end

local function readKey(part: BasePart): string?
	local kind, id = part:GetAttribute(ATTR.TargetKind), part:GetAttribute(ATTR.TargetId)
	if type(kind) ~= "string" then
		return nil
	end
	return WorkGearRules.targetKey(kind, if type(id) == "string" then id else nil)
end

-- the box set: each box's key and resolve, kept as boxes come, change and go
local function boxSet(scope: Scope.Scope, opts: Opts, params: RaycastParams)
	local boxes: { [BasePart]: Box } = {}
	local partByKey: { [string]: BasePart? } = {}
	-- A target may have several pick boxes. Streaming changes only that target's membership.
	local members: { [string]: { [BasePart]: boolean } } = {}
	local function remove(part: BasePart, box: Box)
		local key = box.key
		if key ~= nil and box.resolved ~= nil then
			local group = members[key]
			group[part] = nil
			if partByKey[key] == part then
				partByKey[key] = next(group)
				if partByKey[key] == nil then
					members[key] = nil
				end
			end
		end
	end
	local function index(part: BasePart, box: Box)
		local key = box.key
		box.resolved = if key ~= nil then opts.resolve(key) else nil
		if key ~= nil and box.resolved ~= nil then
			local group = members[key]
			if group == nil then
				group = {}
				members[key] = group
				partByKey[key] = part
			end
			group[part] = true
		end
	end
	local function refresh()
		table.clear(partByKey)
		table.clear(members)
		for part, box in boxes do
			index(part, box)
		end
	end
	local function add(inst: Instance)
		if not inst:IsA(BASE_PART) or boxes[inst :: BasePart] ~= nil then
			return
		end
		local part = inst :: BasePart
		local box: Box = { key = readKey(part), resolved = nil, centre = { 0, 0, 0 }, conns = {} }
		local function changed()
			remove(part, box)
			box.key = readKey(part)
			index(part, box)
		end
		table.insert(box.conns, part:GetAttributeChangedSignal(ATTR.TargetKind):Connect(changed))
		table.insert(box.conns, part:GetAttributeChangedSignal(ATTR.TargetId):Connect(changed))
		boxes[part] = box
		index(part, box)
	end
	local function drop(inst: Instance)
		local box = boxes[inst :: BasePart]
		if box == nil then
			return
		end
		for _, c in box.conns do
			c:Disconnect()
		end
		remove(inst :: BasePart, box)
		boxes[inst :: BasePart] = nil
	end
	local watched = false
	local function watch(folder: Instance)
		if watched then
			return
		end
		watched = true
		params.FilterDescendantsInstances = { folder }
		scope:add(folder.DescendantAdded:Connect(add))
		scope:add(folder.DescendantRemoving:Connect(drop))
		for _, d in folder:GetDescendants() do
			add(d)
		end
	end
	local found = workspace:FindFirstChild(WorkGearNames.Folder)
	if found ~= nil then
		watch(found)
	end
	scope:add(workspace.ChildAdded:Connect(function(c: Instance)
		if c.Name == WorkGearNames.Folder then
			watch(c)
		end
	end))
	scope:add(function()
		for part in boxes do
			drop(part)
		end
	end)
	return boxes, partByKey, refresh, function(): boolean
		return watched
	end
end

function WorkToolsAim.new(scope: Scope.Scope, opts: Opts): Aim
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local boxes, partByKey, refresh, watching = boxSet(scope, opts, params)
	-- the pick's reused records
	local candidates: { WorkGearRules.Candidate } = {}
	local pool: { WorkGearRules.Candidate } = {}
	local ray: WorkGearRules.Ray = { origin = { 0, 0, 0 }, dir = { 0, 0, 0 } }
	local pickOpts: WorkGearRules.PickOpts =
		{ assist = false, tolerance = opts.tolerance, reach = opts.reach, from = { 0, 0, 0 } }

	local function fill(hitPart: Instance?, assist: boolean)
		local n = 0
		for part, box in boxes do
			local resolved, key = box.resolved, box.key
			if resolved ~= nil and key ~= nil and (assist or part == hitPart) then
				n += 1
				local rec = pool[n]
				if rec == nil then
					rec = { key = key, center = box.centre, hit = false }
					pool[n] = rec
				end
				setVec(box.centre, part.Position)
				rec.key, rec.center, rec.hit = key, opts.centre(resolved, box.centre), part == hitPart
				candidates[n] = rec
			end
		end
		for i = #candidates, n + 1, -1 do
			candidates[i] = nil
		end
	end

	local aim = {} :: Aim
	aim.refresh = refresh

	function aim.partOf(key: string): BasePart?
		return partByKey[key]
	end

	function aim.resolvedOf(key: string?): Resolved?
		local part = if key ~= nil then partByKey[key] else nil
		local box = if part ~= nil then boxes[part] else nil
		return if box ~= nil then box.resolved else nil
	end

	function aim.pickAt(x: number, y: number, assist: boolean, root: BasePart?): string?
		local camera = workspace.CurrentCamera
		if camera == nil or root == nil or not watching() then
			return nil
		end
		local unit = camera:ViewportPointToRay(x, y)
		local length = (camera.CFrame.Position - root.Position).Magnitude + opts.reach
		local hit = workspace:Raycast(unit.Origin, unit.Direction * length, params)
		setVec(ray.origin, unit.Origin)
		setVec(ray.dir, unit.Direction)
		setVec(pickOpts.from, root.Position)
		pickOpts.assist = assist
		fill(if hit ~= nil then hit.Instance else nil, assist)
		return WorkGearRules.pick(candidates, ray, pickOpts)
	end

	function aim.inReach(key: string, root: BasePart?): boolean
		local part = partByKey[key]
		local box = if part ~= nil then boxes[part] else nil
		local resolved = if box ~= nil then box.resolved else nil
		if part == nil or box == nil or resolved == nil or root == nil then
			return false
		end
		setVec(box.centre, part.Position)
		local c = opts.centre(resolved, box.centre)
		return (Vector3.new(c[1], c[2], c[3]) - root.Position).Magnitude <= opts.reach
	end

	function aim.row(camera: Camera, root: BasePart?): { string }
		local row: { { key: string, x: number } } = {}
		for key, part in partByKey do
			if part ~= nil then
				local at, onScreen = camera:WorldToViewportPoint(part.Position)
				if onScreen and aim.inReach(key, root) then
					table.insert(row, { key = key, x = at.X })
				end
			end
		end
		table.sort(row, function(a, b)
			return a.x < b.x
		end)
		local ordered: { string } = {}
		for _, e in row do
			table.insert(ordered, e.key)
		end
		return ordered
	end

	return aim
end

return table.freeze(WorkToolsAim)
