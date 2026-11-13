# The held Python Site page (Stage A)

`seoul_plan_site.luau.txt` is `studio/context/SeoulPlanSite.luau` at commit `5f404cdc9` (the towerfix2
regeneration, the last Python write of the Site page), byte for byte: `git hash-object` on it gives blob `a2e8e1316`,
the one `git ls-tree 5f404cdc9 studio/context/` lists for the page. Its name is neutral, so that no tool takes it for a
live page.

It is the Python's output, held:

- **Stage A's oracle**: `seoul_site::oracle::PageOracle::load` and `oracle::stage_a_section` read it, so the parity
  tests (`tests/page.rs`, `tests/fills_s*.rs`, `tests/diff.rs`, `tests/support/page_classes.rs` and the rest) compare
  against the Python page, never the Rust page `site_plan --write` puts in `studio/context`.
- **The held inputs**: the Site run's `page.Site` source item (`site.district_block.main`, ruling R3) reads it
  (`oracle::stage_a_texts`), so a run never reads the page it wrote.

Made from the repo root with:

    git show 5f404cdc9:studio/context/SeoulPlanSite.luau > tools/rs/seoul-site/tests/fixtures/stage_a/seoul_plan_site.luau.txt
