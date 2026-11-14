# Item 64 design (Fable design pass for sky-car; answers in brief 69 item 72)

All positions are arithmetic from the recipe primitives, not yet built or seen. Verify each against the recipes before building.

## Frames
Recipe (x, y, z) -> Root (z, y + 6.2, -x). End A (CruiseA, bench A) is Root -Z; end B is Root +Z. Positions given for
end A; end B mirrors (negate Root Z and the tilt's sign). L is Root -X, R is Root +X, as the pods.
Existing on each tip (Root Y), kept untouched: belt line 6.66-6.74 (full width); running light 5.82-5.92 (about +-2.3);
sensor pane 5.08-5.42 (+-0.9); sill line 4.25-4.32; cruise nozzle centre 4.25, dia 0.94, reaching 12.99 out.

## Plate (one at each end; only the pilot's tail end lit)
At the foot of the dome spine at each tip, just above the belt line, reclined 30 degrees. Trim: no collision, not in
SkyCarNames.Hull, welded to Root like body pieces.
| Name | Finish | Size w x h x t | Centre (Root, end A) | Notes |
| PlateA.Bezel | Brass, Metal | 2.80 x 1.20 x 0.06 | (0, 7.305, -13.074) | face normal (0, 0.5, -0.866); bottom edge Y 6.80 |
| PlateA.Face | Lacquer, SmoothPlastic | 2.70 x 1.10 x 0.04 | (0, 7.32, -13.10) | same tilt, 0.02 proud; carries the SurfaceGui |
| PlateA.Plinth | Lacquer, SmoothPlastic | union | | fills the wedge between the plate back and the dome |
Plinth recipe (recipe frame): Block add [1.0, 1.20, 2.80] at (12.615, 0.84, 0) rot [0, 0, 30]; Ball negate
[21.04, 6.64, 11.04] at (3, 0, 0) (the spine's own outer ball); Block negate [30, 8, 16] at (0, -3.44, 0). It must
never cut the spine or glass.
Screen PlateA.Gui: SurfaceGui on the Face's outward side, PixelsPerStud 4 * Kit.Detail.WORDMARK_PPS (as
Kit.Lifts.Button), 540 x 220 px, LightInfluence 0. Spacing as Kit.Lifts.Display (margin 3 units, pad 2, section gap 2;
Kit.Display.Unit). Two stacked one-line sections:
- Upper PlateA.Word: section 76 px, line 60 px; the Kit.SkyCar.Pilot.Plates word (VIP or STAFF), Kit.Display.TextBrass,
  LabelFont Medium.
- Lower PlateA.Pilot: section 112 px, line 96 px; the owner's DisplayName in its own case, Kit.Display.Led, sized by
  Kit.fitLine so long names shrink.
12 + 76 + 8 + 112 + 12 = 220. No divider, no middle dot. Fleet car: both Guis disabled (black panel in a brass rim).

## Lamp pairs (each end)
Flanking the sensor pane on its centre line: running light above, then lamp, pane, lamp. Centres (end A): Root
(+-1.75, 5.25, out); each spans lateral 1.36-2.14 and Y 4.86-5.64. Recipe Cylinders, axis along the car (like
CruiseA.Nozzle, .Line, .Glow).
| Name (R; L mirrors) | Finish | Length x dia | Centre out (-Z) | Role |
| LampAR.Housing | Lacquer, SmoothPlastic | 0.60 x 0.74 | 12.75 | barrel |
| LampAR.Bezel | Brass, Metal | 0.05 x 0.78 | 13.035 | lip ring |
| LampAR.Tail | LaserRed, Neon | 0.06 x 0.60 | 13.04 | red disc; PointLight |
| LampAR.Head | LedWhite, Neon | 0.06 x 0.60 | 13.06 | white disc in front; SpotLight on its outward face |
No runtime colour writes: clients fade Head and Tail by level through SkyCarMotion's existing Fade (transparency plus
light brightness). Level 0 on both: the black barrel with its brass lip.
New Kit values (suggest Kit.SkyCar.Lamps; existing light colours): Head SpotLight Kit.LightColorLed, Angle 45, Range 60
(engine max), Brightness 4, Shadows on; Tail PointLight Kit.LightColorRed, Brightness 0.6, Range 6, no shadows;
HeadLevel 1, TailLevel 0.4; the swap cross-fades over Kit.SkyCar.GlowTime. LaserRed's second lit use makes the Kit
comment on SignalGlow (~line 11697, "the signal red's one lit use outside ECLIPSE") stale: update it.

## Names and runtime
SkyCarRecipes is byte-locked to the accepted JSON, so the additions go in a second list (suggest
studio/build/SkyCarAdditions.luau), same recipe frame and record shape, built by Build/SkyCar after the recipes through
the same element builder, Fingerprint and cache.
SkyCarNames.Part additions: Plates = { PlateA, PlateB } each { name, Plinth, Bezel, Face, Gui, Word, Pilot };
Lamps = { LampAL, LampAR, LampBL, LampBR } each { name, Housing, Bezel, Head, Tail }. Lights found by class, as Fade.
Template: every part, both SurfaceGuis with their labels (empty text, disabled), lights at level-1 brightness.
Runtime: flown.lead follows travel, not the bench, so it can't drive the swap. A server attribute in
SkyCarPilotNames.Attr (suggest Tail): the thrusterEnd value of the pilot's bench end (seats 1-3 -> +1, end A; 4-6 ->
-1, end B). A pilot on SeatA2 faces end B: headlights at B, tail lamps and the lit plate at A. The server writes Tail
when the pilot sits (SkyCarPilotBoard), default -1 at spawn or adoption. Clients (SkyCarMotion, targets from a pure
SkyCarPose function) set lamp levels, each Gui's Enabled, Word from the existing Plate attribute, Pilot from the
existing Owner attribute's DisplayName.
Added per car: 22 parts (2 unions, 20 plain), 2 SurfaceGuis, 4 TextLabels, 4 SpotLights, 4 PointLights.

## Corrections from the template implementer's geometry check (session dir2, not yet built)
1. Lamp housing: the nose shell is about 0.3-0.35 thick at the lamps, so a flat-backed housing (back x 12.45) pokes about
   0.19 into the cabin hollow (its surface at 12.64 there). Make each Housing a union: the cylinder cut by the cabin
   hollow's own ball (BellyShell's tool-add Ball [20.4, 10, 10.4] at (+-3, 0, 0)), with a longer barrel (about 0.9 long,
   centred at 12.6).
2. Lamp bezel: as drawn it is a solid disc in front of the housing, so a dark lamp reads as a brass coin. Make it a ring
   union, 0.78 outside and 0.62 inside, with the 0.6 discs in the hole (it sinks up to 0.027 into the nose, hidden).
3. Plate: checks out. The bezel's lower back edge sits up to 0.015 inside the spine at z 0 (hidden). The plinth front
   meets the bezel back exactly (13.048, 1.09); it clears the belt line (plinth cut 0.56, belt top 0.54, bezel bottom
   0.57) and stands about 0.35 off the glass at the plate's edges.
4. End B: build with rot [0, 180, 30] for the plate and [0, 180, 0] for the lamps, not by negating, so every part faces
   out on its Right side and the plate text isn't mirrored.
5. Item 36's landing light (planned, recipe frame): the belly's underside is flat at recipe y -4.7 (Root Y 1.5).
   Housing lacquer cylinder [0.12, 1.0, 1.0] at (0, -4.74, 0) rot [0, 0, -90]; Bezel brass ring union, 1.08 outside,
   0.82 inside, at y -4.80; Lens Neon disc [0.06, 0.8, 0.8] in Palette Glow at y -4.81; a SpotLight on its Right side
   (down), Kit.LightColor, about Brightness 2, Range 16, Angle 75; CanQuery off. About 4.4 from the nearest leg pad.
6. Names (proposed): SkyCarNames.Part.Plates[i] { name, Plinth, Bezel, Face, Gui, WordRow, Word, PilotRow, Pilot }, i
   matching Cruise[i]; Lamps { LampAL, LampAR, LampBL, LampBR } each { name, Housing, Bezel, Head, Tail, End }; Landing
   { name, Housing, Bezel, Lens }. Every light, constraint and frame named so template names stay unique (the harness
   checks). Kit.SkyCar.Lamps, .Landing, .Plate (Pps = Kit.Lifts.Button.pps; Margin and Pad from Kit.Lifts.Display; Gap 2
   units; lines 15 and 24 units). Update the SignalGlow comment and the Kit comment near line 18546 listing what
   Build/SkyCar reads. The additions file goes in studio/build/tests/sky_car.luau's sources list; its harness asserts 109
   stamped elements today.
7. SkyCarModel: the trim is one optional set (none present: no problem; any present: every piece checked), so main can
   reach MOONLIGHT before the rebuild.
8. Open for sky-car to decide: how a fleet car looks dark. (a, the implementer's pick, matches item 72) Head, Tail and
   Lens built at Transparency 1 with an attribute holding the lit transparency, lights at level-1 Brightness with
   Enabled false, the runtime fading from the attribute and enabling above level 0; or (b) built opaque like the Glows,
   dark only once the runtime sets level 0 (then the rebuild must not go live before the runtime). No part cap for the
   car was found in the repo; the per-clone count is reported, not capped.
