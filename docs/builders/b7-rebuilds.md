# b7: rebuild only what changed (brief 47)

Area: how a built change reaches MOONLIGHT. Brief `docs/prompts/47-partial-rebuilds.md`; evidence
`docs/reviews/2026-11-06-partial-rebuilds.md`.

## Decisions the user can overrule

- **`Snapshot.line` landed on main outside a MOONLIGHT turn.** `studio/build` normally merges at a turn. It is one additive
  export of the existing private `lineOf`; no constructor reads it, so a rebuild can't be affected, which is the reason the
  rule exists. The director approved it, 2026-11-06. `take`, `rows`, `diff` and the `.sums` format don't change.
- **`Kit.STRUCTURAL` travels with Locked in the patch route,** because `Kit.structural` writes both. The attribute differing
  with no Locked flip still refuses, as does any other attribute. The director approved it, 2026-11-06.

## Report corrections

The report's Production rows counted encoded PartAttrs cells, so 247 unchanged LED parts showed as changed. Decoded, rig is
2,289 removed and 929 added, and second is 43 and 58. Its cross-check is unaffected.
- Item 57's rebuild (brief 46, main 911c47de, 2026-11-06, plan version 78a322841ac1): Stadium, Roof and Towers; Below and the Building not. Roof 139 GardenUplight and Towers 51 GardenBollard `DayNight` tags. Detail in `docs/builders/s3.md`.
