"""The five TONGS cosmetics as CHOPSTICKS in the same finishes (brief 74 item 36), for mb3's cosmetics pipeline: their
item ids, upload names and a bridge for the dump. Not an item itself and free of bpy.

Ids and specs are food's: docs/detail-notes/74/two-tools-contract.md section 7 (origin/food-74-tools b1302924f). IDS
below is the one place the ids live in this pipeline; the item modules (tong_chopsticks_<finish>.py) take ITEM_ID
from it.

The bridge: until food's Catalogue carries the five items, this also runs as a plain script that writes a
Catalogue.luau with the contract's section 7 rows spliced in, for dump_specs.py --catalogue:

    python3 tools/meshes/items/_tong_chop_catalogue.py --base studio/build/Catalogue.luau --out <dir>/Catalogue.luau

PARTS and LIST copy the contract's table only for that bridge (no Catalogue holds them yet). Once food's Catalogue is
pushed, dump from it instead (dump_specs.py --ref <food's branch>, or --catalogue on its file) and delete PARTS, LIST
and the splice. The splice keeps the TONGS rows, so the old tongs items still dump while their modules exist."""
import argparse
import re

# finish -> Catalogue id (food's contract section 7)
IDS = {
    "copper": "chopsticks_copper",
    "moonstone": "chopsticks_moonstone",
    "titanium": "chopsticks_titanium",
    "gilt": "chopsticks_gilt",
    "jade": "jade_chopsticks",
}

# the stick mesh's upload name per finish (meshes, 2026-11-17: plain names that can't clash with the existing
# chopsticks' uploads); an accent mesh is this plus its part (CopperTongChopsticksFittings)
UPLOAD = {
    "copper": "CopperTongChopsticks",
    "moonstone": "MoonstoneTongChopsticks",
    "titanium": "TitaniumTongChopsticks",
    "gilt": "GiltTongChopsticks",
    "jade": "JadeTongChopsticks",
}

# ---- the bridge: the contract's section 7 as Catalogue source (see the module's docstring)
PARTS = {
    "copper": """sticks(0.05, 0.03, "Copper", function(z)
		return {
			{ "box", "Band", s = { 0.03, 0.034, 0.058 }, p = { -0.3, 0.017, z }, f = "BrassShade" },
			{ "box", "Cap", s = { 0.04, 0.034, 0.054 }, p = { -0.48, 0.017, z }, f = "BrassShade" },
		}
	end)""",
    "moonstone": """sticks(0.05, 0.03, "Stainless", function(z)
		return { { "box", "Sleeve", s = { 0.32, 0.036, 0.06 }, p = { -0.26, 0.018, z }, f = "Moonstone" } }
	end)""",
    "titanium": """sticks(0.046, 0.03, "Titanium", function(z)
		return { { "box", "Pad", s = { 0.22, 0.036, 0.054 }, p = { -0.27, 0.018, z }, f = "Hood" } }
	end)""",
    "gilt": """sticks(0.05, 0.022, "Gold", function(z)
		return {
			{ "box", "Band", s = { 0.012, 0.026, 0.058 }, p = { -0.3, 0.013, z }, f = "BrassShade" },
			{ "box", "Band", s = { 0.012, 0.026, 0.058 }, p = { -0.26, 0.013, z }, f = "BrassShade" },
		}
	end)""",
    "jade": """sticks(0.05, 0.03, "Celadon", function(z)
		return { { "box", "Band", s = { 0.014, 0.034, 0.058 }, p = { -0.3, 0.017, z }, f = "Gold" } }
	end)""",
}
LIST = {
    "copper": 'name = "COPPER CHOPSTICKS", slot = "CHOPSTICKS", price = 100',
    "moonstone": 'name = "MOONSTONE CHOPSTICKS", slot = "CHOPSTICKS", price = 150',
    "titanium": 'name = "TITANIUM CHOPSTICKS", slot = "CHOPSTICKS", price = 200',
    "gilt": 'name = "GILT CHOPSTICKS", slot = "CHOPSTICKS", price = 300',
    "jade": 'name = "JADE CHOPSTICKS", slot = "CHOPSTICKS", sale = Catalogue.Sale.Robux',
}

# where the bridge goes in the Catalogue: the parts after the last CHOPSTICKS spec, the rows before the CUP rows
PARTS_AFTER = re.compile(r"^\tchopsticks_najeon = sticks\(.*\n", re.M)
LIST_BEFORE = re.compile(r"^\t-- CUP \(table flair\)\n", re.M)


def parts_text():
    return "".join("\t%s = %s,\n" % (item_id, PARTS[finish]) for finish, item_id in IDS.items())


def list_text():
    return "".join("\t{ id = \"%s\", %s },\n" % (item_id, LIST[finish]) for finish, item_id in IDS.items())


def splice(text):
    """The Catalogue source with the bridge in it."""
    m = PARTS_AFTER.search(text)
    assert m, "no chopsticks_najeon spec to put the parts after"
    text = text[:m.end()] + parts_text() + text[m.end():]
    m = LIST_BEFORE.search(text)
    assert m, "no CUP rows to put the rows before"
    return text[:m.start()] + list_text() + text[m.start():]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--base", required=True, help="the Catalogue.luau to start from")
    ap.add_argument("--out", required=True, help="the Catalogue.luau to write")
    a = ap.parse_args()
    with open(a.base, encoding="utf-8") as f:
        text = splice(f.read())
    with open(a.out, "w", encoding="utf-8") as f:
        f.write(text)
    print("wrote", a.out)


if __name__ == "__main__":
    main()
