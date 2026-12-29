# Brief 91 round two · TestPlace2 Play

**C overall.** Rework W1 and B16 at player height. The four lift sheets show the intended destinations and clean separation from other controls.

I inspected 11 local JPEGs in `docs/91-captures/play2/` with file and Pillow, including enlarged details, against the gallery in `docs/narae-captures/`. All are 1862 × 1080. Revision 655e0ab3c and place are supplied attribution. I used git show and git grep for the active lift contract and the director's current brief for later owner clarifications. A matches or exceeds, B minor, C rework, D major, F unusable.

## Findings

1. **Medium — B16.** In aisle.jpg the floor by the avatar is nearly white and the illuminated vertical edges in the right bank blend with service fittings. The end grille and identifier survive, but the handle and small line below the number in rack/Service-aisle.png do not read here. Following an individual lead from the aisle is difficult. Preserve the dark case silhouette and separate the fittings from the light on the floor. The design asks for “dark Grate metal for cases” and “small luminous points for actual indicators” (docs/detail-notes/narae-data-centre-design.md:681–685).
2. **Medium — W1.** In w1.jpg the canopy reads as a nearly uniform amber plane above seats with little shadow beneath them. The cream cushions almost merge with the oak at the near edge. In hall/05 South outlook.png, dark slats, narrow luminous seams and shaded bases distinguish the furniture from the room. Bring back that separation and concentrate local light near the task area. “Soften the sound and light over the seats” and “Concentrate task light on the counter” (same design:320–321). Both views fall short of “surface contrast in the lounges and hall” (docs/prompts/91-data-centre.md:143–144).
3. **Low — Walk.** Parallel bars dominate walk.jpg and racks.jpg. At this grazing angle the transverse members nearly vanish, weakening the steel grid pattern of hall/16 Rack crossing.png. Keep the cross ties legible against the dark bars while retaining “clear views through the bars” (brief:81). Neither image establishes a solid obstruction.

## Per image

| JPEG | Grade | Evidence and direction |
|---|---|---|
| house.jpg | A | 151 highlighted, 152 나래 NARAE above it. Dark slats, brass framing and stone remain distinct. Keep the directory hierarchy. |
| arrival.jpg | A | Still at 151. The bright doorway edge distinguishes the arriving car from the closed neighbour without obscuring the directory. Preserve this cue. |
| desktop.jpg | A | 151 header and four separate full-width rows headed by 152 NARAE. OPEN and CLOSE are clear of the bottom edge. |
| phone.jpg | A | All four destinations and both door actions fit inside the inset panel. Right controls and emergency icon remain separate. |
| local-desktop.jpg | B | W header and W WALK / R RACKS only. Panel reads cleanly. The bright lower cab wall and face lose modelling near the brass rail. Soften local spill. |
| local-phone.jpg | A | Both shuttle destinations and paired door actions fit without crowding RUN or the emergency icon. Keep the short sheet. |
| local.jpg | B | N and W 보행로 WALK are distinct above the door. Open bars meet the sill. The call plate is discernible, but the bright room floor beyond weakens desk contrast versus hall/11 Approach.png. Retain darker desk edges. |
| racks.jpg | B | Elevated view. Pier grooves, tray runs and row ends remain distinguishable. Bright ceiling strips and near-white floor draw attention away from the fittings versus hall/16 Rack crossing.png. Reduce that competition. |
| walk.jpg | B | Rack and floor detail is visible between bars all the way across the foreground. Keep the openness and strengthen the cross ties visually. |
| w1.jpg | C | Green upholstery, crescent and pendant identify a lounge. Ceiling and bench lack the shading in the south outlook. See finding 2. The machine presents its side. |
| aisle.jpg | C | B16 and OPT are readable. The bright floor and service edges obscure detail compared with the aisle study. See finding 1. |

Brief 91:60–67 specifies “152 NARAE” and a “separate local lift down to the racks”. The later HUD redesign says “Share the travel slot” (docs/ui-spec/88/plan.md:71). LiftClient.client.luau:15 and studio/lifts/client/LiftTravel.luau:20–22,36–56,66–77 identify the active sheet with “OPEN” and “CLOSE”. The older panel 14 illustration is historical. I did not count its sample destinations or icon-only discs as requirements.

**Ungraded** — physical phone use, motion, called or loading states, door operation, return journey, actual arrival at 152, lower landing, stairs, collision, precise lighting time, performance, machine front, other lounges, full operations room and suspension, hidden connections and counts. The inset controls demonstrate layout only. No Studio session or independent revision capture.
