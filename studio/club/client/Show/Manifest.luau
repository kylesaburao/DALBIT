--!strict
-- The show core's manifest check (brief 41 item 4): the semantic validation a venue manifest passes before any scene
-- binds to it (docs/detail-notes/show-control/archive/docs/02-contracts-and-data.md, "Canonical units" and
-- "VenueManifest"). The checks, in order:
--   - the manifest: finite schemaVersion and revision, a positive finite units.metersPerUnit;
--   - zones: unique ids, a finite center, finite non-negative half extents, a finite focusHeight when set, and a
--     parentId that names a zone of the manifest;
--   - fixtures: unique ids; a zoneId that names a zone; a finite position and phase; a rotation of finite entries with
--     R^T R = I and det R = +1, each within ROTATION_TOLERANCE; limits when capabilities hold Aim (MissingCapability
--     otherwise); limits with finite ordered ranges (min <= max) and positive finite velocity, acceleration and jerk
--     caps; a rest pose that is finite and inside the limits; a footprint, when set, with a finite pivot and centre and
--     a positive finite scale.
-- Every failure but the missing limits is InvalidInput. The manifest is returned unchanged when it passes.
--
-- API:
--   Manifest.validate(manifest) -> Outcome<Manifest>
--   Manifest.check(manifest) -> Problem?   the first failing check with the id it concerns (nil when it passes), for
--                                          the adapter's warning
-- Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.Manifest. Mirror of studio/club/client/Show/Manifest.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Vec = require("./Vec")

type Manifest = ShowTypes.Manifest
type Fixture = ShowTypes.Fixture
type Footprint = ShowTypes.Footprint
type Zone = ShowTypes.Zone
type Mat3 = ShowTypes.Mat3
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Reason = ShowTypes.Reason
type Outcome<T> = ShowTypes.Outcome<T>

-- a failed check: its reason and the id of the fixture or zone it concerns (the venue id for the manifest's own fields)
export type Problem = { reason: Reason, subject: string }

local REASON = ShowNames.Reason
local finite = Vec.finite

local Manifest = {}

-- how far R^T R may be from the identity, per entry, and det R from +1
Manifest.ROTATION_TOLERANCE = 1e-6

local function positive(x: number): boolean
	return finite(x) and x > 0
end

local function rotationValid(r: Mat3): boolean
	local rows = { { r.r00, r.r01, r.r02 }, { r.r10, r.r11, r.r12 }, { r.r20, r.r21, r.r22 } }
	for _, row in rows do
		for _, x in row do
			if not finite(x) then
				return false
			end
		end
	end
	-- (R^T R)[a][b] is the dot of columns a and b
	for a = 1, 3 do
		for b = 1, 3 do
			local s = rows[1][a] * rows[1][b] + rows[2][a] * rows[2][b] + rows[3][a] * rows[3][b]
			local want = if a == b then 1 else 0
			if math.abs(s - want) > Manifest.ROTATION_TOLERANCE then
				return false
			end
		end
	end
	local det = r.r00 * (r.r11 * r.r22 - r.r12 * r.r21)
		- r.r01 * (r.r10 * r.r22 - r.r12 * r.r20)
		+ r.r02 * (r.r10 * r.r21 - r.r11 * r.r20)
	return math.abs(det - 1) <= Manifest.ROTATION_TOLERANCE
end

local function limitsValid(l: Limits): boolean
	local ranges = finite(l.panMin) and finite(l.panMax) and finite(l.tiltMin) and finite(l.tiltMax)
	if not ranges or l.panMin > l.panMax or l.tiltMin > l.tiltMax then
		return false
	end
	local caps = positive(l.panVelocity)
		and positive(l.tiltVelocity)
		and positive(l.panAcceleration)
		and positive(l.tiltAcceleration)
	return caps and (l.jerk == nil or positive(l.jerk))
end

local function restValid(rest: RestPose, l: Limits): boolean
	return finite(rest.pan)
		and finite(rest.tilt)
		and rest.pan >= l.panMin
		and rest.pan <= l.panMax
		and rest.tilt >= l.tiltMin
		and rest.tilt <= l.tiltMax
end

local function zoneReason(zone: Zone, zones: { [string]: Zone }): Reason?
	local h = zone.halfExtents
	if not Vec.isFinite(zone.center) or not Vec.isFinite(h) or h.x < 0 or h.y < 0 or h.z < 0 then
		return REASON.InvalidInput
	end
	if zone.focusHeight ~= nil and not finite(zone.focusHeight) then
		return REASON.InvalidInput
	end
	if zone.parentId ~= nil and zones[zone.parentId] == nil then
		return REASON.InvalidInput
	end
	return nil
end

local function footprintValid(footprint: Footprint): boolean
	return Vec.isFinite(footprint.pivot) and Vec.isFinite(footprint.centre) and positive(footprint.scale)
end

local function fixtureReason(f: Fixture, zones: { [string]: Zone }): Reason?
	if zones[f.zoneId] == nil or not Vec.isFinite(f.position) or not finite(f.phase) then
		return REASON.InvalidInput
	end
	if f.footprint ~= nil and not footprintValid(f.footprint) then
		return REASON.InvalidInput
	end
	if not rotationValid(f.rotation) then
		return REASON.InvalidInput
	end
	local limits = f.limits
	if limits == nil then
		local aims = table.find(f.capabilities, ShowNames.Capability.Aim) ~= nil
		return if aims then REASON.MissingCapability else nil
	end
	if not limitsValid(limits) or (f.rest ~= nil and not restValid(f.rest, limits)) then
		return REASON.InvalidInput
	end
	return nil
end

function Manifest.check(manifest: Manifest): Problem?
	local venue = manifest.venueId
	if not finite(manifest.schemaVersion) or not finite(manifest.revision) then
		return { reason = REASON.InvalidInput, subject = venue }
	end
	if not positive(manifest.units.metersPerUnit) then
		return { reason = REASON.InvalidInput, subject = venue }
	end
	local zones: { [string]: Zone } = {}
	for _, zone in manifest.zones do
		if zones[zone.id] ~= nil then
			return { reason = REASON.InvalidInput, subject = zone.id }
		end
		zones[zone.id] = zone
	end
	for _, zone in manifest.zones do
		local reason: Reason? = zoneReason(zone, zones)
		if reason ~= nil then
			return { reason = reason, subject = zone.id }
		end
	end
	local seen: { [string]: boolean } = {}
	for _, f in manifest.fixtures do
		if seen[f.id] ~= nil then
			return { reason = REASON.InvalidInput, subject = f.id }
		end
		seen[f.id] = true
		local reason: Reason? = fixtureReason(f, zones)
		if reason ~= nil then
			return { reason = reason, subject = f.id }
		end
	end
	return nil
end

function Manifest.validate(manifest: Manifest): Outcome<Manifest>
	local problem = Manifest.check(manifest)
	if problem ~= nil then
		return { ok = false, reason = problem.reason }
	end
	return { ok = true, value = manifest }
end

return table.freeze(Manifest)
