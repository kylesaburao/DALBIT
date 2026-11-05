# Brief 44: the stadium's lasers, overhead lamps and haze

Area: the club show as the stadium venue (한마당 CONVERGENCE, `hanmadang`) runs it: `studio/club` (the head and laser
clients, SeoulRoom, VenueRigSession), the venue's Kit values (Kit.ShowVenues' stadium entry, its `Beams` table), and
`docs/builders/b6-club.md` (the area file). Builder: this session's b2, offline (no test place); a Play run goes into
TestPlace2 when b1 isn't using it, through the director. ECLIPSE's fixtures stay as they are (brief 42 answer 140).

The user (2026-11-04): "laser beams in stadium should be brighter and thicker. overhead lamps in stadium should reach
the ground, rather than end halfway up. They should also shine at a wider angle, and appear as 3d codes [cones] rather
than a flat 2d plane."

## Today (the director's read, main efc03ccc)

- The stadium's `Beams` table: HeadRange = Kit.Light.ClubHead.Range (60), HeadTiltMax 120, LaserRange =
  Kit.Detail.LASER_MAX_REACH (ECLIPSE's). ClubHead is a SpotLight, Angle 20. The head beams are single Beams with
  FaceCamera on (Build/Club.luau draws ECLIPSE's that way), so they read as flat strips; the rings hang far higher
  than 60 studs over the floor (brief 43 keeps them at their heights), so the beams end about halfway down.
- Lasers: Kit.Detail.LASER_WIDTH 0.05 times the show's LaserWidth 1.5.
- A Roblox SpotLight's Range stops at 60 studs, so the real light can't reach the floor from the rings.

## The user's answers (2026-11-04)

1. **The stadium's lasers: 5x thicker, at full brightness** (the user; the rec was 3x): five times today's stadium
   laser width, at the brightest a beam can be (LightEmission and Brightness at their top). Stadium only.
2. **The overhead lamps' cones reach the floor** (the user's request): each head's visible cone runs from the head to
   where its axis meets the floor (or whatever it hits first), at any tilt, however high the rings hang.
3. **The cones open at 35 degrees** (the rec; today 20, ECLIPSE's): the SpotLight's Angle and the drawn cone's angle
   match.
4. **Each cone is a ring of beams** (the rec): about 6 Beams spaced round the cone's surface, FaceCamera off, so it
   reads as a round cone from the side and from below. It keeps today's colour, level and motion behaviour.
5. **A soft glow patch on the floor where each cone lands, moving with it** (the user; the rec was cones only),
   because the SpotLight can't reach the floor. Built from parts and built-in materials (or a light at the patch),
   sized from the cone's angle and length, following the head's colour and level.

6. **Haze in the stadium: light always, thick during sets** (the user, 2026-11-04: "Also add in fog in the stadium";
   Lighting's fog is frozen and global, so this is haze in the bowl, ECLIPSE-style; the rec): a thin haze always hangs
   in the bowl, thickening while a DJ set plays. Client-side through the stadium's room (SeoulRoom has no haze zones
   today), with its levels named in the venue's Kit values; ECLIPSE's haze unchanged.
7. **The new rings' heads** (brief 43 answers 13 and 14, b1): three more rings at about 115, 140 and 165 studs out
   carry heads like today's rings. b2 wires them into the stadium's show (manifest, ring zones, the cones and patches
   of answers 2 to 5); agree the head ids and mount data with b1. The rings are three times as thick (brief 43 answer
   15), so the heads hang lower by that.

## Items

1. Answers 1 to 5 as per-venue values (the stadium's `Beams` table and Kit.Detail entries it names), so ECLIPSE's
   values and look don't change. Every new value is named in Kit; nothing hard-coded.
2. The cones and patches are client-side, as the heads are (VenueRigSession on each client); nothing new replicates
   per frame.
3. Checks: the club suite (rave.sh) with no new failures; the code-quality gate with no count rising (new files start
   at 0). One Play run in TestPlace2 (a new `playtest` subagent) with the stadium's show on: the cones reach the floor
   at rest and at full tilt, the patches follow, the lasers draw at the new width. Ask the director for the TestPlace2
   window.
4. Delivery: merge to main (live in MOONLIGHT through Rojo; no rebuild, since the Build doesn't read these values). If a
   piece needs the DalbitSeoul rows (for example, a patch built into the plan), send it to b1 for brief 43's rebuild
   instead, through the director.
5. Rules: never change HttpEnabled; never load code over HTTP. Code quality and the gate as `docs/ops/rules.md` (no
   working around the gate). Don't delete or rename files under Rojo-mapped paths. No captures or look rounds.
