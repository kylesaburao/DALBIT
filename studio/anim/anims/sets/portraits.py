"""The living photocards' portrait set (PORTRAIT_ANIMATIONS, written to out/portraits); build_portraits builds, checks
and writes it, and STAR_PORTRAITS names each celebrity's portrait by star id (Kit.Celeb.Stars)."""
import os
import re

from ..emit import OUT_DIR, write_animation
from ..npc import BODY_FRONT, HEAD_HALF, LIP_GAP, MOUTH, ON_TOP, stand, UPPER_BODY
from ..rig import arm, ARM_RADIUS, BODY_BOXES, EAR, Reach, RELAX
from ..sources import kit_text
from .celeb import (
    AKIMBO_POLE, CHEEK_V, check_celeb, EAR_POLE, ELBOW_OUT_FREE, HIP_REST, tag, WAVE_HAND,
)

# ---------------------------------------------------------------- the living photocards' portraits
# One looped animation per celebrity's signature pose (the photocard answers 9 and 12, docs/DIRECTOR-HANDOFF.md):
# each card's 3D head-and-shoulders holds its pose while it breathes (the chest and shoulders rise) and shifts its
# weight a little, frame 0 already at the pose (the card's runtime starts it there). The blink is the card's face
# swap, not keyed here. Built like the Celeb set's PhotoPose (upper(): only the waist, neck and arms are keyed, so the
# hips and legs stay at rest under the card's head-and-shoulders crop) and checked with the Celeb set's checks
# (check_npc, plus the hand on the headphone cup).
#
# R15 has no finger bones: a hand is one block, shaped only by the forearm's angle and the wrist's pitch (arm()'s
# wrist). The finger heart, the V and the open palm are read from where the hand is and how the wrist tips it; the
# fingers themselves can't cross, part or open.
PORTRAITS_FOLDER = "portraits"   # out/portraits (Rojo: ServerStorage.DalbitAnims.portraits; the user named the folder)
PORTRAITS_DIR = os.path.join(OUT_DIR, PORTRAITS_FOLDER)

PORTRAIT_LOOP = 4.0        # one slow breath and one weight shift: "looping every few seconds" (answer 9), at a resting
                           # breath's pace (about fifteen a minute)
INHALE_AT = 1.6            # the breath's top: a slower out-breath than in-breath, as at rest
SHIFT_AT = 2.8             # the weight shift's far side, after the breath's top so the two don't land together
BREATH_RISE = 0.03         # studs the chest and shoulders rise at the breath's top (upper()'s hop): seen on the card's
                           # crop, small enough that a held hand stays on its mark
BREATH_PITCH = 1.5         # degrees the chest opens (pitched back) at the breath's top
BREATH_HEAD = -1.0         # the head's counter-pitch per degree of the chest's, so the gaze stays on the camera
SHIFT_ROLL = 2.0           # degrees the upper body leans to its left as the weight settles onto one hip
SHIFT_YAW = 1.5            # degrees it turns with the lean
SHIFT_HEAD = -0.5          # the head's counter-roll per degree of lean, so the face stays near level

# Hand targets (neck frame: the head's pivot at the chin; waist frame: the UpperTorso's pivot at the waist).
FINGER_HEART = (0.25, MOUTH[1] - 0.45, MOUTH[2] - LIP_GAP - 0.1)   # the right hand just under and before the chin,
                           # a little to the right (the hand off the chin's centre so the face stays clear)
CHIN_REST = (0.1, -(ARM_RADIUS + ON_TOP), -(HEAD_HALF[2] + ARM_RADIUS + ON_TOP))   # the right hand under the
                           # chin: its centre a resting hand's clearance below the chin and before the face, cupping it
OVERHEAD_ARM = arm(155, -8, -40, 25, -20)   # PortraitHeartOverhead, each arm (mirrored by arm()'s side): both arms
                           # raised in an arch, forearms curved in over the head. The block rig's arms are too short to
                           # meet over its head with the forearms kept ARM_RADIUS off it: the most inward clear arch
                           # (found by sweeping these angles against check_npc) leaves the hands apart either side of
                           # the crown, so the heart reads as the arms' ring, not touching hands
FIST_AT_CHEST = (-0.55, 1.1, -(BODY_FRONT + ARM_RADIUS + 0.25))   # waist frame: the left fist at chest height,
                           # forearm across before the ribs
HELMET_HAND = (-(BODY_BOXES[0][2][0] + 0.55), 0.35, -0.7)   # root frame: the left hand at the hip's front, the
                           # forearm curled forward round a (mimed) helmet held against the hip
HELMET_POLE = (-0.2, -0.75, 0.35)   # its elbow back and out, the upper arm hugging the helmet to the side
CROSSED_UNDER = (-0.05, 0.95, -0.95)   # waist frame: the right hand at the midline, its forearm the lower one across
                           # the chest (a block forearm held ARM_RADIUS off the chest reaches only to the midline, so
                           # the hands tuck there rather than under the opposite upper arms)
CROSSED_OVER = (0.1, 1.2, -1.35)       # the left hand just past the midline, its forearm laid over the right one
LOOK_BACK_TURN = 35        # LookBack: the upper body turned away to its left (the waist's limit is 40)
LOOK_BACK_HEAD = -40       # and the head turned back past it toward the camera (the head's limit is 45)

HEART_HINT = arm(60, 0, 0, 140)
CHIN_HINT = arm(50, 0, 0, 145)
CHEST_HINT = arm(30, 5, 0, 120)
EAR_HINT = arm(40, 40, 0, 140)
HIP_HINT = arm(10, 40, -30, 100)
CROSS_HINT = arm(40, -10, 0, 120)


def ear(wrist=-10):
    """A hand on the headphone cup (EAR, the rig's outer face of the right cup), its elbow out to the side."""
    return Reach("neck", EAR, EAR_HINT, wrist=wrist, pole=EAR_POLE)


def hip():
    """The left hand on the hip, akimbo (PhotoPose's)."""
    return Reach("root", HIP_REST, HIP_HINT, pole=AKIMBO_POLE)


# Name -> the pose held: waist and neck angles (degrees, angles() order), each arm an arm() spec or a Reach, and the
# key's extra Celeb tags (out_max: an elbow allowed to stand out; ear: the right hand on the cup). The names are the
# uploaded files' names: plain motions, nothing a safety classifier could flag.
POSES = {
    "PortraitFingerHeart": dict(waist=(0, -4, 3), neck=(-4, -6, -8), left=RELAX,
                                right=Reach("neck", FINGER_HEART, HEART_HINT, wrist=-30)),
    "PortraitCheekV": dict(waist=(0, -6, 3), neck=(2, 6, -10), left=RELAX,
                           right=Reach("neck", CHEEK_V, arm(40, 0, 0, 140), wrist=15)),
    "PortraitChinRest": dict(waist=(-4, -5, 0), neck=(-2, 4, -8), left=RELAX,
                             right=Reach("neck", CHIN_REST, CHIN_HINT, wrist=-35)),
    "PortraitHeartOverhead": dict(waist=(2, 0, 0), neck=(-2, 0, 0), right=OVERHEAD_ARM, left=OVERHEAD_ARM),
    "PortraitHeldWave": dict(waist=(1, 6, 0), neck=(3, 4, 5), left=RELAX,
                             right=Reach("waist", WAVE_HAND, arm(80, 10, 0, 110), wrist=10)),
    "PortraitLookBack": dict(waist=(0, LOOK_BACK_TURN, 0), neck=(-3, LOOK_BACK_HEAD, 6), left=RELAX, right=RELAX),
    "PortraitHeadsetFist": dict(waist=(-2, 0, 0), neck=(-3, -4, -4), right=ear(),
                                left=Reach("waist", FIST_AT_CHEST, CHEST_HINT, wrist=-10),
                                tags=dict(ear=True, out_max=ELBOW_OUT_FREE)),
    "PortraitHelmetCarry": dict(waist=(0, -8, -3), neck=(0, 8, 4), right=RELAX,
                                left=Reach("root", HELMET_HAND, arm(25, 20, 0, 95), wrist=-10, pole=HELMET_POLE),
                                tags=dict(out_max=ELBOW_OUT_FREE)),
    "PortraitHandOnHip": dict(waist=(1, -6, 4), neck=(2, 6, -6), right=RELAX, left=hip(),
                              tags=dict(out_max=ELBOW_OUT_FREE)),
    "PortraitArmsCrossed": dict(waist=(2, 0, 0), neck=(2, 0, 0),
                                right=Reach("waist", CROSSED_UNDER, CROSS_HINT, wrist=-10),
                                left=Reach("waist", CROSSED_OVER, CROSS_HINT, wrist=-10)),
    "PortraitHeadphoneHand": dict(waist=(0, 4, -3), neck=(4, -8, -10), left=RELAX, right=ear(wrist=-5),
                                  tags=dict(ear=True, out_max=ELBOW_OUT_FREE)),
}

# Star id (Kit.Celeb.Stars) -> its portrait (answer 12). The five UNBROKEN idols each have their own: the leader and
# main dancer the big heart overhead, the main vocal the chin rest, the lead vocal the finger heart, the rapper the V
# and the maknae the held wave.
STAR_PORTRAITS = {
    "unbroken_ira": "PortraitFingerHeart",
    "unbroken_gaeul": "PortraitCheekV",
    "unbroken_haneul": "PortraitChinRest",
    "unbroken_kaede": "PortraitHeartOverhead",
    "unbroken_suzu": "PortraitHeldWave",
    "han_seoah": "PortraitLookBack",
    "glitch_moon": "PortraitHeadsetFist",
    "lena_kwon": "PortraitHelmetCarry",
    "mara_jung": "PortraitHandOnHip",
    "oda_ryu": "PortraitArmsCrossed",
    "hexa": "PortraitHeadphoneHand",
}


def held(t, pose, breath, shift):
    """One key of a held pose: breath 0..1 (1 the breath's top), shift 0..1 (1 the weight shift's far side)."""
    pw, yw, rw = pose["waist"]
    pn, yn, rn = pose["neck"]
    chest, lean = BREATH_PITCH * breath, SHIFT_ROLL * shift
    f = stand(t, waist=(pw + chest, yw + SHIFT_YAW * shift, rw + lean),
              neck=(pn + BREATH_HEAD * chest, yn, rn + SHIFT_HEAD * lean),
              right=pose["right"], left=pose["left"], lift="raised", hop=BREATH_RISE * breath)
    return tag(f, **pose.get("tags", {}))


def portrait(name):
    """The builder for one pose's loop: at rest in the pose, the breath's top, the shift's far side, and back."""
    pose = POSES[name]

    def build():
        return PORTRAIT_LOOP, True, [
            held(0.0, pose, 0.0, 0.0),
            held(INHALE_AT, pose, 1.0, 0.5),
            held(SHIFT_AT, pose, 0.3, 1.0),
            held(PORTRAIT_LOOP, pose, 0.0, 0.0),
        ]
    return build


# Name -> (builder, body, keyed poses), as the Celeb set's table.
PORTRAIT_ANIMATIONS = {name: (portrait(name), "standing", UPPER_BODY) for name in POSES}


def star_checks():
    """Every STAR_PORTRAITS star is one of Kit.Celeb.Stars and every portrait is in POSES. Returns the errors."""
    text = kit_text()
    errs = []
    for star, name in STAR_PORTRAITS.items():
        if len(re.findall(r"^\s*" + re.escape(star) + r"\s*=\s*\{", text, re.M)) != 1:
            errs.append(f"STAR_PORTRAITS has {star}, which is not one Kit.Celeb.Stars entry")
        if name not in POSES:
            errs.append(f"STAR_PORTRAITS gives {star} {name}, which is not in POSES")
    return errs


def build_portraits():
    """Builds, checks and writes PORTRAIT_ANIMATIONS into PORTRAITS_DIR. Returns whether a check failed."""
    os.makedirs(PORTRAITS_DIR, exist_ok=True)
    errs = star_checks()
    for e in errs:
        print(e + "  FAIL")
    failed = bool(errs)
    for name, (build, body, keys) in PORTRAIT_ANIMATIONS.items():
        period, loop, frames = build()
        errs, info = check_celeb(name, body, keys, period, loop, frames)
        status = "ok" if not errs else "FAIL"
        print(f"{name:22s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {body}, {len(keys)} poses"
              f"  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        write_animation(PORTRAITS_DIR, name, loop, frames, set(keys))
    return failed
