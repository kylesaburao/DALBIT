//! The painting's tiles as rectangles of one colour (the plan's section 6 item 9): each [`BLOCK`]-tile square block is
//! covered greedily, so no rectangle crosses a block's edge and every tile lies in exactly one rectangle of its own
//! colour. The seams are strips of their own over the tiles, so the rectangles run across them. Each block is covered
//! twice, runs along plan x grown along y and runs along y grown along x, and keeps the cover with fewer rectangles
//! (along x on a tie). A cut-out is its palette colour, the paper, as the study paints it ([`Tile::palette_index`]).

#[cfg(doc)]
use crate::study::ceiling::Tile;
use crate::study::ceiling::{CeilingGrid, N};

/// The blocks along each side of the painting: each block is one element.
pub const BLOCKS: usize = 4;
/// A block's side in tiles.
pub const BLOCK: usize = N / BLOCKS;

/// One rectangle of tiles in plan tiles (`x` along the study's `u`, `y` along its `v`), its ends exclusive, and the
/// palette index every tile in it is painted with.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct CeilRect {
    /// The first plan x.
    pub x0: usize,
    /// The first plan y.
    pub y0: usize,
    /// One past the last plan x.
    pub x1: usize,
    /// One past the last plan y.
    pub y1: usize,
    /// The palette index ([`CeilingGrid::palette`]).
    pub colour: usize,
}

impl CeilRect {
    /// The block it lies in: its column along plan x and its row along plan y.
    pub fn block(&self) -> (usize, usize) {
        (self.x0 / BLOCK, self.y0 / BLOCK)
    }
}

/// The grid's side in tiles (its row count; the grid is square).
pub fn side(grid: &CeilingGrid) -> usize {
    grid.rows.len()
}

/// The palette index the study paints the tile at plan (`x`, `y`) with: `rows[0]` is plan y = side - 1.
pub fn colour_at(grid: &CeilingGrid, x: usize, y: usize) -> usize {
    grid.rows[side(grid) - 1 - y][x].palette_index()
}

/// Every rectangle, block by block (block rows along plan y, then columns along plan x).
pub fn rectangles(grid: &CeilingGrid) -> Vec<CeilRect> {
    let n = side(grid);
    let mut out = Vec::new();
    for py in (0..n).step_by(BLOCK) {
        for px in (0..n).step_by(BLOCK) {
            let p = Block {
                grid,
                x0: px,
                y0: py,
                x1: (px + BLOCK).min(n),
                y1: (py + BLOCK).min(n),
            };
            let (along_x, along_y) = (p.cover(false), p.cover(true));
            out.extend(if along_y.len() < along_x.len() {
                along_y
            } else {
                along_x
            });
        }
    }
    out
}

/// One block, from (`x0`, `y0`) to (`x1`, `y1`), exclusive.
struct Block<'a> {
    grid: &'a CeilingGrid,
    x0: usize,
    y0: usize,
    x1: usize,
    y1: usize,
}

impl Block<'_> {
    /// The block covered greedily: from each uncovered tile in turn (plan y, then x, ascending; with `swap`, x then
    /// y), a run of its colour along x (with `swap`, along y), grown across while the whole next run matches.
    fn cover(&self, swap: bool) -> Vec<CeilRect> {
        // (a, b): the run's axis and the axis it grows along, as plan (x, y) with `swap` exchanging them.
        let xy = |a: usize, b: usize| if swap { (b, a) } else { (a, b) };
        let (a0, b0) = xy(self.x0, self.y0);
        let (a1, b1) = xy(self.x1, self.y1);
        let w = a1 - a0;
        let mut covered = vec![false; w * (b1 - b0)];
        let at = |a: usize, b: usize| (b - b0) * w + (a - a0);
        let colour_ab = |a: usize, b: usize| {
            let (x, y) = xy(a, b);
            colour_at(self.grid, x, y)
        };
        let mut out = Vec::new();
        for b in b0..b1 {
            for a in a0..a1 {
                if covered[at(a, b)] {
                    continue;
                }
                let colour = colour_ab(a, b);
                let open = |ca: usize, cb: usize, covered: &[bool]| !covered[at(ca, cb)] && colour_ab(ca, cb) == colour;
                let mut ae = a + 1;
                while ae < a1 && open(ae, b, &covered) {
                    ae += 1;
                }
                let mut be = b + 1;
                while be < b1 && (a..ae).all(|ca| open(ca, be, &covered)) {
                    be += 1;
                }
                for cb in b..be {
                    for ca in a..ae {
                        covered[at(ca, cb)] = true;
                    }
                }
                let ((x0, y0), (x1, y1)) = (xy(a, b), xy(ae, be));
                out.push(CeilRect { x0, y0, x1, y1, colour });
            }
        }
        out
    }
}
