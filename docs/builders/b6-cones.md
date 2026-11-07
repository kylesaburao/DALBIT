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
Worktree `<session scratchpad>/b6/wt`, branch `b6-cones`. Live on main at 45ff29f5: each head draws ECLIPSE's two fading camera-facing
beams with the raycast, floor stop and pool kept. Values are in `Kit.ShowVenues.hanmadang.Beams`: rest core T 0.72, peak core T 0.35,
fade power 2, width cap 60 studs, close-beam dimming from 60 to 20 studs. A flash stops at peak (item 73): cones take no Brightness
boost; other fixtures keep theirs. ECLIPSE unchanged (`ECLIPSE PROOFS SAME`, `GOLDEN SAME` at 4005552e).

## Open items
- The user's acceptance of the look. Only then remove `ConeBeams`, `ConeShape.ribbons`, `chord`, `apothem` and `ribbonLength`; `ConeBeams` is the corner count for the floor stop today, and the last three have no runtime reader.
- Item 73 is delivered but unproven: no capture has caught a white flash above 0.6 of peak on it. One white-out was captured before it (`final-live-burst.jpg`, local and gitignored; a soft white blob over the stage with white cones) and its source was never isolated: sustained peak level alone doesn't make it. b3's second pass takes one capture if it comes up. If the blob returns, switch Bloom off and then the strobes at a real burst, one at a time.
- Close-beam edges stay faint: the user chose to leave them.
- Contrast against ECLIPSE is partly the room: the bowl's backdrop was bright in some runs and dark in others. Lowering the bowl's haze is still the user's question, with a capture before and after.

## Play notes
Bursts over 0.6 of peak can last only about 0.07 s a beat, too short for a call and a capture. Seek with `ReplicatedStorage.SoundSync` attribute `Seek_Hanmadang` from the Server. Setting `Track_Hanmadang` doesn't change the track; `Playlists.staff` is the entry point for a pick. The stadium's `ShowScene` is read from the rig model's attribute. `screen_capture` ignores its camera arguments in Play: pin with a render-step bind. Hide lasers by unparenting their Lens Beams, and stay in the bowl until they're restored.
