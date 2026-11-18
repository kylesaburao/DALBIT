# Seoul part rows (the shared section schema, v3)

The contract between every section generator (`seoul_<area>.py`) and the one Luau row builder,
`SeoulRows.build(sectionModel, tables, plan, kit, sources?)` (studio/context/SeoulRows.luau, `sources` the folder the
Scripts rows' scripts come from, ServerStorage.DalbitContext by default; which decodes and checks every row
through SeoulRowsRead first, so a bad set errors whole, naming SeoulRows, the key and the row, before anything is
built; it returns the counts { parts, lights, models }). Settled by s1 with s2 to s5, 2026-11-02. A section's table (in
SeoulPlan, or built in memory by its constructor, as SeoulTowers derives the facade) holds any of the keys below, in
the encoding "Encoding" gives (the fields below are the decoded ones). Every index is
1-based into the same table set's list; 0 means none. Coordinates are plan studs (x east, y north), z above the street
(SeoulPlan.Root.z adds GROUND_Z). Angles are degrees: yaw is Kit.yaw's convention (CCW from plan +x), then pitch
(about the part's local plan-y axis, signed as "The exact transform" says), then roll (about its local x).

- `Models` {name, parent, stream, attrs, tags, pivotAttr, pivot, levelOfDetail, worldPivot}: parent a Models index (0 =
  the section's model); stream "atomic" | "persistent" | "default" (and "nonatomic", Rust only); attrs a map name ->
  string/number/bool/CFrame/Color3; tags a list; pivotAttr an attribute name ("" none) set to the CFrame pivot
  {x, y, z, yaw, pitch, roll}; levelOfDetail a `ModelLevelOfDetail` item name or none; worldPivot a CFrame
  {x, y, z, yaw, pitch, roll} the builder sets as the model's `WorldPivot`, or none (Roblox's default; levelOfDetail
  and worldPivot are Rust only). A model is a chunk: at most about 1,000 parts. The builder yields once every
  `Root.chunk` writes, counted across models and passes (`SeoulRows.luau` header), not after each model.
- `Parts` {shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model}: shape "box" | "wedge" |
  "cyl" (axis along local x) | "ball"; sizes in the part's own axes (sx local x, sy local plan-y, sz vertical before
  tilt); finish "P:<Kit.Palette entry>", "F:<Context.Finish entry>" or "K:<Kit table>.<entry>"
  (Kit[table].Finish[entry], e.g. "K:SeoulTowers.TowerWhite"), any of them optionally ending in "@<signed integer>"
  (e.g. "P:Concrete@5", "P:Concrete@-5": the colour toned by Kit.tone(colour, step), the house's board-forming helper
  as Kit.bands steps it, the material unchanged); meta a `Meta` index; flags letters: "d" decor (no
  collide, no touch), "s" structural (Kit.structural, locked; nothing else is locked), "n" no shadow, "S" a Seat; model
  a Models index (0 = the section's model).
- `Meta` {sourceId, group, component, placement}: the attributes SourceObjectId, SemanticGroup, ComponentType,
  PlacementGroup (SeoulNames). House-added objects: sourceId "house.<archive group>.<role>.<nnn>".
- `PartNames` {part, name}; `PartTags` {part, tag}; `PartAttrs` {part, name, value}. An attribute's value (a Models
  row's or a part's) is a string, number, boolean, CFrame {x, y, z, yaw, pitch, roll} (composed as "The exact
  transform" composes a part, at Root.z) or Color3 {r, g, b} (0 to 255, `Color3.fromRGB`'s scale, as Kit's swatches
  give them).
- `Lights` {part, class, face, range, angle, brightness, colour, shadows, enabled}: class "spot" | "surface" |
  "point", or "kit:<Kit.Light kind>" (Kit.light's values with the row's face, Shadows from the Kit kind, Enabled as
  the row says, other fields ignored); a plain row's Shadows is the row's; colour a finish key.
- `Attachments` {part, name, ox, oy, oz} (local studs in the part's own plan axes: ox along sx, oy along sy, oz up,
  so the Attachment's Position is (ox, oz, -oy) as Size is (sx, sz, sy)); `Beams` {part0, att0, part1, att1, width0,
  width1, emission, segments, faceCamera, enabled, colour, transparency} (LightInfluence 0, parented to part0; att0 on
  part0 and att1 on part1; Color from the colour finish; transparency 0..1, required: use Kit.Detail's BEAM_T as Club's
  head beams do, or the beam's own value), as Club's head beams and lasers.
- `Gates` {model, hx, hy, hz, width, cx, cy, openYaw, carrier, sound}: a working swing door or gate through the
  house's Walls (the leaf rows are emitted CLOSED at their absolute yaw; the builder calls Walls.park(leaf, hx, hy,
  openYaw) then Walls.swing(leaf, hx, hy, Root.z + hz, width, openYaw, centre {cx, cy}, carrier part, sound));
  openYaw is relative to closed; carrier a Parts index (the prompt, its attachment and the AudioEmitter go there);
  sound a Kit.Sound.Doors key (Flush, Bookcase). Any player opens it by its ProximityPrompt; leaves unlocked.
- `Emitters` {part, kind, enabled}: kind "haze", a ParticleEmitter named "Haze" shaped as ECLIPSE's wash haze
  (Club.hazeBox: Kit.Detail's HAZE_* values, filling the part's box, its rate HAZE_WASH_DENSITY times the part's plan
  area, in LightColorUv); built with Enabled as given (false for the show's).
- `Signs` {part, face, text, font, colour, style}: a SurfaceGui (WORDMARK_PPS) with one TextLabel on that face (an
  Enum.NormalId name), fitted by Kit.fitLine (one row, its margin all round, nothing at an edge); font a Kit.Display
  key naming a font family ("LabelFont", at LabelFontWeight) or an Enum.Font name; style "plate" (default: the house
  sign's line, (face height - 2 SIGN_MARGIN) / SIGN_LEADING, lit as the wordmark) or "exit" (Circulation's exit sign:
  its line EXIT_SIGN_TEXT / EXIT_SIGN_H of the face height, self-lit). Bilingual signs are two rows on two parts.
- `Interiors` {part, entry}: Kit.interior zones (the part decor and transparent).
- `TabletPlaces` {part, place, key, name, tablet}, then optionally {ox, oy, oz, oyaw, opitch, oroll} (Rust only:
  `ElementWriter::tablet_place_at`; `SeoulNames.Rows.TabletPlaceTail`): Kit.tabletPlace on the part, at the part's own
  CFrame, or with the offset at that CFrame relative to the part, in the part's own plan axes (x along sx, y along sy,
  z up) and composed as a part is (`SeoulRowsRead.localFrame`), so a place can stand on a table's edge with the table
  as its parent; a row is 5 cells or 11. And `TabletSeats` {list, seat, name}
  (Kit.tabletSeat), as Moonlight's bars.
- `Scripts` {model, key} (Rust only: `ElementWriter::script(model, key)`): runtime scripts for a model, by an
  allowlisted source key. `SeoulNames.Scripts` is the one allowlist (seoul-core's `rows::names::SCRIPT_KEYS` mirrors its
  keys, and `tests/script_keys.rs` checks they agree): each key names the scripts, by name, to clone from
  ServerStorage.DalbitContext, in order, and optionally a Kit table whose values the model takes as attributes
  (`SeoulRowsRead.kitAttrs`: a number, string, boolean or Color3 as it is, an EnumItem
  by its Name, a list of strings joined by the table's ListSeparator). After the gates, the builder sets the
  attributes on the row's model, then parents a clone of each script into it, a Script clone enabled (the templates
  sit disabled), a ModuleScript clone as it is. A key outside the allowlist, or a script it names that isn't in the
  source folder, errors before anything is built; nothing outside the allowlist is ever cloned. The row names no part:
  the reader's split puts it with its model's element. Keys: `SkyGlow` (the Sky Garden ceiling's night glow: the
  SkyCeilingQueue module, Kit.SkyArt.QueueModule, then the SkyCeilingGlow script, with Kit.SkyArt's values; the glow
  reads the model's parent as the garden, whose GardenLights kinds it dims).
- To come: a lift kind once b3's fields arrive through d2.

Section-level keys the core reads: `Lowest` (lowest built z, for the FALL_Z line), `PlateOpenings` {x0, y0, x1, y1,
name} (the district plate's cuts), and an optional `client(ctx, tables)` in the section module (SeoulShowPlan).

## Encoding
Every row of every key is a flat list of numbers, so a generated SeoulPlan's literals type as `{ { number } }` under
luau-lsp (mixed string and number rows each gave a diagnostic). The writer's API is unchanged; only `tables()`' output
is encoded:
- every string cell is a 1-based index into the table set's one `Strings` list (each string once, in first-use order);
  0 is the empty string, allowed only where a string is optional (Models' pivotAttr, a 17-cell Models row's
  levelOfDetail, Parts' flags, Lights' face and a kit light's colour);
- every boolean is 0 or 1;
- a `Models` row is {name, parent, stream, pivotAttr, px, py, pz, pyaw, ppitch, proll} (the pivot zeros when
  pivotAttr is 0), then, only when the model sets one, levelOfDetail (a Strings index), then, only when the model
  sets a world pivot, {wx, wy, wz, wyaw, wpitch, wroll}: a row is 10 cells (neither), 11 (levelOfDetail) or 17
  (a world pivot, with levelOfDetail 0 when the model sets none); its attrs go to `ModelAttrs`
  {model, name, kind, value...} and its tags to `ModelTags` {model, tag};
- `PartAttrs` is {part, name, kind, value...}; kind 1 a number (value the number), 2 a string (value a Strings index), 3
  a boolean (value 0 or 1), each one value cell; kind 4 a CFrame (six value cells x, y, z, yaw, pitch, roll); kind 5 a
  Color3 (three value cells r, g, b, each a whole number 0 to 255). An attribute row's width follows its kind (4, 9 or
  6 cells); kinds 4 and 5 are Rust only (the Python pages never write them).
The column positions are seoul_rows.py's `COLUMNS` (`STRING_COLUMNS`, `OPTIONAL_STRING_COLUMNS`, `BOOL_COLUMNS`,
`ATTR_KIND_*`, `BOOL_*`, `NO_STRING`) and SeoulNames.Rows' `Columns` (`AttrKind`, `Bool`, `NoString`); the two must
match. The Rust-only codes (`ATTR_KIND_CFRAME` 4, `ATTR_KIND_COLOR3` 5, the world pivot's columns) are
`seoul_core::rows::names`'; SeoulNames.Rows and `SeoulRowsRead.luau` mirror them when the Luau reader reads them.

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
yaw 0, pitch +-90; a zero length raises ValueError), `parts_in(model)` (the parts written into that Models index itself,
the chunk the builder yields after), `name/tag/attr/light/attach/beam/gate/emitter/sign/interior(...)`,
`tablet_place(...)` and `tablet_seat(...)` (`attach` and `tablet_place` return the index a beam or seat names),
`tables()` for the section's encoded dict (only the non-empty keys, and `Strings`), and `decoded()` for the rows as
written. A section's checks get the encoded tables: `seoul_rows.reader(tables)` decodes them, with `count()`, `part(i)`
(shape, finish and flags as strings), `corners(i)`, `bounds()`, `meta(i)`, `model(i)` (its attrs and tags reassembled)
and `decoded()`, and raises ValueError on a cell it can't decode. Every method raises ValueError on an index that names
no row yet, a non-positive or non-finite size, a finish that isn't a finish key (with an optional "@<signed integer>"
tone) or a flag outside "dsnS". The key, column, shape, flag, stream, finish-prefix and kind names are the module's
constants (`KEY_*`, `COLUMNS`, `SHAPE_*`, `FLAG_*`, `STREAM_*`, `FINISH_*`). The show's: `ATTR_SHOW_DOMAIN` and
`ATTR_SHOW_SAMPLE` (a lit strip's PartAttrs names, mirrors of SeoulNames.Attr, which the suite checks) and `VENUE_ID`
(the stadium's venue id, data: the suite checks it is a `Kit.ShowVenues` key once Kit has that table, and prints an
INFO line until then). The show rig's and fixture runs' tag and attribute names are VenueNames' alone (d2's ruling) and
have no Python copy: a section's plan carries only each run's id and the venue id, and its Luau constructor marks the
rig and runs through `SeoulShow.of(kit)`: on built instances `run(target, runId, venueId)` and `rig(model, venueId)`,
or on the encoded set before `SeoulRows.build` `rows(tables)`'s `partRun(part, runId, venueId)`,
`modelRun(model, runId, venueId)` and `modelRig(model, venueId)` (PartTags/PartAttrs or ModelTags/ModelAttrs rows). `corners(row)` (or
`RowWriter.corners(index)`) returns a box's or wedge's plan-space corners (8 or 6 points) by the same composition (a
cyl's or ball's are its bounding box's 8), so a section checks overlaps, coplanar faces and joints against what the
builder makes; `bounds(rows)` (or `RowWriter.bounds()`) is the plan box over every part, a cyl or ball by its bounding
box. The suite: `python3 studio/context/tests/seoul_rows_test.py`.
