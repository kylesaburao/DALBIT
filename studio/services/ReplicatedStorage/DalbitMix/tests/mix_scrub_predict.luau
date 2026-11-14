--!strict
-- Offline test of how the DJ's predicted scrub and the published one meet (DalbitMix/MixScrubPredict.luau): the reconcile
-- tolerance, a listener's smooth follow, the once-per-event serial and the one-shot's nil path (brief 61 items 205 to 208).
-- Each test names the failure it catches; every number is MixConfig's. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_scrub_predict.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixScrubPredict = require("../MixScrubPredict")

local Kind = MixNames.ScrubKind
local TOL = MixConfig.Scrub.ToleranceSeconds
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

test(
	"the DJ keeps the predicted position inside the tolerance and snaps to the published one outside it (a snap under the hand would stutter)",
	function()
		local kept, snapped = MixScrubPredict.reconcile(10, 10 + TOL * 0.99, nil)
		expect(kept == 10 and not snapped, "a gap inside the tolerance snapped")
		local pos, snap = MixScrubPredict.reconcile(10, 10 + TOL * 2, nil)
		expect(pos == 10 + TOL * 2 and snap, "a gap over the tolerance was kept")
		local back, snapBack = MixScrubPredict.reconcile(10, 10 - TOL * 2, nil)
		expect(back == 10 - TOL * 2 and snapBack)
		local wide = MixScrubPredict.reconcile(10, 10 + TOL * 2, TOL * 3)
		expect(wide == 10, "a given tolerance was not used")
	end
)

test(
	"a listener closes part of the gap each frame and jumps on a big one (a drag glides, a hot cue is not a slow slide)",
	function()
		local dt = 1 / 60
		local step = MixScrubPredict.follow(10, 10.5, dt)
		expect(step > 10 and step < 10.5, "no smooth step")
		expect(math.abs(step - (10 + 0.5 * MixConfig.Scrub.FollowPerSecond * dt)) < 1e-9)
		expect(
			MixScrubPredict.follow(10, 10 + MixConfig.Scrub.JumpSeconds * 2, dt) == 10 + MixConfig.Scrub.JumpSeconds * 2
		)
		expect(MixScrubPredict.follow(10, 10.5, 100) == 10.5, "a long frame overshot")
		expect(MixScrubPredict.follow(10, 10, dt) == 10)
	end
)

test(
	"an event plays once: the first reading is silent, a higher serial plays and the same or a lower one does not (the DJ's predicted event and the published one share a serial)",
	function()
		local last, fresh = MixScrubPredict.advance(nil, 5)
		expect(last == 5 and not fresh, "joining mid-scrub played")
		last, fresh = MixScrubPredict.advance(last, 6)
		expect(last == 6 and fresh)
		last, fresh = MixScrubPredict.advance(last, 6)
		expect(last == 6 and not fresh, "the published copy of a predicted event played again")
		last, fresh = MixScrubPredict.advance(last, 5)
		expect(last == 6 and not fresh, "a rolled-back serial played or lowered the count")
	end
)

test(
	"the one-shot is nil for None, an unknown kind and a kind with no asset id, so no sound is no error (the ids wait for the upload)",
	function()
		expect(MixScrubPredict.shot(Kind.None, nil) == nil and MixScrubPredict.shot("Nonsense", nil) == nil)
		expect(MixScrubPredict.shot(Kind.Backspin, nil) == nil or MixConfig.Scrub.BackspinAssetId ~= nil)
		local none = table.freeze({
			ChopSpeed = 1,
			BackspinSpeed = 2,
			ToleranceSeconds = 0,
			FollowPerSecond = 1,
			JumpSeconds = 1,
			ChopVolumeShare = 0.5,
			OneShotVolume = 0.8,
			BackspinAssetId = nil,
			ChopAssetId = nil,
		})
		expect(MixScrubPredict.shot(Kind.Backspin, none) == nil and MixScrubPredict.shot(Kind.Chop, none) == nil)
	end
)

test("a given asset id plays at the one-shot volume and a chop at its quiet share (the chops stay quiet)", function()
	local set = table.freeze({
		ChopSpeed = 1,
		BackspinSpeed = 2,
		ToleranceSeconds = 0,
		FollowPerSecond = 1,
		JumpSeconds = 1,
		ChopVolumeShare = 0.5,
		OneShotVolume = 0.8,
		BackspinAssetId = 111,
		ChopAssetId = 222,
	})
	local spin, chop = MixScrubPredict.shot(Kind.Backspin, set), MixScrubPredict.shot(Kind.Chop, set)
	expect(spin ~= nil and spin.assetId == 111 and spin.volume == 0.8)
	expect(chop ~= nil and chop.assetId == 222 and chop.volume == 0.8 * 0.5)
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
