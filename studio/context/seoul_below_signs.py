#!/usr/bin/env python3
"""Seoul 2100 (brief 42), s5's Below section: the below-street sign words, one table each (Korean over English; screen
text upper case, never the middle dot). Python 3, stdlib only, no imports: the layout (seoul_below_base) and the
fit-out modules (the corridor, crew, plant and stores modules) all read their words here, so each room has one name
on every plate (answers 116 and 135).

    WAYFINDING    a corridor plate's destination key -> (ko, en): where a sign at an opening points
    ROOM_SIGNS    a room kind -> (ko, en): the plate over and beside that room's doors; a kind it lacks is signed by
                  its own module's words (or, on the corridor, by WAYFINDING through the room's name)
    corridor_plated(corridors, services_depth, hs)
                  the names a corridor's own plate already signs: a room whose door the corridor's plate over its
                  opening serves is not signed again by its own module (one plate a door)

The suite: python3 studio/context/tests/seoul_below_signs_test.py
"""

WAYFINDING = {                  # destination key -> (Korean, English): one plate, Korean over English
    "STAGE": ("무대", "STAGE"),
    "NEEDLE": ("바늘", "NEEDLE"),
    "GUST": ("바람", "GUST"),
    "SKY_GATE": ("하늘문", "SKY GATE"),
    "DOCK": ("하역장", "DOCK"),
    "PLANT": ("기계층", "PLANT"),
    "EXIT": ("출구", "EXIT"),
    "ENTRANCE": ("정문", "MAIN ENTRANCE"),
    "CONCOURSE": ("콘코스", "CONCOURSE"),
    "CONTROL": ("공연제어실", "SHOW CONTROL"),
    "STORES": ("창고", "STORES"),
    "WORKSHOP": ("작업장", "WORKSHOP"),
    "CREW": ("직원실", "CREW"),
    "GREEN": ("대기실", "GREEN ROOM"),
    "LIFT": ("승강기", "LIFT"),
    "STAIR": ("계단", "STAIRS"),
}

# The plate over a room's door in its corridor's wall and beside the door, by the room's kind (the user approved these
# words, answers 116 and 135). Show control and the DJ green room take the corridor's own destination words.
ROOM_SIGNS = dict(
    green_headliner=("헤드라이너 대기실", "HEADLINER SUITE"), wardrobe=("의상 분장실", "WARDROBE AND MAKEUP"),
    artist_lounge=("아티스트 라운지", "ARTIST LOUNGE"), canteen=("직원 식당", "CANTEEN"),
    changing=("탈의실", "CHANGING ROOM"), first_aid=("응급 처치실", "FIRST AID"), security=("보안실", "SECURITY"),
    spares_cage=("예비품 창고", "SPARES CAGE"), substation=("변전실", "SUBSTATION"), comms=("통신실", "COMMS ROOM"),
    generator=("발전기실", "GENERATOR ROOM"), pump=("펌프실", "PUMP ROOM"), water_tanks=("저수조실", "WATER TANKS"),
    data=("데이터실", "DATA ROOM"), deep_storage=("지하 창고", "DEEP STORAGE"),
    hv_switch=("고압 배전실", "HV SWITCH ROOM"), transformer=("변압기실", "TRANSFORMER ROOM"),
    show_control=WAYFINDING["CONTROL"], green_dj=WAYFINDING["GREEN"],
)


def room_sign(kind, own):
    """(ko, en) for a plate at a room of `kind`: its ROOM_SIGNS words, else `own` (the calling module's)."""
    found = ROOM_SIGNS.get(kind)
    return own if found is None else found


KEY_HEAD_H, KEY_CASING, KEY_LINE, KEY_LEADING, KEY_MARGIN = (
    "DOOR_OPENING_H", "CASING_W", "SIGN_LINE", "SIGN_LEADING", "SIGN_MARGIN")  # house values the plate band reads
KEY_Z, KEY_H, KEY_OPENINGS, KEY_TO = "z", "h", "openings", "to"   # a Corridor record's fields


def corridor_plated(corridors, services_depth, hs):
    """The set of names (an opening's `to`) that a corridor in `corridors` signs with its own plate over the opening:
    the corridor's plate band, from the door's head and casing up to the services line (services_depth under the
    ceiling), holds a two-row plate pair, as the corridor module's plate rule has it."""
    pair_h = 2 * (hs[KEY_LINE] * hs[KEY_LEADING] + hs[KEY_MARGIN])
    plated = set()
    for cor in corridors:
        band = cor[KEY_H] - services_depth - hs[KEY_HEAD_H] - hs[KEY_CASING]
        if band >= pair_h:
            plated.update(o[KEY_TO] for o in cor.get(KEY_OPENINGS, ()))
    return plated
