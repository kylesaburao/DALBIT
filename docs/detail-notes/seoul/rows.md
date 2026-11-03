# Seoul part rows (the shared section schema, v3)

The contract between every section generator (`seoul_<area>.py`) and the one Luau row builder,
`SeoulParts.rows(sectionModel, tables)`. Settled by s1 with s2 to s5, 2026-11-02. A section's table (in SeoulPlan, or
built in memory by its constructor, as SeoulTowers derives the facade) holds any of the keys below. Every index is
1-based into the same table set's list; 0 means none. Coordinates are plan studs (x east, y north), z above the street
(SeoulPlan.Root.z adds GROUND_Z). Angles are degrees: yaw is Kit.yaw's convention (CCW from plan +x), then pitch
(about the part's local plan-y axis, signed as "The exact transform" says), then roll (about its local x).

- `Models` {name, parent, stream, attrs, tags, pivotAttr, pivot}: parent a Models index (0 = the section's model);
  stream "atomic" | "persistent" | "default"; attrs a map name -> string/number/bool; tags a list; pivotAttr an
  attribute name ("" none) set to the CFrame pivot {x, y, z, yaw, pitch, roll}. A model is a chunk: at most about
  1,000 parts; the builder yields after each model's parts.
- `Parts` {shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model}: shape "box" | "wedge" |
  "cyl" (axis along local x) | "ball"; sizes in the part's own axes (sx local x, sy local plan-y, sz vertical before
  tilt); finish "P:<Kit.Palette entry>", "F:<Context.Finish entry>" or "K:<Kit table>.<entry>"
  (Kit[table].Finish[entry], e.g. "K:SeoulTowers.TowerWhite"); meta a `Meta` index; flags letters: "d" decor (no
  collide, no touch), "s" structural (Kit.structural, locked; nothing else is locked), "n" no shadow, "S" a Seat; model
  a Models index (0 = the section's model).
- `Meta` {sourceId, group, component, placement}: the attributes SourceObjectId, SemanticGroup, ComponentType,
  PlacementGroup (SeoulNames). House-added objects: sourceId "house.<archive group>.<role>.<nnn>".
- `PartNames` {part, name}; `PartTags` {part, tag}; `PartAttrs` {part, name, value}.
- `Lights` {part, class, face, range, angle, brightness, colour, shadows, enabled}: class "spot" | "surface" |
  "point", or "kit:<Kit.Light kind>" (Kit.light's values, with the face; Enabled and Shadows still as the row
says, other fields ignored); colour a finish key.
- `Attachments` {part, name, ox, oy, oz} (local studs); `Beams` {part0, att0, part1, att1, width0, width1, emission,
  segments, faceCamera, enabled, colour} (LightInfluence 0, parented to part0), as Club's head beams and lasers.
- `Gates` {model, hx, hy, hz, width, cx, cy, openYaw, carrier, sound}: a working swing door or gate through the
  house's Walls (the leaf rows are emitted CLOSED at their absolute yaw; the builder calls Walls.park(leaf, hx, hy,
  openYaw) then Walls.swing(leaf, hx, hy, Root.z + hz, width, openYaw, centre {cx, cy}, carrier part, sound));
  openYaw is relative to closed; carrier a Parts index (the prompt, its attachment and the AudioEmitter go there);
  sound a Kit.Sound.Doors key (Flush, Bookcase). Any player opens it by its ProximityPrompt; leaves unlocked.
- `Emitters` {part, kind, enabled}: kind "haze", a ParticleEmitter shaped as ECLIPSE's haze (the builder reads Kit's
  values); built with Enabled as given (false for the show's).
- `Signs` {part, face, text, font, colour, style}: a SurfaceGui with one TextLabel on that face, Kit.Display's spacing
  (one row, margin and padding, nothing at an edge; Kit.fitLine), LabelFont; style "plate" (default) or "exit"
  (Circulation.exitSign's look). Bilingual signs are two rows on two parts.
- `Interiors` {part, entry}: Kit.interior zones (the part decor and transparent).
- `TabletPlaces` {part, place, key, name, tablet} (Kit.tabletPlace) and `TabletSeats` {list, seat, name}
  (Kit.tabletSeat), as Moonlight's bars.
- To come: a lift kind once b3's fields arrive through d2.

Section-level keys the core reads: `Lowest` (lowest built z, for the FALL_Z line), `PlateOpenings` {x0, y0, x1, y1,
name} (the district plate's cuts), and an optional `client(ctx, tables)` in the section module (SeoulShowPlan).

## The exact transform (one composition, Luau and Python alike)
A row's part: `Size = Vector3.new(sx, sz, sy)` (local X = the row's sx, local Y = sz vertical, local Z = sy) and
`CFrame = CFrame.new(Kit.world(cx, cy, Root.z + cz)) * Kit.yaw(yaw) * CFrame.Angles(0, 0, math.rad(pitch))
* CFrame.Angles(math.rad(roll), 0, 0)`. Kit.world maps plan (x, y, z) to world (x, z, -y), so local +Z is the part's
plan -y side before yaw. Pitch is a rotation about local Z: positive lifts the local +X end. Roll is a rotation about
local X: positive tips local +Y toward local +Z. A "cyl" is Roblox's cylinder (its axis local X, length sx, diameter
min(sy, sz)); a "ball" uses sx as its diameter. A "wedge" is a WedgePart: its full-height rectangular face at local
+Z (plan local -y), the slope falling to the bottom edge at local -Z (plan local +y).

## Python side (seoul_rows.py, the core's)
`ctx.rows()` gives a writer (`seoul_rows.RowWriter`, alias `Rows`, which needs no ctx): `model(...)`, `meta(...)`
(de-duplicated), `box/wedge/cyl/ball(...)` returning the row index (finish and model keyword-only and required),
`member(ax, ay, az, bx, by, bz, w, h, *, shape="box", finish, meta=0, flags="", model)` (a part from plan point a to b:
length |b - a| along local +X, w across, h up, yaw and pitch from a -> b by the transform above, roll 0; a plumb member
yaw 0, pitch +-90; a zero length raises ValueError), `parts_in(model)` (the parts written into that Models index
itself, the chunk the builder yields after),
`name/tag/attr/light/attach/beam/gate/emitter/sign/interior(...)`, `tablet_place(...)` and `tablet_seat(...)` (`attach`
and `tablet_place` return the index a beam or seat names), and `tables()` for the section's dict (only the non-empty
keys). Every method raises ValueError on an index that names no row yet, a non-positive or non-finite size, a finish
that isn't a finish key or a flag outside "dsnS". The key, column, shape, flag, stream, finish-prefix and kind names are
the module's constants (`KEY_*`, `COLUMNS`, `SHAPE_*`, `FLAG_*`, `STREAM_*`, `FINISH_*`). `corners(row)` (or
`RowWriter.corners(index)`) returns a box's or wedge's plan-space corners (8 or 6 points) by the same composition (a
cyl's or ball's are its bounding box's 8), so a section checks overlaps, coplanar faces and joints against what the
builder makes; `bounds(rows)` (or `RowWriter.bounds()`) is the plan box over every part, a cyl or ball by its bounding
box. The suite: `python3 studio/context/tests/seoul_rows_test.py`.
