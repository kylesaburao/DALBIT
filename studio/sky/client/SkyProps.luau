--!strict
-- The properties SkyCycle drives, typed (phase 5d's day; studio/sky/client/SkyCycle.client.luau): per group (a class
-- name, as Kit.Atmosphere.Keys groups its values: the Lighting service or Lighting's child of that class), per
-- property, a getter and a setter on the instance with the property's real type, so SkyCycle never indexes an
-- instance by a name it reads at runtime. StarCount's setter rounds to whole stars (Sky's integer property).
--   SkyProps.GROUPS[group][prop]  -- { get, set }: get(inst) reads the value, set(inst, value) writes it; each errors
--                                 -- when inst is not of the group's class or the value is not the property's type
--   SkyProps.missing(groups)      -- the first "group" or "group.prop" in a group -> property -> value table (Kit's
--                                 -- Keys entries, the Rain's Shift and Scale, an interior entry's Scale) that GROUPS has
--                                 -- no accessor for, or nil; non-table entries (a key's ClockTime) are skipped. Pure: no
--                                 -- Roblox API runs.
-- SkyCycle checks every key's, the rain's and each interior entry's Scale's tables with `missing` whenever it reads
-- SkySync, and errors naming the property, so this list can't drift from Kit unnoticed.
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyProps. Mirror of studio/sky/client/SkyProps.luau in the project
-- folder.
export type Value = number | Color3
export type Prop = {
	get: (Instance) -> Value,
	set: (Instance, Value) -> (),
}
export type Group = { [string]: Prop }

local SkyProps = {}

local function number(x: Value): number
	if type(x) == "number" then
		return x
	end
	error(`SkyProps: {typeof(x)} given where a number goes`)
end

local function color(x: Value): Color3
	if typeof(x) == "Color3" then
		return x
	end
	error(`SkyProps: {typeof(x)} given where a Color3 goes`)
end

local function wrongClass(inst: Instance, class: string): never
	error(`SkyProps: {inst:GetFullName()} is a {inst.ClassName}, not a {class}`)
end

local function lighting(inst: Instance): Lighting
	if inst:IsA("Lighting") then
		return inst
	end
	return wrongClass(inst, "Lighting")
end

local function atmosphere(inst: Instance): Atmosphere
	if inst:IsA("Atmosphere") then
		return inst
	end
	return wrongClass(inst, "Atmosphere")
end

local function sunRays(inst: Instance): SunRaysEffect
	if inst:IsA("SunRaysEffect") then
		return inst
	end
	return wrongClass(inst, "SunRaysEffect")
end

local function sky(inst: Instance): Sky
	if inst:IsA("Sky") then
		return inst
	end
	return wrongClass(inst, "Sky")
end

-- a property of one class, from its class check and its typed getter and setter: number or Color3
local function num<T>(class: (Instance) -> T, get: (T) -> number, set: (T, number) -> ()): Prop
	return table.freeze({
		get = function(i: Instance): Value
			return get(class(i))
		end,
		set = function(i: Instance, x: Value)
			set(class(i), number(x))
		end,
	})
end

local function col<T>(class: (Instance) -> T, get: (T) -> Color3, set: (T, Color3) -> ()): Prop
	return table.freeze({
		get = function(i: Instance): Value
			return get(class(i))
		end,
		set = function(i: Instance, x: Value)
			set(class(i), color(x))
		end,
	})
end

local LIGHTING: Group = table.freeze({
	Brightness = num(lighting, function(l: Lighting): number
		return l.Brightness
	end, function(l: Lighting, x: number)
		l.Brightness = x
	end),
	Ambient = col(lighting, function(l: Lighting): Color3
		return l.Ambient
	end, function(l: Lighting, x: Color3)
		l.Ambient = x
	end),
	OutdoorAmbient = col(lighting, function(l: Lighting): Color3
		return l.OutdoorAmbient
	end, function(l: Lighting, x: Color3)
		l.OutdoorAmbient = x
	end),
	ExposureCompensation = num(lighting, function(l: Lighting): number
		return l.ExposureCompensation
	end, function(l: Lighting, x: number)
		l.ExposureCompensation = x
	end),
	ColorShift_Top = col(lighting, function(l: Lighting): Color3
		return l.ColorShift_Top
	end, function(l: Lighting, x: Color3)
		l.ColorShift_Top = x
	end),
	ColorShift_Bottom = col(lighting, function(l: Lighting): Color3
		return l.ColorShift_Bottom
	end, function(l: Lighting, x: Color3)
		l.ColorShift_Bottom = x
	end),
	EnvironmentDiffuseScale = num(lighting, function(l: Lighting): number
		return l.EnvironmentDiffuseScale
	end, function(l: Lighting, x: number)
		l.EnvironmentDiffuseScale = x
	end),
	-- no key sets it (held at every hour); an interior entry's Scale does (Kit.Atmosphere.Interiors)
	EnvironmentSpecularScale = num(lighting, function(l: Lighting): number
		return l.EnvironmentSpecularScale
	end, function(l: Lighting, x: number)
		l.EnvironmentSpecularScale = x
	end),
})

local ATMOSPHERE: Group = table.freeze({
	Density = num(atmosphere, function(a: Atmosphere): number
		return a.Density
	end, function(a: Atmosphere, x: number)
		a.Density = x
	end),
	Offset = num(atmosphere, function(a: Atmosphere): number
		return a.Offset
	end, function(a: Atmosphere, x: number)
		a.Offset = x
	end),
	Color = col(atmosphere, function(a: Atmosphere): Color3
		return a.Color
	end, function(a: Atmosphere, x: Color3)
		a.Color = x
	end),
	Decay = col(atmosphere, function(a: Atmosphere): Color3
		return a.Decay
	end, function(a: Atmosphere, x: Color3)
		a.Decay = x
	end),
	Glare = num(atmosphere, function(a: Atmosphere): number
		return a.Glare
	end, function(a: Atmosphere, x: number)
		a.Glare = x
	end),
	Haze = num(atmosphere, function(a: Atmosphere): number
		return a.Haze
	end, function(a: Atmosphere, x: number)
		a.Haze = x
	end),
})

local SUN_RAYS: Group = table.freeze({
	Intensity = num(sunRays, function(r: SunRaysEffect): number
		return r.Intensity
	end, function(r: SunRaysEffect, x: number)
		r.Intensity = x
	end),
})

local SKY: Group = table.freeze({
	StarCount = num(sky, function(s: Sky): number
		return s.StarCount
	end, function(s: Sky, x: number)
		s.StarCount = math.round(x)
	end),
	SunAngularSize = num(sky, function(s: Sky): number
		return s.SunAngularSize
	end, function(s: Sky, x: number)
		s.SunAngularSize = x
	end),
})

local GROUPS: { [string]: Group } = table.freeze({
	Lighting = LIGHTING,
	Atmosphere = ATMOSPHERE,
	SunRaysEffect = SUN_RAYS,
	Sky = SKY,
})
SkyProps.GROUPS = GROUPS

-- a key's entries: its groups (property -> value) and its ClockTime
export type Groups = { [string]: { [string]: unknown } | number }

function SkyProps.missing(groups: Groups): string?
	for group, props in groups do
		if type(props) == "table" then
			local accessors = GROUPS[group]
			if accessors == nil then
				return group
			end
			for prop in props do
				if accessors[prop] == nil then
					return `{group}.{prop}`
				end
			end
		end
	end
	return nil
end

return table.freeze(SkyProps)
