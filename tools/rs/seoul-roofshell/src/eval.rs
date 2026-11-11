//! [`ShellEval`]: the Shell's queries as methods on seoul-core's [`ShellData`] (`seoul_roof_geom.Shell`'s API).

use geom::{Vec2, Vec3};
use seoul_core::facts::shell::{ArrivalFace, ShellData};

use crate::creases::{self, CreaseNear};
use crate::error::Result;
use crate::lines::{self, Side, SpringPoints};
use crate::outline::{self, Sector};
use crate::surface;

/// The Shell's evaluator over its data.
pub trait ShellEval {
    /// S at a plan point.
    fn height(&self, p: Vec2) -> Result<f64>;
    /// The plan point on S.
    fn point(&self, p: Vec2) -> Result<Vec3>;
    /// S's gradient by central differences.
    fn gradient(&self, p: Vec2) -> Result<Vec2>;
    /// S's unit normal.
    fn normal(&self, p: Vec2) -> Result<Vec3>;
    /// (normal, tangent, binormal) with the tangent the plan direction `along` lifted onto S.
    fn frame(&self, p: Vec2, along: Vec2) -> Result<(Vec3, Vec3, Vec3)>;
    /// Where a bearing lies on the outline.
    fn sector(&self, theta: f64) -> Result<Sector>;
    /// R at a bearing.
    fn edge_radius(&self, theta: f64) -> Result<f64>;
    /// Z at a bearing.
    fn edge_height(&self, theta: f64) -> Result<f64>;
    /// Whether a plan point lies within the outline.
    fn inside(&self, p: Vec2) -> Result<bool>;
    /// A plan point's wrapped bearing about the root.
    fn bearing(&self, p: Vec2) -> f64;
    /// The plan outline, CCW, `per_mouth` steps per mouth.
    fn outline(&self, per_mouth: usize) -> Result<Vec<Vec2>>;
    /// Tower i's edge chain from its clockwise end (J where a return lands).
    fn tower_edge(&self, i: usize) -> Result<Vec<Vec2>>;
    /// Where tower i's spine meets its tower edge.
    fn spine_foot(&self, i: usize) -> Result<Vec2>;
    /// n + 1 points on S from tower i's spine foot to the root.
    fn spine(&self, i: usize, n: usize) -> Result<Vec<Vec3>>;
    /// n + 1 points of mouth k on its edge (x, y, Z).
    fn mouth(&self, k: usize, n: usize) -> Result<Vec<Vec3>>;
    /// Mouth k's middle on its edge.
    fn mouth_crown(&self, k: usize) -> Result<Vec3>;
    /// The direction the mouth leaves tower i's edge by on a side.
    fn mouth_dir(&self, i: usize, side: Side) -> Result<Vec2>;
    /// Each tower edge's two ends, then each return's E.
    fn mouth_springs(&self) -> Result<Vec<Vec2>>;
    /// A plan point's distance from the nearest mouth spring.
    fn spring_distance(&self, p: Vec2) -> Result<f64>;
    /// Tower i's springs on its face.
    fn spring_points(&self, i: usize) -> Result<SpringPoints>;
    /// [E, J] of mouth k's return.
    fn return_edge(&self, k: usize) -> Option<[Vec2; 2]>;
    /// The arrival face mouth k's return is cut to.
    fn return_face(&self, k: usize) -> Option<ArrivalFace>;
    /// (J, the inner end) of mouth k's return cut, `width` wide.
    fn return_cut(&self, k: usize, width: f64) -> Result<(Vec2, Vec2)>;
    /// The creases by distance from a plan point.
    fn creases_near(&self, p: Vec2) -> Vec<CreaseNear>;
}

impl ShellEval for ShellData {
    fn height(&self, p: Vec2) -> Result<f64> {
        surface::height(self, p)
    }
    fn point(&self, p: Vec2) -> Result<Vec3> {
        surface::point(self, p)
    }
    fn gradient(&self, p: Vec2) -> Result<Vec2> {
        surface::gradient(self, p)
    }
    fn normal(&self, p: Vec2) -> Result<Vec3> {
        surface::normal(self, p)
    }
    fn frame(&self, p: Vec2, along: Vec2) -> Result<(Vec3, Vec3, Vec3)> {
        surface::frame(self, p, along)
    }
    fn sector(&self, theta: f64) -> Result<Sector> {
        outline::sector(self, theta)
    }
    fn edge_radius(&self, theta: f64) -> Result<f64> {
        outline::edge_radius(self, theta)
    }
    fn edge_height(&self, theta: f64) -> Result<f64> {
        outline::edge_height(self, theta)
    }
    fn inside(&self, p: Vec2) -> Result<bool> {
        lines::inside(self, p)
    }
    fn bearing(&self, p: Vec2) -> f64 {
        outline::bearing(self, p)
    }
    fn outline(&self, per_mouth: usize) -> Result<Vec<Vec2>> {
        lines::outline(self, per_mouth)
    }
    fn tower_edge(&self, i: usize) -> Result<Vec<Vec2>> {
        Ok(outline::edge(self, i)?.chain.clone())
    }
    fn spine_foot(&self, i: usize) -> Result<Vec2> {
        lines::spine_foot(self, i)
    }
    fn spine(&self, i: usize, n: usize) -> Result<Vec<Vec3>> {
        lines::spine(self, i, n)
    }
    fn mouth(&self, k: usize, n: usize) -> Result<Vec<Vec3>> {
        lines::mouth(self, k, n)
    }
    fn mouth_crown(&self, k: usize) -> Result<Vec3> {
        lines::mouth_crown(self, k)
    }
    fn mouth_dir(&self, i: usize, side: Side) -> Result<Vec2> {
        lines::mouth_dir(self, i, side)
    }
    fn mouth_springs(&self) -> Result<Vec<Vec2>> {
        lines::mouth_springs(self)
    }
    fn spring_distance(&self, p: Vec2) -> Result<f64> {
        lines::spring_distance(self, p)
    }
    fn spring_points(&self, i: usize) -> Result<SpringPoints> {
        lines::spring_points(self, i)
    }
    fn return_edge(&self, k: usize) -> Option<[Vec2; 2]> {
        lines::return_edge(self, k)
    }
    fn return_face(&self, k: usize) -> Option<ArrivalFace> {
        lines::return_face(self, k)
    }
    fn return_cut(&self, k: usize, width: f64) -> Result<(Vec2, Vec2)> {
        lines::return_cut(self, k, width)
    }
    fn creases_near(&self, p: Vec2) -> Vec<CreaseNear> {
        creases::creases_near(self, p)
    }
}
