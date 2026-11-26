--!strict
-- ECLIPSE's light rig: ClubRig's rave hook glue (README "ECLIPSE rave"), what ClubRig reads of RaveRig's ask and the
-- rave bus each frame.
--   ClubRigHook.ask(s)  -- while ReplicatedStorage.DalbitClub.RaveRig asks for the rig (the rig attribute ClubLife's
--       Rave_Own names, set on this client only, to a scope), ClubRig leaves it the halo's glow and the corona
--       (Rave_OwnLoop: s.looping), or those and the lasers (Rave_OwnAll: s.raving), and answers the scope it leaves on the
--       rig attribute Rave_Yield names. Under Rave_OwnAll, while RaveRig sets the rig attribute Rave_Flash names to its
--       level's FlashBoost (a number), s.raveFlash is on and s.boostAt is that boost. While RaveRig sets the rig
--       attributes Rave_AccentAttr and Rave_AccentLensAttr name (the room's accent, brief 18 item 35), s.raveAccent and
--       s.raveAccentLens are that colour. While it answers RaveRig and the bus is active (RaveRig fills it only while
--       Kit.ClubLife.Rave.Cones.Enabled), s.cones is the bus (the cones, brief 18 items 39 to 42); with reduce motion on,
--       s.calmCap is ClubLife's RaveCone_CalmSpeed (the heads' speed cap). Unasked, s.cones is the bus while it carries
--       the pattern slot's heads (RaveBus slotHeads, the rig session's rest path: reduce motion, or a staff cue that rests
--       it). s.room is the bus while the answered cones are and reduce motion is off (the room's families, RaveBus
--       strobe, wash, led, vip, haze; reduce motion hands the room back), and s.vipLevels its VIP tile levels (nil for
--       the inlay's own). s.lamps is the bus's lamps (the pattern slot's, RaveBus) whenever set, asked or not and reduce
--       motion included. Unasked and unset, every look is ClubRig's own.
--   ClubRigHook.roleColor(s, role, own, ownLens, accent, accentLens) -> (Color3?, Color3?)
--       a bus colour role (RaveBus.ROLE) as ClubRig's light and lens colours, by the bus's colour rule (BusColour.pick)
--       over ECLIPSE's colours: White its white, Blue the wash's blue, Accent the accent given (nil with none), Wash the
--       wash's own given; an unknown role is nil, with a warning
--   ClubRigHook.wash(s, wash, own, ownLens) -> (Color3, Color3)
--       the bus's wash (RaveBuses.Wash: from role, to role, mix) over the room's own colours own and ownLens, by
--       BusColour.wash over the same colours with the rave's accent (s.raveAccent, s.raveAccentLens): the light's and the
--       lens's Color3 lerps by mix held to 0..1, or own and ownLens while either end of either has no colour; each
--       unknown role warned as roleColor's
--   ClubRigHook.warnOnce(s, reason)  -- a warning said once per reason (rules "No silent failures")
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubRigHook. Mirror of studio/club/client/ClubRigHook.luau in the
-- project folder.
local BusColour = require("./BusColour")
local ClubRigNames = require("./ClubRigNames")
local ClubRigState = require("./ClubRigState")
local RaveBuses = require("./RaveBuses")

type State = ClubRigState.State

local L = ClubRigNames.Life

local ClubRigHook = {}

function ClubRigHook.warnOnce(s: State, reason: string)
	if s.said[reason] == nil then
		s.said[reason] = true
		warn("ClubRig: " .. reason)
	end
end

-- ClubLife's attribute name, or nil without ClubLife or the attribute
local function nameIn(life: Instance?, key: string): string?
	if life == nil then
		return nil
	end
	local name = life:GetAttribute(key)
	if type(name) == "string" then
		return name
	end
	return nil
end

-- the rig attribute name names, or nil (a false value is nil, as unset): any, as each holds its own kind
local function rigValue(rig: Instance, name: string?): any
	if name == nil then
		return nil
	end
	local v = rig:GetAttribute(name)
	if v then
		return v
	end
	return nil
end

function ClubRigHook.ask(s: State)
	local rig, life = s.rig, s.life
	local yieldName = nameIn(life, L.Yield)
	local owns = rigValue(rig, nameIn(life, L.Own))
	local raving = owns ~= nil and life ~= nil and owns == life:GetAttribute(L.OwnAll)
	local looping = raving or owns ~= nil and life ~= nil and owns == life:GetAttribute(L.OwnLoop)
	local answer = if looping then owns else false
	if yieldName ~= nil and (rig:GetAttribute(yieldName) or false) ~= answer then
		rig:SetAttribute(yieldName, answer)
	end
	s.owns, s.raving, s.looping = owns, raving, looping
	local flashName = nameIn(life, L.Flash)
	local boostAt = if raving and flashName ~= nil then rig:GetAttribute(flashName) else nil
	s.boostAt = if type(boostAt) == "number" then boostAt else nil
	s.raveFlash = s.boostAt ~= nil
	s.raveAccent = rigValue(rig, nameIn(life, L.AccentAttr))
	s.raveAccentLens = rigValue(rig, nameIn(life, L.AccentLensAttr))
	local bus = s.bus
	local answered = looping and bus.active
	s.cones = if answered or (not looping and bus.slotHeads == true) then bus else nil
	local calmCap = if s.calm and life ~= nil then life:GetAttribute(L.ConeCalmSpeed) else nil
	s.calmCap = if type(calmCap) == "number" then calmCap else nil
	local room = if answered and not s.calm then bus else nil
	s.room = room
	s.vipLevels = if room ~= nil then room.vip else nil
	s.lamps = bus.lamps
end

-- an unknown bus colour role's warning, once per role
local function unknownRole(s: State, role: string)
	ClubRigHook.warnOnce(s, "an unknown colour role on the bus keeps the room's own colour (" .. tostring(role) .. ")")
end

-- BusColour's blend for Color3s: the engine's Lerp
local function lerpColour(from: Color3, to: Color3, mix: number): Color3
	return from:Lerp(to, mix)
end

function ClubRigHook.roleColor(
	s: State,
	role: string,
	own: Color3,
	ownLens: Color3?,
	accent: Color3?,
	accentLens: Color3?
): (Color3?, Color3?)
	local ROLE, c = s.bus.ROLE, s.cfg
	local light, known = BusColour.pick(ROLE, role, c.white, c.washB, accent, own)
	if not known then
		unknownRole(s, role)
		return nil, nil
	end
	return light, (BusColour.pick(ROLE, role, c.lensWhite, c.lensB, accentLens, ownLens))
end

function ClubRigHook.wash(s: State, wash: RaveBuses.Wash, own: Color3, ownLens: Color3): (Color3, Color3)
	local ROLE, c = s.bus.ROLE, s.cfg
	local light, unknownFrom, unknownTo = BusColour.wash(ROLE, wash, c.white, c.washB, s.raveAccent, own, lerpColour)
	if unknownFrom ~= nil then
		unknownRole(s, unknownFrom)
	end
	if unknownTo ~= nil then
		unknownRole(s, unknownTo)
	end
	local lens = BusColour.wash(ROLE, wash, c.lensWhite, c.lensB, s.raveAccentLens, ownLens, lerpColour)
	if light ~= nil and lens ~= nil then
		return light, lens
	end
	return own, ownLens
end

return table.freeze(ClubRigHook)
