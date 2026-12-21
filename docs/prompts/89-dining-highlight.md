# Brief 89 — Replace the full-table dining highlight

## Prompt for the next director session

$moonlight-director Start MOONLIGHT brief 89. Brief 88 is published. The grill-me interview is complete and the user confirmed the design below. Proceed with implementation and focused verification without repeating the interview. Preserve unrelated work.

Original request — “remove full table highlight during dining experience”.

At every dining table, including round tables, replace the faint whole-table outline with a small, thin, steady brass ring on the tabletop at the player's aim point. Apply this while seated or standing, holding food or a drink and aiming at the player's own table. The ring follows the aim point. Hide it whenever a placement preview is visible or those conditions stop being true.

Keep the bright placement spot, placement preview and individual item highlights. Preserve targeting, placement, eating, drinking, permissions and all other gameplay. Keep the cue local to the player. Never change HttpEnabled or load code over HTTP.

## Confirmed interview

1. Replace the whole-table outline? “Yes, but replace it with a smaller cue”
2. Scope? “All dining tables, including round tables, both seated and standing”
3. Bright placement spot and preview? “Keep both, along with individual item highlights”
4. Cue design? “A thin, subtle brass ring on the tabletop at the aim point”
5. Visibility? “Only while aiming at your table where no placement preview is showing”
6. Final confirmation — “At every dining table, seated or standing, replace the full outline with a small, steady brass ring that follows your aim on your own tabletop while holding food or a drink. Hide it when a placement preview appears or you aim away. Keep the bright placement spot, preview, individual highlights and all gameplay unchanged.”
   Answer — “Confirmed, generate the prompt”

## Investigation and verification

Brief 37 decisions 73 and 141 describe the earlier whole-table glow. This brief supersedes that part only. Start in `studio/services/ReplicatedStorage/DalbitFood/`. Trace `HandTools.luau` functions `tools.hover` and `top` through `HandScene.luau`, `HandOutline.luau` and the placement preview. Check both the tabletop part and the Spots folder fallback. Preserve the shared helpers used for individual targets.

Verify the ring follows the aim point on rectangular and round tables, seated and standing. Move from bare tabletop to a valid placement preview and back. Confirm the ring disappears when aiming away, targeting another table or putting the item away. Check that no table-wide outline or stale ring remains and that normal dining actions still work. Report the changed files, focused checks and any unverified behavior.
