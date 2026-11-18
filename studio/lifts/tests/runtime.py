#!/usr/bin/env python3
"""Driver for studio/lifts/tests/runtime.luau: the lifts' runtime and ServiceLift on build_mock_test's mock (the
service lift's round trip, an NPC rider's ticket on it, the riders standing in the car before its doors open, and a
player's arrival waiting for their client's Loaded). Bundles build_mock_test.py's sources (its bundle() owns
the list) with the test and the sources of studio/lifts/Lifts.luau and the modules it requires (LiftGeometry,
LiftBodies, LiftHolds, LiftConfig, LiftBuild, LiftParts, ServiceBuild, Dispatch, LiftRules, LiftTypes, LiftTowers,
LiftFrame, LiftBanks, SeoulBanks, LiftTowerRows, LiftFields, and its runtime's parts LiftState, LiftCars, LiftLoop,
LiftArrive and LiftDepart),
ServiceLift.luau and of the client's
LiftClient.client.luau and its parts (LiftGui, LiftNames, Rumble, LiftRead, LiftWake, LiftWorld, LiftDoors, LiftDisplays, LiftHud,
LiftRide, LiftPrompts, LiftLoad, Glide, LiftGlide, and DalbitShared's Scope; Limiter and SayOnce for LiftState), runs the chunk with luau and exits with its
status. The harness runs after PROLOGUE, which stands LiftGui and LiftNames where Rojo puts them in the place
(ReplicatedStorage.DalbitLifts: the server's modules require both) before Lifts loads. Run from the repo root (a few
seconds):
    python3 studio/lifts/tests/runtime.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, "studio", "gates", "tests"))

import build_mock_test as bmt  # noqa: E402


# ReplicatedStorage.DalbitLifts.LiftGui and LiftNames as mock ModuleScripts (the mock has no Rojo tree); Lifts.start
# keeps the folder
PROLOGUE = """
do
	local ctx, SRC = ...
	local Kit = ctx.requireModule(ctx.kit.Kit)
	local lifts = ctx.env.Instance.new("Folder")
	lifts.Name = Kit.Lifts.Folder
	lifts.Parent = ctx.methods.GetService(ctx.env.game, "ReplicatedStorage")
	for _, name in { "LiftGui", "LiftNames" } do
		local m = ctx.env.Instance.new("ModuleScript")
		m.Name = name
		rawset(m, "__source", loadstring(SRC)()[name])
		m.Parent = lifts
	end
	-- ReplicatedStorage.DalbitShared's Limiter and SayOnce, which Lifts requires: markers the harness's require loads
	-- from the bundle
	local shared = ctx.env.Instance.new("Folder")
	shared.Name = "DalbitShared"
	shared.Parent = ctx.methods.GetService(ctx.env.game, "ReplicatedStorage")
	for _, name in { "Limiter", "SayOnce" } do
		local m = ctx.env.Instance.new("ModuleScript")
		m.Name = name
		rawset(m, "__module", name)
		m.Parent = shared
	end
end
"""


def source(path):
    with open(os.path.join(REPO, path), encoding="utf-8") as f:
        return bmt.long_string(f.read())


def main(harness_file="runtime.luau"):
    """Runs harness_file (beside this driver) after PROLOGUE on the bundle; towerrun.py and parkrun.py run towerrun.luau
    and parkrun.luau through here."""
    with open(os.path.join(HERE, harness_file), encoding="utf-8") as f:
        harness = PROLOGUE + f.read()
    paths = {name: "studio/lifts/" + name + ".luau"
             for name in ("Lifts", "LiftGeometry", "LiftBodies", "LiftHolds", "LiftConfig", "LiftBuild", "LiftParts", "ServiceBuild", "Dispatch",
                         "ServiceLift", "LiftRules", "LiftTypes", "LiftTowers", "LiftFrame", "LiftBanks", "SeoulBanks",
                         "LiftTowerRows", "LiftFields", "LiftState", "LiftCars", "LiftLoop", "LiftArrive", "LiftDepart", "ParkLift",
                         "ParkGeometry", "ParkCab")}
    paths.update({name: "studio/lifts/client/" + name + ".luau"
                  for name in ("LiftGui", "LiftNames", "Rumble", "LiftRead", "LiftWake", "LiftWorld", "LiftDoors", "LiftDisplays",
                               "LiftHud", "LiftHudLayout", "LiftRide", "LiftPrompts", "LiftLoad", "Glide",
                               "LiftGlide")})
    for name in ("Scope", "Limiter", "SayOnce"):
        paths[name] = "studio/services/ReplicatedStorage/DalbitShared/" + name + ".luau"
    paths["LiftClient"] = "studio/lifts/client/LiftClient.client.luau"
    sources = "return { %s }" % ", ".join("%s = %s" % (name, source(path)) for name, path in paths.items())
    return bmt.run(bmt.bundle({"harness": harness, "gate": sources}), ["-O2"])


if __name__ == "__main__":
    sys.exit(main())
