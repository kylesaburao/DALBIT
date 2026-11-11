#!/usr/bin/env python3
"""Contact sheets for the animations, drawn from build_anims.py's own rig model.

Run:  uv run --with matplotlib python3 studio/anim/render_sheets.py [--food | --celeb | --shop | --premium | --out DIR] [Name ...]
With no names it draws the 6a NPC set into docs/detail-notes/6a/anim-sheets/<Name>.png; --food
draws the 6b1 food set (FOOD_ANIMATIONS) into docs/detail-notes/6b/anim-sheets; --celeb the 6b2
Celeb set (CELEB_ANIMATIONS) into docs/detail-notes/6b2/anim-sheets; --shop the 6c shop set (SHOP)
into docs/detail-notes/6c/anim-sheets. A club animation (ANIMATIONS) or any named animation is
drawn into --out (default: the 6a folder).
Each sheet has one column per keyframe, the side view on top (the character faces left) and
the front view below (facing the viewer), with the modelled furniture (table and seat, or
the work top), the hand targets (x) and each hand's path over the whole animation (dotted).
Unkeyed arms and legs are grey: the base track plays them; a club animation keys the whole
body, so its legs and feet (heel to toe) are drawn in each side's colour over the floor. For
eyeballing poses without Studio; the checks live in build_anims.py.
"""

import os
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_anims as B  # noqa: E402

OUT = os.path.join(B.REPO, "docs", "detail-notes", "6a", "anim-sheets")
FOOD_OUT = os.path.join(B.REPO, "docs", "detail-notes", "6b", "anim-sheets")
CELEB_OUT = os.path.join(B.REPO, "docs", "detail-notes", "6b2", "anim-sheets")
SHOP_OUT = os.path.join(B.REPO, "docs", "detail-notes", "6c", "anim-sheets")
PREMIUM_OUT = os.path.join(B.REPO, "docs", "premium-captures", "anim-sheets")   # git ignores docs/*-captures
PANEL = 2.4            # inches per panel
PATH_SAMPLES = 12      # samples of each hand's path between two keyframes
COLOUR = {"Right": "#c0392b", "Left": "#2e6fb5", "body": "#444444", "unkeyed": "#b0b0b0",
          "furniture": "#d9c7a7", "target": "#111111"}


def hull(points):
    pts = sorted(set(points))
    if len(pts) < 3:
        return pts

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (p[1] - h[-2][1])
                                   - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0])) <= 0:
                h.pop()
            h.append(p)
        return h
    lower, upper = half(pts), half(reversed(pts))
    return lower[:-1] + upper[:-1]


def view(p, side_view):
    """Side: forward (-Z) to the left. Front: the character's right on the viewer's left."""
    return (p[2], p[1]) if side_view else (-p[0], p[1])


def draw_box(ax, corners, side_view, **style):
    h = hull([view(c, side_view) for c in corners])
    ax.fill([p[0] for p in h], [p[1] for p in h], **style)


def joints(pose):
    w = B.fk(pose)
    Rw, pw = w["waist"]
    out = {"world": w, "arms": {}, "legs": {}}
    R0, p0 = w["root"]
    for name, s in B.SIDES:
        shoulder = B.add(pw, B.app(Rw, (s * B.SHOULDER[0], B.SHOULDER[1], B.SHOULDER[2])))
        Rs = B.mul(Rw, pose[name + "UpperArm"][0])
        top = B.add(shoulder, B.app(Rs, (s * B.ELBOW[0], 0.0, 0.0)))   # the upper arm's top centre
        pe, pwr, ph = w[name + "Arm"]
        out["arms"][name] = (top, pe, pwr, ph)
        hip = B.add(p0, B.app(R0, (s * B.HIP_X, 0.0, 0.0)))
        knee = B.add(p0, B.app(R0, w[name + "Leg"][0]))
        out["legs"][name] = (hip, knee, w[name + "Leg"][1])
    return out


def draw(ax, frame, keys, paths, side_view, gear=()):
    pose = frame["pose"]
    j = joints(pose)
    w = j["world"]
    dance = "furniture" not in frame
    for _, fr, c, h in gear:   # the DJ set's console and gear boxes
        draw_box(ax, B.box_corners(w[fr], c, h), side_view, color=COLOUR["furniture"], alpha=0.45, lw=0)
    for _, fr, c, h in frame.get("furniture", ()):
        draw_box(ax, B.box_corners(w[fr], c, h), side_view, color=COLOUR["furniture"], alpha=0.6, lw=0)
    for _, fr, c, h in frame.get("obstacles", ()):
        if (_, fr, c, h) not in frame["furniture"]:
            draw_box(ax, B.box_corners(w[fr], c, h), side_view, color=COLOUR["unkeyed"], alpha=0.35, lw=0)
    if dance:
        ax.axhline(-B.LEG, color=COLOUR["furniture"], lw=1.2)               # the floor (the rig's ankles at rest)
    elif frame["obstacles"] != frame["furniture"]:
        ax.axhline(-B.SEAT_HIP, color=COLOUR["furniture"], lw=1.2)          # the seat top
    else:
        ax.axhline(-B.STAND_HIP, color=COLOUR["furniture"], lw=1.2)         # the floor
    for fr, c, h in B.BODY_BOXES:
        draw_box(ax, B.box_corners(w[fr], c, h), side_view, color=COLOUR["body"], alpha=0.25, lw=0)
    for name, _ in B.SIDES:
        hip, knee, ankle = j["legs"][name]
        pts = [view(p, side_view) for p in (hip, knee, ankle)]
        col = COLOUR[name] if dance else COLOUR["unkeyed"]
        ax.plot([p[0] for p in pts], [p[1] for p in pts], color=col, lw=5, solid_capstyle="round")
        if dance:
            _, toe, heel = [view(p, side_view) for p in B.sole(w, name)]
            ax.plot([toe[0], heel[0]], [toe[1], heel[1]], color=col, lw=3, solid_capstyle="butt")
    order = ("Left", "Right") if side_view else ("Right", "Left")
    for name in order:
        keyed = name + "UpperArm" in keys
        pts = [view(p, side_view) for p in j["arms"][name]]
        col = COLOUR[name] if keyed else COLOUR["unkeyed"]
        ax.plot([p[0] for p in pts[:3]], [p[1] for p in pts[:3]], color=col, lw=5, solid_capstyle="round")
        ax.plot([pts[2][0], pts[3][0]], [pts[2][1], pts[3][1]], color=col, lw=8, solid_capstyle="butt")
        if keyed:
            ax.plot([p[0] for p in paths[name]], [p[1] for p in paths[name]], ":", color=col, lw=0.8)
    for _, target in frame.get("reach", ()):
        p = view(target, side_view)
        ax.plot(p[0], p[1], "x", color=COLOUR["target"], ms=6, mew=1.5)
    for side, target, _ in frame.get("contact", ()):   # a DJ contact: the gear point, ringed in the hand's colour
        p = view(target, side_view)
        ax.plot(p[0], p[1], "o", mfc="none", color=COLOUR[side], ms=9, mew=1.5)
    Rn, pn = w["neck"]
    face = view(B.add(pn, B.app(Rn, B.MOUTH)), side_view)
    ax.plot(face[0], face[1], "o", color=COLOUR["body"], ms=3)


def sheet(name, out):
    gear, wide = (), False
    if name in B.ANIMATIONS:
        build, keys = B.ANIMATIONS[name], {n for n, _ in B.TREE}
        body = f"{B.BEATS[name]['beats']} beats"
    elif name in B.SHOP_EMOTES:
        build, keys, body = B.SHOP_EMOTES[name], {n for n, _ in B.TREE}, "emote"
    elif name in B.PREMIUM_ANIMATIONS:
        build, keys, body = B.PREMIUM_ANIMATIONS[name], {n for n, _ in B.TREE}, "premium"
    elif name in B.DJ_ANIMATIONS:
        dj_build, spot = B.DJ_ANIMATIONS[name]
        period, loop, frames, hit = dj_build()
        build, keys, gear, wide = (lambda: (period, loop, frames)), {n for n, _ in B.TREE}, B.GEAR_BOX[spot], True
        body = f"{spot}, " + (f"hit {hit:g} s" if hit is not None else f"{B.DJ_BEATS[name]['beats']} beats"
                              if name in B.DJ_BEATS else "no hit")
    elif name in B.CELEB_ANIMATIONS:   # the 6b2 Celeb set: FanCheer keys the whole body, the rest like the 6a set
        build, body, keys = B.CELEB_ANIMATIONS[name]
    else:
        build, body, keys = B.RESTAURANT_ANIMATIONS[name]
    period, loop, frames = build()
    paths = {side: [] for side, _ in B.SIDES}
    for i in range(len(frames) - 1):
        for k in range(PATH_SAMPLES):
            w = B.fk(B.interpolate(frames[i]["pose"], frames[i + 1]["pose"], k / PATH_SAMPLES))
            for side, _ in B.SIDES:
                paths[side].append(w[side + "Arm"][2])
    n = len(frames)
    fig, axes = plt.subplots(2, n, figsize=(PANEL * n * 0.8, PANEL * 2), squeeze=False)
    for col, frame in enumerate(frames):
        for row, side_view in enumerate((True, False)):
            ax = axes[row][col]
            vp = {s: [view(p, side_view) for p in ps] for s, ps in paths.items()}
            draw(ax, frame, keys, vp, side_view, gear)
            ax.set_aspect("equal")
            if wide:   # the DJ set: the console ahead and the gear either side
                ax.set_xlim(-3.6, 1.2) if side_view else ax.set_xlim(-5.0, 5.0)
            else:
                ax.set_xlim(-3.2, 1.6) if side_view else ax.set_xlim(-2.4, 2.4)
            ax.set_ylim(-2.2, 4.4 if name in B.AIRBORNE or name in B.CELEB_ANIMATIONS else 3.9 if name in B.SHOP or name in B.PREMIUM_ANIMATIONS else 3.4)   # the shop's arms go overhead
            ax.set_xticks([])
            ax.set_yticks([])
            if row == 0:
                ax.set_title(f"t={frame['t']:g}", fontsize=9)
    axes[0][0].set_ylabel("side (facing left)", fontsize=8)
    axes[1][0].set_ylabel("front", fontsize=8)
    fig.suptitle(f"{name}: {body}, {period:g} s, {'loop' if loop else 'once'}, keys {len(keys)} poses", fontsize=10)
    fig.tight_layout()
    os.makedirs(out, exist_ok=True)
    path = os.path.join(out, name + ".png")
    fig.savefig(path, dpi=110)
    plt.close(fig)
    return path


def main():
    args, out = sys.argv[1:], OUT
    if args[:1] == ["--food"]:
        out, args = FOOD_OUT, args[1:] or list(B.FOOD_ANIMATIONS)
    elif args[:1] == ["--celeb"]:
        out, args = CELEB_OUT, args[1:] or list(B.CELEB_ANIMATIONS)
    elif args[:1] == ["--shop"]:
        out, args = SHOP_OUT, args[1:] or list(B.SHOP)
    elif args[:1] == ["--premium"]:
        out, args = PREMIUM_OUT, args[1:] or list(B.PREMIUM_ANIMATIONS)
    elif args[:1] == ["--out"]:
        out, args = args[1], args[2:]
    for name in (args or B.NPC_ANIMATIONS):
        print(sheet(name, out))


if __name__ == "__main__":
    main()
