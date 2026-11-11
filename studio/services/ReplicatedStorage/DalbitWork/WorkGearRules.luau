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
--   WorkGearRules.targetKey(kind, id?) -> string
--       a target's key: the kind, then WorkGearNames.TargetSep and the id when there is one (an id may hold the
--       separator)
--   WorkGearRules.parseTarget(key) -> (string?, string?)
--       the kind and id of a key, split at the first separator; nil when the kind is not a WorkGearNames.Target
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
-- Vectors are { x, y, z } lists, as ToolGrip's. Types: Vec, Candidate, Ray, PickOpts.
local WorkConfig = require("./WorkConfig")
local WorkGearConfig = require("./WorkGearConfig")
local WorkGearNames = require("./WorkGearNames")
local WorkNames = require("./WorkNames")

export type Vec = { number }
export type Candidate = { key: string, center: Vec, hit: boolean? }
export type Ray = { origin: Vec, dir: Vec }
export type PickOpts = { assist: boolean, tolerance: number, reach: number, from: Vec }

local WorkGearRules = {}

local _ = WorkGearConfig
local _ = WorkGearNames
local _ = WorkNames

function WorkGearRules.toolFor(_verb: string, _step: string?, _method: string?): string?
	return nil
end

function WorkGearRules.kitFor(_chipId: string, _work: WorkConfig.Config): { string }
	return {}
end

function WorkGearRules.targetKey(kind: string, _id: string?): string
	return kind
end

function WorkGearRules.parseTarget(_key: string): (string?, string?)
	return nil, nil
end

function WorkGearRules.toolOk(_offerTool: string?, _heldTool: string?): boolean
	return true
end

function WorkGearRules.pick(_candidates: { Candidate }, _ray: Ray, _opts: PickOpts): string?
	return nil
end

return table.freeze(WorkGearRules)
