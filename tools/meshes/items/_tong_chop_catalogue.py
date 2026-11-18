"""The five TONGS cosmetics as CHOPSTICKS in the same finishes (brief 74 item 36), for mb3's cosmetics pipeline: their
item ids and upload names. Not an item itself and free of bpy.

Ids and specs are food's: studio/build/Catalogue.luau's chopsticks_copper .. jade_chopsticks (food-74-tools, contract
docs/detail-notes/74/two-tools-contract.md section 7); the specs are dumped from that Catalogue (dump_specs.py --ref).
IDS is the one place the ids live in this pipeline; the item modules (tong_chopsticks_<finish>.py) take ITEM_ID from
it."""

# finish -> Catalogue id
IDS = {
    "copper": "chopsticks_copper",
    "moonstone": "chopsticks_moonstone",
    "titanium": "chopsticks_titanium",
    "gilt": "chopsticks_gilt",
    "jade": "jade_chopsticks",
}

# the sticks mesh's upload name per finish (meshes, 2026-11-17: plain names that can't clash with the existing
# chopsticks' uploads); an accent mesh is this plus its part (CopperTongChopsticksBands)
UPLOAD = {
    "copper": "CopperTongChopsticks",
    "moonstone": "MoonstoneTongChopsticks",
    "titanium": "TitaniumTongChopsticks",
    "gilt": "GiltTongChopsticks",
    "jade": "JadeTongChopsticks",
}
