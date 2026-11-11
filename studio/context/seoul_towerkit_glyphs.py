#!/usr/bin/env python3
"""The shared tower kit's seal glyphs (brief 60 item 10; docs/detail-notes/60-towers/kit.md "Pieces" 11): each
tower's name in square seal-script Hangul (the 전서체 of a dojang), as stroke rectangles in a unit square. Pure
Python 3: no writer.

Units: the unit square, x right and y up, 0..1 each way, as the face reads from in front (a sign, not the mirrored
stamp); the seal (seoul_towerkit_seal) scales it inside its margin.

The drawing
- Each name is drawn on one square grid of equal modules (ART: rows top to bottom, INK a stroke's module, BLANK an
  empty one). A stroke is one module wide and strokes turn at right angles. Every syllable of a name is drawn on the
  same module, so its strokes have one width.
- The spacing reads in three steps, each at least a stroke: a letter's own gaps and counters (the inside of ㅁ, ㅇ, ㄹ,
  ㅎ's tick over its bar) at least one module; two jamo of a syllable two modules apart; two syllables three apart.
  So no two jamo touch and no letter runs into the next.
- Each syllable sits on a jamo grid with its jamo in their standard places. A consonant with ㅏ (바, 하): the
  consonant on the left, ㅏ a full-height stem on the right with its tick pointing right at mid-height. A consonant,
  a horizontal vowel and a final (늘: ㄴ over ㅡ over ㄹ; 문: ㅁ over ㅜ over ㄴ): three bands top to bottom, the vowel
  the widest so it reads apart from the consonants' bars. A consonant with ㅏ and a final (람): ㄹ left of ㅏ in the
  top band, ㅁ the bottom band.
- The jamo: ㅂ two stems, a middle bar and a bottom bar; ㅎ a short top tick, a bar and a square ring; ㅁ and ㅇ square
  rings; ㄴ a stem turning into a bottom bar; ㄹ an S of three bars (top bar, right drop, middle bar, left drop,
  bottom bar).
- The layout reads left to right and top to bottom, as the face reads from in front: 바람 and 바늘 as two tall
  columns, 바 on the left; 하늘문 as 하늘 across the top (하 left, 늘 right) and 문 centred below.
- strokes() cuts a name's modules into bars: repeatedly the longest straight run of modules not yet taken (ties by
  the top row, then the left column, then across before down), so a crossing or a turn becomes bars that abut and
  never overlap.

API
    NAME_GUST, NAME_NEEDLE, NAME_SKYGATE: the name keys (the towers' keys, seoul_towerkit_values.TOWER_*).
    HANGUL: {name key: the name in Hangul} (바람, 바늘, 하늘문, from seoul_towers_values.TOWERS).
    INK, BLANK: ART's two characters.
    ART: {name key: its grid, a tuple of equal-length rows, top first, as many rows as columns}.
    GLYPHS: {name key: tuple of Rect2 strokes}, cut from ART at import.
    SYLLABLES: {name key: tuple of (syllable, Rect2 box)}, one per syllable of HANGUL in reading order, each box the
        unit-square region that syllable's strokes lie in.
    modules(name_key) -> int: the name's grid side in modules (a stroke is 1 / modules of the unit square).
    strokes(name_key) -> list[Rect2]: that name's strokes. ValueError on an unknown key.

The suite: python3 studio/context/tests/seoul_towerkit_glyphs_test.py
"""
from __future__ import annotations

import sys
from pathlib import Path
from types import MappingProxyType
from typing import Mapping, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

NAME_GUST = V.TOWER_GUST
NAME_NEEDLE = V.TOWER_NEEDLE
NAME_SKYGATE = V.TOWER_SKYGATE
HANGUL: Mapping[str, str] = MappingProxyType({k: V.HANGUL[k] for k in (NAME_GUST, NAME_NEEDLE, NAME_SKYGATE)})

INK = "#"
BLANK = "."

Grid = Tuple[str, ...]
Run = Tuple[int, int, int, int]   # (row, column, rows, columns) in modules, row 0 the top

# 바람: 바 (ㅂ, ㅏ) the left column; 람 (ㄹ beside ㅏ over ㅁ) the right
_GUST: Grid = (
    "#..#..#.....####..#..",
    "#..#..#........#..#..",
    "#..#..#........#..#..",
    "#..#..#........#..#..",
    "#..#..#.....####..###",
    "#..#..#.....#.....#..",
    "#..#..#.....#.....#..",
    "#..#..#.....#.....#..",
    "#..#..#.....####..#..",
    "#..#..#..............",
    "####..###............",
    "#..#..#..............",
    "#..#..#.....#########",
    "#..#..#.....#.......#",
    "#..#..#.....#.......#",
    "#..#..#.....#.......#",
    "#..#..#.....#.......#",
    "#..#..#.....#.......#",
    "#..#..#.....#.......#",
    "#..#..#.....#.......#",
    "####..#.....#########",
)
# 바늘: 바 the left column; 늘 (ㄴ over ㅡ over ㄹ) the right
_NEEDLE: Grid = (
    "#..#..#......#.......",
    "#..#..#......#.......",
    "#..#..#......#.......",
    "#..#..#......#.......",
    "#..#..#......#.......",
    "#..#..#......#######.",
    "#..#..#..............",
    "#..#..#..............",
    "#..#..#.....#########",
    "#..#..#..............",
    "####..###............",
    "#..#..#..............",
    "#..#..#......#######.",
    "#..#..#............#.",
    "#..#..#............#.",
    "#..#..#............#.",
    "#..#..#......#######.",
    "#..#..#......#.......",
    "#..#..#......#.......",
    "#..#..#......#.......",
    "####..#......#######.",
)
# 하늘문: 하 (ㅎ, ㅏ) top left, 늘 top right, 문 (ㅁ over ㅜ over ㄴ) centred below
_SKYGATE: Grid = (
    "....##......#......#...........",
    "............#......#...........",
    "##########..#......###########.",
    "............#..................",
    "............#..................",
    "##########..#.....#############",
    "#........#..#..................",
    "#........#..###................",
    "#........#..#......###########.",
    "#........#..#................#.",
    "#........#..#................#.",
    "#........#..#......###########.",
    "#........#..#......#...........",
    "#........#..#......#...........",
    "##########..#......###########.",
    "...............................",
    "...............................",
    "...............................",
    ".........#############.........",
    ".........#...........#.........",
    ".........#...........#.........",
    ".........#...........#.........",
    ".........#############.........",
    "...............................",
    "...............................",
    "........###############........",
    "...............#...............",
    "...............#...............",
    ".........#.....................",
    ".........#.....................",
    ".........#############.........",
)

ART: Mapping[str, Grid] = MappingProxyType({NAME_GUST: _GUST, NAME_NEEDLE: _NEEDLE, NAME_SKYGATE: _SKYGATE})

# Each name's syllable boxes as runs on its grid, in reading order (HANGUL's order)
_SYLLABLE_RUNS: Mapping[str, Tuple[Run, ...]] = MappingProxyType({
    NAME_GUST: ((0, 0, 21, 9), (0, 12, 21, 9)),
    NAME_NEEDLE: ((0, 0, 21, 9), (0, 12, 21, 9)),
    NAME_SKYGATE: ((0, 0, 15, 15), (0, 18, 15, 13), (18, 8, 13, 15)),
})


def _check_grid(name_key: str, grid: Grid) -> None:
    """A grid is square, of INK and BLANK only."""
    side = len(grid)
    if side == 0 or any(len(row) != side for row in grid):
        raise ValueError("seoul_towerkit_glyphs: %s's grid is not square" % (HANGUL[name_key],))
    if any(ch not in (INK, BLANK) for row in grid for ch in row):
        raise ValueError("seoul_towerkit_glyphs: %s's grid holds a character other than %r or %r" % (
            HANGUL[name_key], INK, BLANK))


def _run_length(free: set[tuple[int, int]], r: int, c: int, dr: int, dc: int) -> int:
    """How many free modules run from (r, c) in the direction (dr, dc)."""
    n = 0
    while (r + n * dr, c + n * dc) in free:
        n += 1
    return n


def _cut(grid: Grid) -> list[Run]:
    """The grid's INK modules as bars, longest first (module docstring)."""
    free = {(r, c) for r, row in enumerate(grid) for c, ch in enumerate(row) if ch == INK}
    runs: list[Run] = []
    while len(free) > 0:
        best: Optional[tuple[int, int, int, int]] = None   # (-length, row, column, across 0 / down 1)
        for r, c in free:
            for down in (0, 1):
                key = (-_run_length(free, r, c, down, 1 - down), r, c, down)
                if best is None or key < best:
                    best = key
        if best is None:
            raise ValueError("seoul_towerkit_glyphs: no run found among %d free modules" % (len(free),))
        length, r, c, down = -best[0], best[1], best[2], best[3]
        runs.append((r, c, length, 1) if down == 1 else (r, c, 1, length))
        for k in range(length):
            free.discard((r + k * down, c + k * (1 - down)))
    return runs


def _rect(side: int, run: Run) -> F.Rect2:
    """A run on a grid of `side` modules as a unit-square rectangle, y up."""
    r, c, rows, cols = run
    return (c / side, (side - r - rows) / side, (c + cols) / side, (side - r) / side)


def _syllables(name_key: str) -> Tuple[Tuple[str, F.Rect2], ...]:
    """The name's syllables with their boxes, in reading order."""
    runs = _SYLLABLE_RUNS[name_key]
    if len(runs) != len(HANGUL[name_key]):
        raise ValueError("seoul_towerkit_glyphs: %s has %d syllable boxes for %d syllables" % (
            HANGUL[name_key], len(runs), len(HANGUL[name_key])))
    side = len(ART[name_key])
    return tuple((syl, _rect(side, run)) for syl, run in zip(HANGUL[name_key], runs))


for _key, _grid in ART.items():
    _check_grid(_key, _grid)
GLYPHS: Mapping[str, Tuple[F.Rect2, ...]] = MappingProxyType(
    {k: tuple(_rect(len(g), run) for run in _cut(g)) for k, g in ART.items()})
SYLLABLES: Mapping[str, Tuple[Tuple[str, F.Rect2], ...]] = MappingProxyType({k: _syllables(k) for k in ART})


def _known(name_key: str) -> None:
    if name_key not in GLYPHS:
        raise ValueError("seoul_towerkit_glyphs: unknown name key %r" % (name_key,))


def modules(name_key: str) -> int:
    """The name's grid side in modules (module docstring)."""
    _known(name_key)
    return len(ART[name_key])


def strokes(name_key: str) -> list[F.Rect2]:
    """The name's strokes in the unit square (module docstring)."""
    _known(name_key)
    return list(GLYPHS[name_key])
