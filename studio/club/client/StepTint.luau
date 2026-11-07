--!strict
-- One lit thing's accent tint in steps, the one rule of ECLIPSE's loop (RaveRigLoop) and the stadium's strips and bars
-- (StadiumStrips): its built colour lerped toward the accent's colour by a share, each colour made once and kept in the
-- entry's ramp, and a colour to write only on a step change. Pure Luau beyond Color3's Lerp: the caller writes the colour
-- to its own part or light, so this module knows neither.
--   StepTint.new(built) -> Entry   an entry over a built colour. An entry is any record with these fields (RigCache's
--                                  are), holding its ramp, its step and its accent
--   StepTint.next(e, accent, share, steps, colours) -> Color3?
--     the colour to write this frame, nil for no change: the share (nil: 0) rounded to one of steps steps, step 0 with no
--     accent; a change of step, or of accent at a step over 0, gives the built colour at step 0, else built lerped toward
--     colours[accent] by step / steps. An entry's first call always gives a colour. Allocates only a colour's first making
--   StepTint.handBack(e) -> Color3?
--     the built colour to write and the entry forgotten, nil when next has not written since the last hand-back
-- State: each entry's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.StepTint. Mirror of
-- studio/club/client/StepTint.luau. Test: studio/club/tests/stadium_render_leds.luau and rave.sh.

export type Ramp = { [string]: { [number]: Color3 } }
export type Entry = { built: Color3, ramp: Ramp, step: number?, accent: string? }

local StepTint = {}

function StepTint.new(built: Color3): Entry
	return { built = built, ramp = {}, step = nil, accent = nil }
end

-- e's colour at step of steps toward accent: the built colour at step 0, else made once
local function colourAt(e: Entry, accent: string?, step: number, steps: number, colours: { [string]: Color3 }): Color3
	if step == 0 or accent == nil then
		return e.built
	end
	local ramp = e.ramp[accent]
	if ramp == nil then
		ramp = {}
		e.ramp[accent] = ramp
	end
	local made: Color3? = ramp[step]
	if made ~= nil then
		return made
	end
	local col = e.built:Lerp(colours[accent], step / steps)
	ramp[step] = col
	return col
end

function StepTint.next(e: Entry, accent: string?, share: number?, steps: number, colours: { [string]: Color3 }): Color3?
	local step = if accent ~= nil and share ~= nil then math.round(share * steps) else 0
	if step == e.step and (step == 0 or accent == e.accent) then
		return nil
	end
	e.step, e.accent = step, accent
	return colourAt(e, accent, step, steps, colours)
end

function StepTint.handBack(e: Entry): Color3?
	if e.step == nil then
		return nil
	end
	e.step, e.accent = nil, nil
	return e.built
end

return table.freeze(StepTint)
