--!strict
-- Offline source-loader meter. Each coarse wrapper owns one stack interval; exclusive seconds subtract immediate
-- child intervals exactly once. No evaluator/per-frame/numerical-sample calls are clocked. Dynamic return packs
-- preserve each instrumented function's complete return arity. Mutable counters live only in this tool session.
export type Stat = { count: number, inclusive: number, exclusive: number }
export type Frame = { label: string, started: number, children: number }
export type Meter = {
	stats: { [string]: Stat },
	stack: { Frame },
	wrap: (label: string, fn: (...any) -> ...any) -> (...any) -> ...any,
	family: (label: string, value: any) -> any,
	reset: () -> (),
}
local meter = { stats = {} :: { [string]: Stat }, stack = {} :: { Frame } }
function meter.wrap(label: string, fn: (...any) -> ...any): (...any) -> ...any
	return function(...: any): ...any
		local frame: Frame = { label = label, started = os.clock(), children = 0 }
		table.insert(meter.stack, frame)
		local result = table.pack(fn(...))
		local elapsed = os.clock() - frame.started
		assert(table.remove(meter.stack) == frame, "profile_prepare: stack mismatch")
		local parent = meter.stack[#meter.stack]
		if parent ~= nil then
			parent.children += elapsed
		end
		local stat = meter.stats[label]
		if stat == nil then
			stat = { count = 0, inclusive = 0, exclusive = 0 }
			meter.stats[label] = stat
		end
		stat.count += 1
		stat.inclusive += elapsed
		stat.exclusive += elapsed - frame.children
		return table.unpack(result, 1, result.n)
	end
end
function meter.family(label: string, value: any): any
	local out = table.clone(value)
	local prepare = meter.wrap("family.scene." .. label, value.prepare)
	out.prepare = function(...: any): any
		local prepared = prepare(...)
		local bound = table.clone(prepared)
		bound.compile = meter.wrap("family.cue." .. label, prepared.compile)
		return table.freeze(bound)
	end
	return table.freeze(out)
end
function meter.reset()
	assert(#meter.stack == 0, "profile_prepare: reset inside a timed interval")
	table.clear(meter.stats)
end
return meter
