# b6-cones: the stadium's overhead-lamp cones (brief 46 item 66)

Area: how the stadium's heads draw their beams, so they read with ECLIPSE's concrete shape and contrast. The user:
"I want them to have the same concrete shape and contrast as ECLIPSE"; "To me, Eclipse reads as a 3d cone despite it
being 2d"; of the first stadium version, "looked bugged out like flat 2d triangles". The test is how it reads to the eye:
a 3D cone or a flat triangle, judged by viewing captures, never by a playtest's pass.

## Files
Owned for this item: `studio/club/client/StadiumCones.luau`, `ConeShape.luau`, the cone values in
`Kit.ShowVenues.hanmadang.Beams`, tests `studio/club/tests/show/cone_shape.luau` and the cone part of
`stadium_render_heads.luau`. Shared: `StadiumHeads` (b2's item 63 cap works on the same level), `RigStadium` and `RigSession`
(b4's renderer merge), `Kit.ShowVenues.hanmadang.Haze` (changing it is the user's question). ECLIPSE doesn't change.

## State
Worktree `<session scratchpad>/b6/wt`, branch `b6-cones`. No code changed. Options go to the director with captures, and
the user chooses before any code is written. Play is slotted through the director.

## What's known (read and measured, not yet seen)
ECLIPSE's method: two camera-facing Beams per lens. Core 0.9 to 3.26 wide, Glow 1.62 to 5.86 with smoke on it, both Brightness
4, each fading to fully clear at its far end, about 6.7 long and ending above heads.

The first stadium version had ECLIPSE's parts without the method: flat transparency, so a hard far edge; a fixed 60-stud
end in mid-air, 22 to 40 wide; no smoke; Brightness 1. That is the likely cause of the flat triangles, still to be seen in a
capture.

Today's six ribbons add about a ninth of ECLIPSE's light at the lens (a calculation), with no falloff along the length.

## Thinning long shafts from below
ECLIPSE's own notes say long shafts read as flat panels from below. A camera-facing quad keeps its full width while its
length foreshortens as the view nears its axis, and ECLIPSE answers by capping the width and dimming with length. The
stadium's shafts are about 14 times longer and reach eye level, so its cap alone would leave a beam too faint to reach the
floor. Candidates, in the order to try:
1. The fade itself: the wide end near the viewer is the clear end, so looking up a beam shows a narrow bright end at the
   lens. The `fade10-up` capture shows whether this is enough.
2. A view-dependent fade: seen from the side, a curve held stronger down the length so the beam reaches the floor; as the
   view nears the axis (about 25 to 8 degrees) it turns into the plain fade with a narrower far end. Pure maths for
   `ConeShape`, written in level steps as the transparency is today. The `viewthin-up` capture tests it.
3. ECLIPSE's cap as is: width stops growing past a length and the level falls with length. It's the last resort, as it
   works against brief 44's floor reach.

## Open items
- Fixes not chosen until the captures are seen. Lowering the bowl's haze stays the user's question, with a capture before
  and after.
- Probe and brief for the one Play: `<session scratchpad>/b6/cone_probe.luau`, `playtest-brief.md`.
