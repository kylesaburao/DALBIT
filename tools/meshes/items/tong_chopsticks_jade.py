"""tong_chopsticks_jade: a pair of carved jade chopsticks, rounder than metal, a turned gold band on each
grip: the jade tongs' finishes as chopsticks (brief 74 item 36).
Surface (procedural, baked; jade_tongs' own settings): the jade with thin darker veins and deeper cloudy patches in its
own green, a slow mottle and softly polished edges; the gold mottled, rubbed bright, darker in its hollows. Meshes:
the sticks (colour; one waxy roughness) and the bands (colour; one gold roughness); each is one finish, so metalness
and roughness are uniform."""
from items import _batch4_forms as F
from items import _tong_chop as T
from items import jade_tongs as SOURCE
from lib.ctx import MAP_COLOR

FINISH = "jade"
ITEM_ID = T.item_id(FINISH)
TEX_SIZE = T.TEX_SIZE
ACCENTS = (T.Accent("Band"),)
ACCENTS_PART = "Bands"
CORNER, CORNER_SEGMENTS = 0.42, 4  # carved stone: generously rounded
# the jade deepened from the finish's pale celadon to a full green (lower value, fuller saturation; its own hue)
JADE_TONE = dict(value=0.45, sat=2.0)

DETAILS = (
    ("grips: bands and veins", (-0.3, 0.015, 0.0), 0.34, 25, 50),
    ("grip, top", (-0.35, 0.015, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.008, 0.0), 0.2, 25, 35),
)


def build(ctx):
    sticks_name, accents_name = T.mesh_names(FINISH, ACCENTS_PART)
    stick_f = T.stick_finish(ctx)
    band_f = T.accent_finish(ctx, ACCENTS)
    jade = F.dressed(ctx, stick_f, sticks_name, **JADE_TONE, **T.on_grip(ctx, SOURCE.JADE))
    gold = F.dressed(ctx, band_f, accents_name, **SOURCE.GOLD)
    sticks = T.sticks(ctx, sticks_name, jade, CORNER, CORNER_SEGMENTS)
    bands = T.accents(ctx, accents_name, gold, CORNER, CORNER_SEGMENTS, ACCENTS)
    return [T.tag(ctx, sticks, stick_f, maps=(MAP_COLOR,), rough=SOURCE.JADE_ROUGHNESS),
            T.tag(ctx, bands, band_f)]
