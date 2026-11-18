--!strict
-- The ground district's streaming models and their chunks (District.build's): models by name, made on demand under
-- the build's folder, and per model and family an open chunk of at most DistrictPlan.GROUND.D.chunk parts named
-- <model>_<family>[n], flushed into its model (and locked first when the family is structural) once full.
--
-- Contract:
--   DistrictSinks.new(folder) -> Sinks         one build's models and chunks, owned by that District.build call
--   sinks:model(name) -> Model                 the streaming model `name` (Atomic; DistrictNames.GroundModel Default), made on demand
--   sinks:sink(name, family, structural, grouped?) -> Model
--                                              the open chunk of model `name`'s family; grouped: a family built in
--                                              groups (furniture whose pieces sit in their own models) counts its
--                                              parts and is flushed once another group as large as the last would
--                                              take it over the chunk size
--   sinks:finish()                             flushes every open chunk, in key order
--   sinks.models                               { [name]: Model } built so far
-- ModuleScript at ServerStorage.DalbitContext.DistrictSinks. Mirror of studio/context/DistrictSinks.luau in the
-- project folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local DP = require("./DistrictPlan")
local Names = require("./DistrictNames")

local D = DP.GROUND.D

type Sink = {
	m: Model,
	flush: (Instance) -> Model,
	model: string,
	structural: boolean,
	group: number?,
	parts: number?,
}

local Sinks = {}
Sinks.__index = Sinks

type SinksData = {
	folder: Instance,
	models: { [string]: Model },
	sinks: { [string]: Sink },
	counts: { [string]: number },
}
export type Sinks = typeof(setmetatable({} :: SinksData, Sinks))

local DistrictSinks = {}

function DistrictSinks.new(folder: Instance): Sinks
	return setmetatable({ folder = folder, models = {}, sinks = {}, counts = {} } :: SinksData, Sinks)
end

function Sinks.model(self: Sinks, name: string): Model
	local made: Model? = self.models[name]
	if made ~= nil then
		return made
	end
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = name == Names.GroundModel and Enum.ModelStreamingMode.Default
		or Enum.ModelStreamingMode.Atomic
	m.Parent = self.folder
	self.models[name] = m
	return m
end

-- The open chunk of a model's family, flushed (and locked when structural) once it holds D.chunk parts. A family
-- built in groups (`grouped`: furniture whose pieces sit in their own models) counts its parts, and is flushed once
-- another group as large as the last would take it over D.chunk.
function Sinks.sink(self: Sinks, name: string, family: string, structural: boolean, grouped: boolean?): Model
	local key = name .. "_" .. family
	local s: Sink? = self.sinks[key]
	local full = s ~= nil and #s.m:GetChildren() >= D.chunk
	if s ~= nil and grouped then
		local n = 0
		for _, d in s.m:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		local group = n - (s.parts or 0)
		s.group, s.parts = group, n
		full = n + group > D.chunk
	end
	if full then
		self:close(key)
		s = nil
	end
	if s == nil then
		local n = (self.counts[key] or 0) + 1
		self.counts[key] = n
		local m, flush = Kit.chunk(n > 1 and key .. n or key)
		local opened: Sink = { m = m, flush = flush, model = name, structural = structural }
		self.sinks[key] = opened
		return opened.m
	end
	return s.m
end

function Sinks.close(self: Sinks, key: string)
	local s = self.sinks[key]
	if s.structural then
		Kit.structural(s.m)
	end
	s.flush(self:model(s.model))
	self.sinks[key] = nil
end

function Sinks.finish(self: Sinks)
	local keys = {}
	for k in self.sinks do
		table.insert(keys, k)
	end
	table.sort(keys)
	for _, k in keys do
		self:close(k)
	end
end

return table.freeze(DistrictSinks)
