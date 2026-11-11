--!strict
-- WorkGearRules: the work tools as rules (brief 61 item 88, mech-design.md sections 2 and 7): which tool a press
-- takes, a chip's kit, a target's key, and which target a use press aims at. Pure Luau on plain values, no Roblox API;
-- requires WorkGearConfig, WorkGearNames and WorkNames, and WorkConfig for its types, so the offline test drives it
-- (studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau). ModuleScript at
-- ReplicatedStorage.DalbitWork.WorkGearRules.
--
--   WorkGearRules.toolFor(verb, step?, method?) -> string?
--       the tool key a press takes, or nil when any tool works or the verb names no tool yet. verb is the press's
--       WorkNames.Offer or WorkNames.Request name; for Offer.Step, step and method (a WorkConfig.Cook.Methods key and
--       one of its steps) name the tool (WorkGearConfig.Steps), and an unknown pair gives nil
--   WorkGearRules.kitFor(chipId, work) -> { string }
--       the chip's tool keys in order: its jobs (WorkConfig.Chips' jobs) in order, each verb's tools in
--       WorkGearNames.ToolOrder (Verb.Cook's are the distinct tools of WorkGearConfig.Steps), each tool once. work is
--       WorkConfig.build's Config. A chip or a verb the config does not have is an error
--   WorkGearRules.liveChips(work) -> { [string]: boolean }
--       the ids of the chips live this slice (WorkConfig.Chips'): every verb the chip holds is in WorkGearConfig.Live
--       or Beside, and at least one is in Live
--   WorkGearRules.liveKit(chipId, work) -> { string }
--       for a live chip, kitFor's kit from only its verbs in WorkGearConfig.Live (the tools this slice issues), in the
--       same order; for any other known chip none
--   WorkGearRules.targetKey(kind, id?) -> string
--       a target's key: the kind, then WorkGearNames.TargetSep and the id when there is one (an id may hold the
--       separator)
--   WorkGearRules.parseTarget(key) -> (string?, string?)
--       the kind and id of a key, split at the first separator; nil when the kind is not a WorkGearNames.Target
--   WorkGearRules.offerFor(offers, targetKey) -> offer?
--       the offer a pick box's key takes: the first whose target is that key exactly, else the first whose target is
--       the key's kind with no id (an id-less target takes any pick box of its kind); nil when none does, or the key
--       is not a target's. Any offer record with target: string? (JobRules' offers); an offer with no target is
--       never picked (it keeps its prompt)
--   WorkGearRules.toolOk(offerTool, heldTool) -> boolean
--       whether the tool out may make the press: anything does when offerTool is nil, else only that tool
--   WorkGearRules.pick(candidates, ray, opts) -> string?
--       the key of the target a use press takes. Each candidate is { key, center, hit? } (hit: the ray struck its pick
--       box); the ray is { origin, dir } (dir any non-zero length; a zero dir picks nothing). Reach is measured from
--       opts.from (the character, not the camera) to a candidate's centre, at most opts.reach. First the hit
--       candidate within reach (of several, the one nearest the ray's origin along it); else, only when opts.assist
--       (the gamepad), the candidate in front of the origin whose centre lies nearest the ray, within opts.tolerance
--       of it and within reach (ties: nearer along the ray, then the lower key). A hit out of reach is not taken; on
--       touch and mouse (no assist) that, or no hit, gives nil (design section 2 "Targets")
-- Vectors are { x, y, z } lists, as ToolGrip's. Types: Vec, Candidate, Ray, PickOpts, Targeted.
local WorkConfig = require("./WorkConfig")
local WorkGearConfig = require("./WorkGearConfig")
local WorkGearNames = require("./WorkGearNames")
local WorkNames = require("./WorkNames")

export type Vec = { number }
export type Candidate = { key: string, center: Vec, hit: boolean? }
export type Ray = { origin: Vec, dir: Vec }
export type PickOpts = { assist: boolean, tolerance: number, reach: number, from: Vec }
export type Targeted = { target: string? }

local WorkGearRules = {}

local Gear, Names = WorkGearConfig, WorkGearNames
local SEP = Names.TargetSep

-- each tool's place in the fixed order, and the target kinds as a set
local RANK: { [string]: number } = {}
for i, tool in Names.ToolOrder do
	RANK[tool] = i
end
local KINDS: { [string]: boolean } = {}
for _, kind in Names.Target :: { [string]: string } do
	KINDS[kind] = true
end

function WorkGearRules.toolFor(verb: string, step: string?, method: string?): string?
	local tool: string?
	if verb == WorkNames.Offer.Step then
		local steps = if method ~= nil then Gear.Steps[method] else nil
		tool = if steps ~= nil and step ~= nil then steps[step] else nil
	else
		tool = Gear.Uses[verb]
	end
	if tool == Names.Any then
		return nil
	end
	return tool
end

-- Verb.Cook's tools: every tool a cook step takes, in the fixed order
local function cookTools(work: WorkConfig.Config): { string }
	local seen: { [string]: boolean } = {}
	for method, entry in work.Cook.Methods do
		local steps = Gear.Steps[method]
		if steps == nil then
			error(`WorkGearRules: the cook method {method} has no tools in WorkGearConfig.Steps`)
		end
		for _, step in entry.steps do
			local tool = steps[step]
			if tool == nil then
				error(`WorkGearRules: the {method} step {step} has no tool in WorkGearConfig.Steps`)
			end
			seen[tool] = true
		end
	end
	local out: { string } = {}
	for tool in seen do
		table.insert(out, tool)
	end
	return out
end

local function verbTools(verb: string, work: WorkConfig.Config): { string }
	local list: { string }
	if verb == WorkNames.Verb.Cook then
		list = cookTools(work)
	else
		local kit = Gear.VerbKit[verb]
		if kit == nil then
			error(`WorkGearRules: the verb {verb} has no kit in WorkGearConfig.VerbKit`)
		end
		list = table.clone(kit)
	end
	table.sort(list, function(a: string, b: string): boolean
		return RANK[a] < RANK[b]
	end)
	return list
end

-- the chip's tools in order, from its verbs that `keep` keeps; an unknown chip is an error
local function chipKit(chipId: string, work: WorkConfig.Config, keep: (verb: string) -> boolean): { string }
	for _, chip in work.Chips do
		if chip.id == chipId then
			local out: { string } = {}
			local seen: { [string]: boolean } = {}
			for _, verb in chip.jobs do
				if keep(verb) then
					for _, tool in verbTools(verb, work) do
						if not seen[tool] then
							seen[tool] = true
							table.insert(out, tool)
						end
					end
				end
			end
			return out
		end
	end
	error(`WorkGearRules: no chip {chipId}`)
end

local function every(_verb: string): boolean
	return true
end

local function live(verb: string): boolean
	return Gear.Live[verb] == true
end

function WorkGearRules.kitFor(chipId: string, work: WorkConfig.Config): { string }
	return chipKit(chipId, work, every)
end

-- whether every verb the chip holds is worked this slice (Live) or kept on its prompts (Beside), one at least Live
local function chipLive(chip: WorkConfig.Chip): boolean
	local any = false
	for _, verb in chip.jobs do
		if Gear.Live[verb] == true then
			any = true
		elseif Gear.Beside[verb] ~= true then
			return false
		end
	end
	return any
end

function WorkGearRules.liveChips(work: WorkConfig.Config): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, chip in work.Chips do
		if chipLive(chip) then
			out[chip.id] = true
		end
	end
	return out
end

local function none(_verb: string): boolean
	return false
end

function WorkGearRules.liveKit(chipId: string, work: WorkConfig.Config): { string }
	for _, chip in work.Chips do
		if chip.id == chipId then
			return chipKit(chipId, work, if chipLive(chip) then live else none)
		end
	end
	error(`WorkGearRules: no chip {chipId}`)
end

function WorkGearRules.targetKey(kind: string, id: string?): string
	if id == nil then
		return kind
	end
	return kind .. SEP .. id
end

function WorkGearRules.parseTarget(key: string): (string?, string?)
	local at = string.find(key, SEP, 1, true)
	local kind = if at ~= nil then string.sub(key, 1, at - 1) else key
	if not KINDS[kind] then
		return nil, nil
	end
	local id = if at ~= nil then string.sub(key, at + #SEP) else nil
	return kind, id
end

function WorkGearRules.offerFor<O>(offers: { O & Targeted }, targetKey: string): (O & Targeted)?
	local kind = WorkGearRules.parseTarget(targetKey)
	if kind == nil then
		return nil
	end
	local byKind: (O & Targeted)? = nil
	for _, offer in offers do
		if offer.target == targetKey then
			return offer
		end
		if byKind == nil and offer.target == kind then
			byKind = offer
		end
	end
	return byKind
end

function WorkGearRules.toolOk(offerTool: string?, heldTool: string?): boolean
	return offerTool == nil or heldTool == offerTool
end

-- whether a candidate offA off the ray and tA along it beats the best so far (offB, tB): nearer the ray, then nearer
-- along it, then the lower key
local function better(offA: number, tA: number, keyA: string, best: Candidate?, offB: number, tB: number): boolean
	if best == nil then
		return true
	end
	if offA ~= offB then
		return offA < offB
	end
	if tA ~= tB then
		return tA < tB
	end
	return keyA < best.key
end

-- allocates nothing (WorkTools calls it each frame for the outline): the vector arithmetic stays in scalars
function WorkGearRules.pick(candidates: { Candidate }, ray: Ray, opts: PickOpts): string?
	local o, d, f = ray.origin, ray.dir, opts.from
	local len = math.sqrt(d[1] * d[1] + d[2] * d[2] + d[3] * d[3])
	if len == 0 then
		return nil
	end
	local ux, uy, uz = d[1] / len, d[2] / len, d[3] / len
	local reach2 = opts.reach * opts.reach
	local hit: Candidate?, hitT = nil, math.huge
	local near: Candidate?, nearOff, nearT = nil, math.huge, math.huge
	for _, c in candidates do
		local cx, cy, cz = c.center[1], c.center[2], c.center[3]
		local fx, fy, fz = cx - f[1], cy - f[2], cz - f[3]
		if fx * fx + fy * fy + fz * fz <= reach2 then
			local rx, ry, rz = cx - o[1], cy - o[2], cz - o[3]
			local t = rx * ux + ry * uy + rz * uz
			local off = math.sqrt(math.max(0, rx * rx + ry * ry + rz * rz - t * t))
			if c.hit == true and (t < hitT or (t == hitT and hit ~= nil and c.key < hit.key)) then
				hit, hitT = c, t
			end
			if t > 0 and off <= opts.tolerance and better(off, t, c.key, near, nearOff, nearT) then
				near, nearOff, nearT = c, off, t
			end
		end
	end
	if hit ~= nil then
		return hit.key
	end
	if opts.assist and near ~= nil then
		return near.key
	end
	return nil
end

return table.freeze(WorkGearRules)
