# The unmoved Below pages

The five Below pages at commit `7637f6d50` (b5r-64-shaft: NEEDLE's service lift moved, GUST's not), byte for byte:
each file's blob id is the commit's. They carry their own names, so that no tool takes them for live pages; the tests
copy each to its page name under a scratch repo (`tests/unmoved/mod.rs`, `FILES`):

| Fixture | Page at `7637f6d50` |
|---|---|
| `below_0.luau.txt` | `studio/context/SeoulPlanBelow.luau` |
| `below_1.luau.txt` | `studio/context/SeoulPlanBelow1.luau` |
| `below_2.luau.txt` | `studio/context/SeoulPlanBelow2.luau` |
| `below_3.luau.txt` | `studio/context/SeoulPlanBelow3.luau` |
| `below_4.luau.txt` | `studio/context/SeoulPlanBelow4.luau` |

The GUST-oracle tests (`tests/place.rs`, `tests/passage.rs`, `tests/replace.rs`) read them whole: the node runs over
every tower, and the tests compare every row, every corridor and the pages' bytes.

Made from the repo root with, for each row:

    git show 7637f6d50:<page> > tools/rs/seoul-below/tests/fixtures/unmoved/<fixture>

`git hash-object` on each fixture gives the blob id `git ls-tree 7637f6d50 studio/context/` lists for its page.
