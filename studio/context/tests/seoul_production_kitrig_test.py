#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_kitrig.py: a made-up Kit text read as data (nested frozen tables,
bracketed keys through a local's Kit table, locals, Plan values, arithmetic, booleans, lists, comments holding quotes
and braces), each refusal (a local assigned twice, an expression it doesn't evaluate, the venue field missing, a long
comment), and the real Kit's stadium Rig and names read whole. Prints a FAIL line per failure and one DONE line, and
exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_kitrig_test.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_production_kitrig as kr  # noqa: E402

PLAN = dict(AVATAR_H=5.5, CLUB_RIG_MIN_Z=11)
KIT = """
Kit.LaserRigNames = table.freeze({
	Set = table.freeze({ Centre = "Centre", Edge = "Edge" }), -- the sets' names: "quoted" and {braced}
	Aim = table.freeze({ Deck = "Deck" }),
})
do
	local RIG = Kit.LaserRigNames
	local OVER = Plan.AVATAR_H + Plan.CLUB_RIG_MIN_Z -- a head's clearance, the deck's "rule"
	local COUNT = 8 -- item 43: it's "about 8"
	local STADIUM_RIG = table.freeze({
		Sets = table.freeze({
			[RIG.Set.Centre] = table.freeze({
				Count = COUNT,
				Aim = RIG.Aim.Deck,
				Live = false,
				Share = 1 / 2,
				Low = -3,
			}),
		}),
		Aims = table.freeze({ [RIG.Aim.Deck] = table.freeze({ Pan = 360 / COUNT, High = 80 }) }),
		Clearance = table.freeze({ OverFloor = OVER }),
		Anchors = table.freeze({ RIG.Set.Centre, RIG.Set.Edge }),
	})
	Kit.ShowVenues = table.freeze({
		hanmadang = table.freeze({
			Rig = STADIUM_RIG,
		}),
	})
end
"""
failures = []


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def refuses(label, text):
    try:
        kr.read(text, PLAN)
        check(label, False, "read without a ValueError")
    except ValueError:
        pass


def test_read():
    rig = kr.read(KIT, PLAN)
    centre = rig["Sets"]["Centre"]
    check("read: a local through a bracketed key", centre["Count"] == 8, "%r" % centre)
    check("read: a name through the local's Kit table", centre["Aim"] == "Deck")
    check("read: a boolean", centre["Live"] is False)
    check("read: arithmetic and a negative", centre["Share"] == 0.5 and centre["Low"] == -3)
    check("read: a local in an expression", rig["Aims"]["Deck"]["Pan"] == 45 and rig["Aims"]["Deck"]["High"] == 80)
    check("read: Plan values", rig["Clearance"]["OverFloor"] == 16.5)
    check("read: a list", rig["Anchors"] == ["Centre", "Edge"])
    check("read_names: the names table", kr.read_names(KIT)["Set"]["Edge"] == "Edge")


def test_refusals():
    refuses("read: a local assigned twice", KIT.replace("local COUNT = 8", "local COUNT = 8\n\tlocal COUNT = 9"))
    refuses("read: an expression it doesn't evaluate", KIT.replace("1 / 2", "math.floor(1.5)"))
    refuses("read: the venue field missing", KIT.replace("Rig = STADIUM_RIG,", "Other = STADIUM_RIG,"))
    refuses("read: a long comment", KIT.replace("-- item 43", "--[[ item 43 ]]"))


def test_real_kit():
    rig, names = kr.rig(), kr.names()
    new = [n for n, s in rig["Sets"].items() if "Count" in s]
    check("real Kit: the stadium's new sets have counts, aims and switches",
          len(new) > 0 and all(isinstance(rig["Sets"][n]["Live"], bool) and rig["Sets"][n]["Aim"] in rig["Aims"]
                               for n in new), "%r" % new)
    check("real Kit: every set a LaserRigNames.Set name", all(n in names["Set"].values() for n in rig["Sets"]))
    check("real Kit: the clearance a number", isinstance(rig["Clearance"]["OverFloor"], float))


test_read()
test_refusals()
test_real_kit()
print("DONE seoul_production_kitrig: %d failed" % len(failures))
sys.exit(1 if failures else 0)
