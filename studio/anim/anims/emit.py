"""The rbxmx writer and the out paths: one KeyframeSequence per animation (to_rbxmx, with its Pose tree, easing and
KeyframeMarkers), the name each file carries (file_name, FILE_NAMES) and where it is written (out_path, the set folders
under OUT_DIR, which Rojo maps to ServerStorage.DalbitAnims). A set module writes its animations with write_animation
into its own folder."""
import hashlib
import os

from .rig import TREE

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # studio/anim
OUT_DIR = os.path.join(HERE, "out")
HARDSTYLE_DIR = os.path.join(OUT_DIR, "Hardstyle")   # the brief 18 item 16 dances (HARDSTYLE)
DJ_DIR = os.path.join(OUT_DIR, "DJ")                 # the brief 18 item 52 gear animations (DJ_ANIMATIONS)
FOOD_DIR = os.path.join(OUT_DIR, "Food")             # the phase 6b1 food animations (FOOD_ANIMATIONS)
CELEB_DIR = os.path.join(OUT_DIR, "Celeb")           # the phase 6b2 Celeb set (CELEB_ANIMATIONS; the user named the folder)
PREMIUM_DIR = os.path.join(OUT_DIR, "premium")       # the brief 61 item 29 premium set (PREMIUM_ANIMATIONS; the user named the folder)
SHOP_DIR = os.path.join(OUT_DIR, "Shop")             # the phase 6c shop's moves and emotes (SHOP)
DINING_DIR = os.path.join(OUT_DIR, "Dining")         # the phase 6b3 Dining set (DINING_ANIMATIONS; the user named the folder)
FEATURES34_DIR = os.path.join(OUT_DIR, "features34")  # brief 34's area features (FEATURES34_ANIMATIONS; the user named the folder)
WORK_DIR = os.path.join(OUT_DIR, "work")             # the brief 61 item 104 staff gestures (WORK_ANIMATIONS)
EATING_DIR = os.path.join(OUT_DIR, "eating")         # the brief 74 eating reactions (EATING_ANIMATIONS)

PRIORITY_ACTION = 2     # Enum.AnimationPriority.Action
EASE = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}
DIRECTION = {"In": 0, "Out": 1, "InOut": 2}

# Name -> the file and KeyframeSequence name it is written under, where they differ: the uploaded file and its
# KeyframeSequence keep the name they were uploaded under (a file under studio/anim/out is never renamed or removed:
# Rojo watches the folder).
FILE_NAMES = {
    "Liquid": "Glowsticks",
    # the brief 74 eating set, each under a plain motion name (docs/ops/rules.md "Asset names")
    "CrispBite": "DoubleNod", "ChewNod": "SlowNod", "SpoonSlurp": "LeanIn", "SipExhale": "SettleBack",
    "WinceShake": "SideShake", "BlowCool": "CoolingBreath", "BlowCoolL": "CoolingBreathL",
    "SlowPat": "GentleTap", "SlowPatL": "GentleTapL", "TurnAsideSip": "TurnAside", "SkepticTilt": "SideTilt",
}
# ---------------------------------------------------------------- rbxmx writer
def num(v):
    s = f"{v:.6f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


class Refs:
    def __init__(self, name):
        self.name, self.n = name, 0

    def next(self):
        self.n += 1
        return "RBX" + hashlib.md5(f"{self.name}/{self.n}".encode()).hexdigest().upper()


def subtree_keyed(name, children, keyed):
    return name in keyed or any(subtree_keyed(c, children, keyed) for c in children.get(name, ()))


def pose_xml(lines, refs, name, pose, children, depth, ease, keyed=None, limb_ease=("Cubic", "InOut")):
    """keyed=None writes every pose at Weight 1. Otherwise only the named poses are keyed
    (Weight 1); their ancestors are written as Weight 0 containers, which Roblox ignores at
    playback, and every other pose is left out, so a lower-priority track drives it."""
    ind = "  " * depth
    R, p = pose[name]
    style, direction = ease if name == "LowerTorso" else limb_ease
    lines.append(f'{ind}<Item class="Pose" referent="{refs.next()}">')
    lines.append(f"{ind}  <Properties>")
    lines.append(f'{ind}    <string name="Name">{name}</string>')
    cf = "".join(f"<{tag}>{num(v)}</{tag}>" for tag, v in
                 zip(("X", "Y", "Z"), p)) + "".join(
        f"<R{i}{j}>{num(R[i][j])}</R{i}{j}>" for i in range(3) for j in range(3))
    lines.append(f'{ind}    <CoordinateFrame name="CFrame">{cf}</CoordinateFrame>')
    lines.append(f'{ind}    <token name="EasingDirection">{DIRECTION[direction]}</token>')
    lines.append(f'{ind}    <token name="EasingStyle">{EASE[style]}</token>')
    weight = 1 if keyed is None or name in keyed else 0
    lines.append(f'{ind}    <float name="Weight">{weight}</float>')
    lines.append(f"{ind}  </Properties>")
    for child in children.get(name, ()):
        if keyed is None or subtree_keyed(child, children, keyed):
            pose_xml(lines, refs, child, pose, children, depth + 1, ease, keyed, limb_ease)
    lines.append(f"{ind}</Item>")


def to_rbxmx(name, loop, frames, keyed=None):
    """One KeyframeSequence. A keyframe's limbs ease into the next key by its "ease": "Linear", a (style, direction)
    pair (EASE, DIRECTION), else Cubic InOut; its "markers" are written as KeyframeMarkers (named, no value)."""
    children = {}
    for n, parent in TREE:
        if parent:
            children.setdefault(parent, []).append(n)
    refs = Refs(name)
    lines = ['<roblox version="4">',
             f'  <Item class="KeyframeSequence" referent="{refs.next()}">',
             "    <Properties>",
             f'      <string name="Name">{name}</string>',
             f'      <bool name="Loop">{"true" if loop else "false"}</bool>',
             f'      <token name="Priority">{PRIORITY_ACTION}</token>',
             "    </Properties>"]
    for f in frames:
        lines.append(f'    <Item class="Keyframe" referent="{refs.next()}">')
        lines.append("      <Properties>")
        lines.append('        <string name="Name">Keyframe</string>')
        lines.append(f'        <float name="Time">{num(f["t"])}</float>')
        lines.append("      </Properties>")
        ease = ("Linear", "InOut") if f["root_ease"] == "Linear" else ("Cubic", "InOut")
        if isinstance(f.get("ease"), tuple):
            limb = f["ease"]
        else:
            limb = ("Linear", "InOut") if f.get("ease") == "Linear" else ("Cubic", "InOut")
        pose_xml(lines, refs, "HumanoidRootPart", f["pose"], children, 3, ease, keyed, limb)
        for marker in f.get("markers", ()):
            lines.append(f'      <Item class="KeyframeMarker" referent="{refs.next()}">')
            lines.append("        <Properties>")
            lines.append(f'          <string name="Name">{marker}</string>')
            lines.append('          <string name="Value"></string>')
            lines.append("        </Properties>")
            lines.append("      </Item>")
        lines.append("    </Item>")
    lines += ["  </Item>", "</roblox>", ""]
    return "\n".join(lines)


def file_name(name):
    """The name an animation's file and KeyframeSequence carry: its FILE_NAMES entry, else its own."""
    return FILE_NAMES.get(name, name)


def out_path(folder, name):
    """The .rbxmx file an animation is written to: in its set's folder (OUT_DIR or one of the set folders above),
    under its file_name."""
    return os.path.join(folder, file_name(name) + ".rbxmx")


def write_animation(folder, name, loop, frames, keyed=None):
    """Writes one animation's KeyframeSequence (to_rbxmx) to out_path(folder, name)."""
    with open(out_path(folder, name), "w", encoding="utf-8") as fh:
        fh.write(to_rbxmx(file_name(name), loop, frames, keyed))
