"""The stadium wall's side of each tower's collar joint (brief 60): the joint block (seoul_stadium_joint_block) and the
collar's white band (seoul_stadium_joint_band) as rows of the Stadium section, built by seoul_stadium_wall.build after
the wall, and their checks against the section's other parts. They stand only for the kit towers: everything here
reads the towers through the face seam (seoul_stadium_wall_forks_faces) and builds nothing while its FACES_FROM_KIT
is off, so the section is unchanged until the train turns it on.

Per tower, in the shell's seat order (the seam's towers(ctx)):
- the collar: of the seam's outermost stone at the street (outlines_at(0)), the outline the joint's bearing ray from
  the drum's centre crosses first (any may be non-convex: a wrapped collar);
- the shaft: the kit form's outline at grade (seoul_towers_kit.grade_outline of seoul_towerkit_face.tower_spec), and
  the tower's centre its vertex mean (seoul_towers_kit.centre);
- the bearing: its joint's gallery bearing (seoul_stadium.joints_at, the joint whose record's key is the tower's),
  in plan degrees;
- the neck roof's footprint: the joint record's crescent (from the seam to the tower's face between the end rays);
- the band's run: RING_BAND number seoul_stadium_wall_lines.ring_number(the gallery).
The block's parts go through a seoul_towerkit_sink.Sink (chunk models BLOCK_MODEL % key under the section, stream
STREAM); the band's strips into its line model under the section (seoul_stadium_joint_band.Lines), which
seoul_stadium_wall_fork_runs publishes with the drum's lines (seoul_stadium_wall_line_runs.stadium_roles).

API
    JointTower(key, joint, neck, ring): one tower's inputs (above).
    towers(ctx) -> [JointTower]: every tower's, [] while the seam is off.
    block_keys(ctx) -> {key}: the keys of the towers towers(ctx) gives (each with its joint block), without
        building their joints; empty while the seam is off.
    build(ctx, w) -> int: the blocks' and bands' rows on writer w, their part count (0 while the seam is off).
    checks(ctx, tables) -> [(passed, message)]: per tower seoul_stadium_joint_block.checks on the section's parts but
        the blocks' and the bands' own, its plumb cylinders as discs (plumb_discs); [] while the seam is off.

The suite: python3 studio/context/tests/seoul_stadium_wall_joints_test.py
"""
from __future__ import annotations

from typing import Any, NamedTuple, Optional, Sequence

import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_joint_band as JBD
import seoul_stadium_joint_block as JB
import seoul_stadium_wall_forks_faces as faces
import seoul_stadium_wall_lines as lines
import seoul_towerkit_sink as SK
import seoul_towers_drum_line as DL
import seoul_towers_rows as TR

Point = tuple[float, float]
Check = tuple[bool, str]

BLOCK_MODEL = "JointBlock%s"      # a tower's block chunk models' prefix: its key
STREAM = rows.STREAM_PERSISTENT
SECTION_MODEL = 0                 # the section's own model: the parent of the block's chunks and the band's line model


class JointTower(NamedTuple):
    key: str
    joint: JB.Joint
    neck: Optional[Sequence[Point]]
    ring: int


def _collar(ctx: Any, outlines: Sequence[Sequence[Point]], bearing: float, key: str) -> list[Point]:
    """Of the outlines at the street, the one the bearing ray from the drum's centre crosses first."""
    root = (ctx.root.x, ctx.root.y)
    hit: list[tuple[float, list[Point]]] = []
    for o in outlines:
        try:
            hit.append((JB.collar_hit(o, root, bearing)[0], list(o)))
        except ValueError:
            continue   # an outline the ray misses (a fin's stone apart from the collar) is not the collar
    if len(hit) == 0:
        raise ValueError("seoul_stadium_wall_joints: %s's stone at the street meets no ray at bearing %.3f"
                         % (key, bearing))
    return min(hit, key=lambda h: h[0])[1]


def towers(ctx: Any) -> list[JointTower]:
    """The module docstring's towers."""
    if not faces.FACES_FROM_KIT:
        return []
    import seoul_towerkit_face as kitface   # lazily, as the seam reads it
    import seoul_towers_joint as TJ
    import seoul_towers_kit as TK

    by_key = {j.record[TJ.J_KEY]: j for j in stadium.joints_at(ctx)}
    out = []
    for face in faces.towers(ctx):
        spec = kitface.tower_spec(ctx, face.key)
        j = by_key[face.key]
        bearing = DL.archive_dir(ctx, j.deg)
        joint = JB.Joint(_collar(ctx, face.outlines_at(0.0), bearing, face.key), list(TK.grade_outline(spec)),
                         TK.centre(spec), bearing)
        out.append(JointTower(face.key, joint, j.record[stadium.J_CRESCENT], lines.ring_number(j.key)))
    return out


def block_keys(ctx: Any) -> set[str]:
    """The module docstring's block_keys."""
    return set(faces.tower_keys(ctx)) if faces.FACES_FROM_KIT else set()


def build_towers(ctx: Any, w: Any, found: Sequence[JointTower]) -> int:
    """The blocks and bands of the towers given, on writer w: their part count."""
    count = 0
    for t in found:
        sink = SK.Sink(w, TR.HouseIds(), SECTION_MODEL, BLOCK_MODEL % t.key, STREAM)
        count += len(JB.build(sink, ctx, t.joint))
        count += JBD.build(w, ctx, t.joint, t.neck, SECTION_MODEL, t.ring)
    return count


def build(ctx: Any, w: Any) -> int:
    return build_towers(ctx, w, towers(ctx))


def _own(source: str) -> bool:
    """A part of the blocks or the bands (their Meta sourceIds)."""
    block = "%s.%s.%s." % (TR.HOUSE_PREFIX, TR.GROUP, JB.ROLE)
    return source.startswith(block) or source in lines.run_ids(lines.RING_BAND)


def checks_towers(ctx: Any, tables: dict[str, Any], found: Sequence[JointTower]) -> list[Check]:
    import seoul_stadium_joints as SJ   # lazily, as seoul_stadium_joint_block reads it

    read = rows.reader(tables)
    decoded = read.decoded()
    solids = [s for s in SJ.solids(read, decoded) if not _own(s.source)]
    discs = JB.plumb_discs(decoded)
    return [c for t in found for c in JB.checks(ctx, t.joint, solids, t.key, discs)]


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    found = towers(ctx)
    return checks_towers(ctx, tables, found) if len(found) > 0 else []
