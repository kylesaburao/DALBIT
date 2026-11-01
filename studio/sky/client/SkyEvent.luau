--!strict
-- "An event is on" for readers (docs/reviews/architecture-proposal.md section 2.3): whether the staff's or an event
-- night's event runs, read from ReplicatedStorage.SkySync (the sky server writes it) through SkyClock, and a change
-- signal for it. Thin glue over SkyClock and SkyNames.Attr; the sky server is the one writer.
--   SkyEvent.on(sync) -> boolean        -- an event is on now (SkyClock.eventOn on sync's attributes)
--   SkyEvent.locked(sync) -> boolean    -- an event night's own event runs, which staff can't end (EventLocked)
--   SkyEvent.changed(sync, fn) -> RBXScriptConnection
--       calls fn(on) each time an event starts or ends (SkySync's Event turning on or off; a write of the same value
--       calls nothing). The connection belongs to the caller's lifetime: add it to its Scope
--       (`scope:add(SkyEvent.changed(sync, fn))`, ReplicatedStorage.DalbitShared.Scope), which disconnects it.
-- `sync` is ReplicatedStorage.SkySync (SkyNames.Inst.SkySync), found by the caller.
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyEvent, for the server and the clients. Mirror of
-- studio/sky/client/SkyEvent.luau in the project folder. Offline test: studio/sky/tests/skyclock.luau.
local SkyClock = require("./SkyClock")
local SkyNames = require("./SkyNames")

local ATTR = SkyNames.Attr

local SkyEvent = {}

function SkyEvent.on(sync: Instance): boolean
	return SkyClock.eventOn(sync:GetAttributes())
end

function SkyEvent.locked(sync: Instance): boolean
	return sync:GetAttribute(ATTR.EventLocked) == true
end

function SkyEvent.changed(sync: Instance, fn: (on: boolean) -> ()): RBXScriptConnection
	local last = SkyEvent.on(sync)
	return sync:GetAttributeChangedSignal(ATTR.Event):Connect(function()
		local on = SkyEvent.on(sync)
		if on ~= last then
			last = on
			fn(on)
		end
	end)
end

return table.freeze(SkyEvent)
