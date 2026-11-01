--!strict
-- The MOON disc's ring (README section 30; MoonRules.ring), in Kit.Display's ring roles: Lit while the panel is open;
-- while an event is on (SkySync's Event) or the welcome runs (State's welcome, once a session: PulseBreaths breaths),
-- Lit and breathing, its transparency easing from RingLitTransparency to PulseDepth (Kit.Events' own depth, between the
-- Lit and Rest roles' transparencies) and back over PulsePeriod on a sine (a looping tween, so it never flickers), or
-- Lit and still with the player's reduce motion on (Kit.Settings' ReduceMotion attribute); Rest otherwise.
--   MoonRing.new(ring, state, V, sync, eventAttribute, player) -> Ring
--       ring the disc's UIStroke, state MoonHudState's (its open), V Kit.MoonPanel by name, sync ReplicatedStorage.SkySync
--       and eventAttribute its Event attribute (Kit.Events.EventAttribute), player the LocalPlayer
--   ring.update()       the ring's state now (on the panel's opening and closing)
--   ring.welcome()      the welcome's breaths, once a session
--   ring.connections    its signal connections (the event's attribute, reduce motion), for the script's lifetime
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonRing. Mirror of studio/player/client/MoonRing.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonRules = require("./MoonRules")

local MoonRing = {}

export type Ring = {
	update: () -> (),
	welcome: () -> (),
	connections: { RBXScriptConnection },
}

local RING = MoonRules.Ring

function MoonRing.new(
	ring: UIStroke,
	state: MoonHudState.State,
	V: any,
	sync: Instance,
	eventAttribute: string,
	player: Player
): Ring
	local breath = TweenInfo.new(V.PulsePeriod / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local pulse: Tween? = nil
	local shown: string? = nil
	local welcomeEnds = -math.huge -- os.clock when the welcome pulse ends
	local welcomed = false

	local r = {} :: Ring
	function r.update()
		local now = MoonRules.ring(
			state.open,
			sync:GetAttribute(eventAttribute) == true,
			os.clock() < welcomeEnds,
			player:GetAttribute(V.ReduceMotion) == true
		)
		if now == shown then
			return
		end
		shown = now
		if pulse ~= nil then
			pulse:Cancel()
			pulse = nil
		end
		HudText.ringRole(ring, if now == RING.Rest then "Rest" else "Lit")
		if now == RING.Pulse then
			local t = TweenService:Create(ring, breath, { Transparency = V.PulseDepth })
			t:Play()
			pulse = t
		end
	end
	function r.welcome()
		if welcomed then
			return
		end
		welcomed = true
		local now = os.clock()
		welcomeEnds = MoonRules.welcomeUntil(now, V)
		task.delay(welcomeEnds - now, r.update)
		r.update()
	end
	r.connections = {
		sync:GetAttributeChangedSignal(eventAttribute):Connect(r.update),
		player:GetAttributeChangedSignal(V.ReduceMotion):Connect(r.update),
	}
	r.update()
	return r
end

return table.freeze(MoonRing)
