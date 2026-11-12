//! The form's queries (`studio/context/seoul_towerkit_form.py` `Block.shape_at`/`outline_at`, `Form.top`, `bottom`,
//! `blocks_at`, `shapes_at`, `outlines_at`) over seoul-core's [`Block`], and [`Form`], the blocks a law builds (the
//! placed form's `blocks`, or the form about the origin `place` moves).

use geom::Vec2;
use seoul_core::facts::form::{Block, Shape};

/// `Block`'s queries.
pub trait BlockQuery {
    /// `shape_at(z)`.
    fn shape_at(&self, z: f64) -> Shape;
    /// `outline_at(z)`.
    fn outline_at(&self, z: f64) -> Vec<Vec2>;
}

impl BlockQuery for Block {
    /// `shape_at(z)`: each vertex linear in z between bottom and top, z clamped to the block.
    fn shape_at(&self, z: f64) -> Shape {
        let t = if self.z1 <= self.z0 {
            0.0
        } else {
            py_min(1.0, py_max(0.0, (z - self.z0) / (self.z1 - self.z0)))
        };
        let points = self
            .bottom
            .points
            .iter()
            .zip(&self.top.points)
            .map(|(a, b)| Vec2::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t))
            .collect();
        Shape {
            points,
            kinds: self.bottom.kinds.clone(),
        }
    }

    /// `outline_at(z)`: [`BlockQuery::shape_at`]'s points.
    fn outline_at(&self, z: f64) -> Vec<Vec2> {
        self.shape_at(z).points
    }
}

/// Python's `max(a, b)` on floats: `b` only when it is greater (the first of equals).
fn py_max(a: f64, b: f64) -> f64 {
    if b > a { b } else { a }
}

/// Python's `min(a, b)` on floats: `b` only when it is less (the first of equals).
fn py_min(a: f64, b: f64) -> f64 {
    if b < a { b } else { a }
}

/// A tower's blocks about a centre (`Form`): stacked (GUST's turns), side by side (SKY GATE's legs), or with a gap between.
#[derive(Clone, Debug, PartialEq)]
pub struct Form {
    /// The blocks, in the tower module's order.
    pub blocks: Vec<Block>,
}

impl Form {
    /// `top`: the highest `z1` (None for a form with no blocks, where Python's `max` raises).
    #[must_use]
    pub fn top(&self) -> Option<f64> {
        self.blocks.iter().map(|b| b.z1).reduce(py_max)
    }

    /// `bottom`: the lowest `z0` (None for a form with no blocks).
    #[must_use]
    pub fn bottom(&self) -> Option<f64> {
        self.blocks.iter().map(|b| b.z0).reduce(py_min)
    }

    /// `blocks_at(z)`: the indices of the blocks covering z (`z0 <= z < z1`; the form's top belongs to the blocks
    /// ending there).
    #[must_use]
    pub fn blocks_at(&self, z: f64) -> Vec<usize> {
        let top = self.top();
        self.blocks
            .iter()
            .enumerate()
            .filter(|(_, b)| (b.z0 <= z && z < b.z1) || (z == b.z1 && Some(b.z1) == top))
            .map(|(i, _)| i)
            .collect()
    }

    /// `shapes_at(z)`: one shape per block covering z, in block order.
    #[must_use]
    pub fn shapes_at(&self, z: f64) -> Vec<Shape> {
        self.blocks_at(z)
            .into_iter()
            .map(|i| self.blocks[i].shape_at(z))
            .collect()
    }

    /// `outlines_at(z)`: [`Form::shapes_at`]'s points.
    #[must_use]
    pub fn outlines_at(&self, z: f64) -> Vec<Vec<Vec2>> {
        self.shapes_at(z).into_iter().map(|s| s.points).collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use seoul_core::facts::form::FaceKind;

    fn square(h: f64) -> Shape {
        Shape {
            points: vec![Vec2::new(-h, -h), Vec2::new(h, -h), Vec2::new(h, h), Vec2::new(-h, h)],
            kinds: vec![FaceKind::Main; 4],
        }
    }

    #[test]
    fn a_frustum_and_the_top_rule() {
        let form = Form {
            blocks: vec![
                Block {
                    bottom: square(2.0),
                    top: square(1.0),
                    z0: 0.0,
                    z1: 10.0,
                },
                Block {
                    bottom: square(1.0),
                    top: square(1.0),
                    z0: 10.0,
                    z1: 20.0,
                },
            ],
        };
        assert_eq!(form.blocks_at(10.0), vec![1]);
        assert_eq!(form.blocks_at(20.0), vec![1]);
        assert!(form.blocks_at(25.0).is_empty());
        assert_eq!(form.outlines_at(5.0)[0][0], Vec2::new(-1.5, -1.5));
        assert_eq!(form.blocks[0].outline_at(-5.0)[0], Vec2::new(-2.0, -2.0));
        assert_eq!((form.bottom(), form.top()), (Some(0.0), Some(20.0)));
    }
}
