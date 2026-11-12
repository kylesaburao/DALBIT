//! A change: one part added, removed, moved, turned or reflagged, with its two sides and how they differ.

use geom::{Aabb3, Vec3};

use crate::part::Shape;
use crate::placed::Placed;

/// What happened to a part. The order is the report's and the CSV's.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum ChangeKind {
    /// In A, with no match in B.
    Removed,
    /// In B, with no match in A.
    Added,
    /// Matched, its centre moved more than [`MOVE_TOL`](crate::MOVE_TOL).
    Moved,
    /// Matched, its centre within [`MOVE_TOL`](crate::MOVE_TOL) but the solid shifted more than that (turned in place).
    Turned,
    /// Matched, its flags differ (flags are not a match key). Reported beside, not instead of, a move or turn of the
    /// same part: a part both moved and reflagged is one `Moved` (or `Turned`) change and one `Reflagged` change, so it
    /// counts once under each.
    Reflagged,
}

impl ChangeKind {
    /// The kind's name in the report and the CSV.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Removed => "removed",
            Self::Added => "added",
            Self::Moved => "moved",
            Self::Turned => "turned",
            Self::Reflagged => "reflagged",
        }
    }
}

/// One side's part in a change.
#[derive(Clone, Debug, PartialEq)]
pub struct PartRef {
    /// Its index in its plan's parts (a joined part's earliest piece).
    pub index: usize,
    /// The parts it spans (1 unless joined).
    pub pieces: usize,
    /// Its centre.
    pub centre: Vec3,
    /// Its size `(sx, sy, sz)`.
    pub size: Vec3,
    /// Its bounding box.
    pub aabb: Aabb3,
}

/// One part added, removed, moved, turned or reflagged.
#[derive(Clone, Debug, PartialEq)]
pub struct Change {
    /// What happened.
    pub kind: ChangeKind,
    /// The element.
    pub element: String,
    /// The shape.
    pub shape: Shape,
    /// The finish.
    pub finish: String,
    /// The part in A (none when added).
    pub a: Option<PartRef>,
    /// The part in B (none when removed).
    pub b: Option<PartRef>,
    /// How far the centre moved, studs (0 unless matched).
    pub distance: f64,
    /// How far the solid moved as a whole (the Hausdorff distance of its characteristic points), studs.
    pub shape_shift: f64,
    /// The turn between the two, degrees, over the shape's symmetries.
    pub rotation: f64,
    /// The largest size-key difference, studs.
    pub size_change: f64,
    /// The region group it is in, by index in [`Options::regions`](crate::Options::regions).
    pub region: Option<usize>,
    /// The flags in A and in B (set only on a [`ChangeKind::Reflagged`] change).
    pub flags: Option<[String; 2]>,
    /// The cases it is in, by index in [`Options::cases`](crate::Options::cases).
    pub cases: Vec<usize>,
}

/// A change's sides: one part of A, one of B, or a matched pair.
#[derive(Clone, Copy, Debug)]
pub(crate) enum Sides<'p> {
    /// A part of A with no match.
    Removed(&'p Placed),
    /// A part of B with no match.
    Added(&'p Placed),
    /// A matched pair, A's then B's.
    Matched(&'p Placed, &'p Placed),
}

impl Change {
    /// A change from its sides; its region and cases are set later.
    pub(crate) fn new(kind: ChangeKind, element: &str, finish: &str, sides: Sides<'_>) -> Self {
        let reference = |p: &Placed| PartRef {
            index: p.source,
            pieces: p.pieces,
            centre: p.centre,
            size: p.size,
            aabb: p.aabb,
        };
        let (x, y, measures) = match sides {
            Sides::Removed(p) => (Some(p), None, [0.0; 4]),
            Sides::Added(q) => (None, Some(q), [0.0; 4]),
            Sides::Matched(p, q) => (
                Some(p),
                Some(q),
                [
                    p.centre.distance(q.centre),
                    p.shape_shift(q),
                    p.rotation_change(q),
                    p.size_change(q),
                ],
            ),
        };
        let [distance, shape_shift, rotation, size_change] = measures;
        let shape = match sides {
            Sides::Removed(p) | Sides::Added(p) | Sides::Matched(p, _) => p.shape,
        };
        Self {
            kind,
            element: element.to_owned(),
            shape,
            finish: finish.to_owned(),
            a: x.map(reference),
            b: y.map(reference),
            distance,
            shape_shift,
            rotation,
            size_change,
            region: None,
            flags: None,
            cases: Vec::new(),
        }
    }
}

/// How many changes of each kind.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Counts {
    /// Parts removed.
    pub removed: usize,
    /// Parts added.
    pub added: usize,
    /// Parts moved.
    pub moved: usize,
    /// Parts turned in place.
    pub turned: usize,
    /// Parts whose flags changed (a moved part may also be here).
    pub reflagged: usize,
}

impl Counts {
    /// The counts of `changes`.
    pub fn of<'c>(changes: impl IntoIterator<Item = &'c Change>) -> Self {
        let mut out = Self::default();
        for c in changes {
            out.add(c.kind);
        }
        out
    }

    /// Counts one more change of `kind`.
    pub fn add(&mut self, kind: ChangeKind) {
        match kind {
            ChangeKind::Removed => self.removed += 1,
            ChangeKind::Added => self.added += 1,
            ChangeKind::Moved => self.moved += 1,
            ChangeKind::Turned => self.turned += 1,
            ChangeKind::Reflagged => self.reflagged += 1,
        }
    }

    /// Every change counted.
    #[must_use]
    pub fn total(&self) -> usize {
        self.removed + self.added + self.moved + self.turned + self.reflagged
    }

    /// The sum of two counts.
    #[must_use]
    pub fn plus(self, o: Self) -> Self {
        Self {
            removed: self.removed + o.removed,
            added: self.added + o.added,
            moved: self.moved + o.moved,
            turned: self.turned + o.turned,
            reflagged: self.reflagged + o.reflagged,
        }
    }
}

impl Change {
    /// How far the part moved for ranking the worst: its centre's move or its solid's shift, whichever is more.
    #[must_use]
    pub fn reach(&self) -> f64 {
        self.distance.max(self.shape_shift)
    }
}
