//! Each plant's parts in the study's frame (y up), before placement: Balls, Blocks and Cylinders, all Parts (rules.md
//! "Materials and geometry": no meshes).
//!
//! The study draws each blob as three.js's unit icosahedron (`IcosahedronGeometry(1, 0)`, html line 1462 at
//! b6a96f5a4) scaled by its semi-axes: its twelve vertices are the cyclic permutations of `(0, +-SHORT, +-LONG)`
//! ([`ico_short`], [`ico_long`]), so it reaches `LONG` of each semi-axis along each axis and stays inside the blob's
//! ellipsoid. Every mass below reaches at least as far as that icosahedron along the eight ground directions (the axes
//! and their diagonals), up, and up at 45 degrees over each, and stays within the blob's ellipsoid grown by its
//! kind's [`margin`].
//!
//! - **Lens** (a pine pad, a maple clump, a bamboo crown, an azalea): the Sky Garden's three stacked discs
//!   (`SkyGarden.pines`, `SkyGarden.shrubs`), a middle one `SHORT` of the height up and down, holding the icosahedron's
//!   six vertices at and near its waist, and a cap above and below from `SHORT` to `LONG` of the height, `SHORT` of
//!   the radius out, holding the top and bottom vertices. A pine pad's and an azalea's discs are Cylinders, as the Sky
//!   Garden builds them: the middle one the blob's full radius (the waist vertices lie on it), its rims overrunning the
//!   ellipsoid ([`margin`]); the caps' rims lie on it. A maple clump's and a bamboo crown's (the Sky Garden's leaf
//!   plates and leaf box) are Blocks square to the study's axes, the middle one `LONG` across each way, its corners
//!   overrunning further, which is what lets a square reach the icosahedron's diagonal vertices.
//! - **Tree** (a `tree()` blob, where the study draws no trunk): the plan's section 6 item 2, a trunk, two limbs and
//!   five canopy Balls: four lobes on the ground diagonals and a crown Ball, the largest that touches the canopy's top
//!   from inside (radius `a^2 / b`), all inside the ellipsoid (margin 0).
//! - **Rock**: the Sky Garden's rock block (`SkyGarden.shrubs`) as two Blocks square to the study's axes: a base from
//!   the ground (where the study's blob meets it) up to `SHORT` of the height, `LONG` across, and a cap from the centre
//!   up to `LONG` of the height, `SHORT` across. Its base's lower corners overrun the ellipsoid most ([`margin`]).
//! - **Umbrella**: the lens's middle disc and upper cap as the canopy, over two ribs from corner to corner, one under the
//!   other.
//!
//! A pine's pad and a maple's clump that lies off its trunk gets a branch from the trunk (the Sky Garden's pine branches
//! and maple twigs); one on the trunk needs none (as the Sky Garden's crown pad).

use geom::Vec3;
use seoul_core::rows::Shape;

use super::plants::{Mass, Plant, PlantKind, Trunk};
use crate::Result;
use crate::lower::LowerError;
use crate::lower::limits::EPS;

/// The study's `tree()` foot below the blob's centre, over its radius (`y + r * 0.8`, html line 285).
pub const TREE_FOOT: f64 = 0.8;
/// A rock blob's rise above its base, over its height (`r[2] + r[5] * 0.4`, html line 1236).
pub const ROCK_RISE: f64 = 0.4;
/// A rock blob's vertical semi-axis over its height (`r[5] * 0.6`, html line 1236).
pub const ROCK_TALL: f64 = 0.6;
/// The study's umbrella pole's section (`fbox(T, 'dark', f, tu, ty + 10.5, td, 0.6, 16, 0.6)`, html line 1064).
pub const UMBRELLA_POLE: f64 = 0.6;
/// A rib's section over the pole's (the builder's call, b6's L4: thinner than the pole, so a rib's faces never lie in
/// the pole's planes where they cross it).
pub const RIB_SHARE: f64 = 0.5;
/// A tree's lobe radius over its canopy's (the builder's call, b6's L4: a little over half, so the four lobes overlap
/// over the trunk and the crown reads as one canopy).
pub const TREE_LOBE: f64 = 0.6;
/// The Sky Garden maple's trunk radius, least and most (`MAPLE["trunk_r"]`, `studio/context/maple_plan.py`).
pub const MAPLE_TRUNK_R: [f64; 2] = [0.45, 0.65];
/// The Sky Garden maple's canopy reach (`MAPLE["canopy"]`, maple_plan.py): a `tree()` trunk's half width is the mean
/// trunk radius over it, times the canopy's radius.
pub const MAPLE_CANOPY: f64 = 7.0;
/// A limb's radius over its trunk's (`MAPLE["limb_r"]`, maple_plan.py).
pub const LIMB_SHARE: f64 = 0.6;
/// A twig's radius over its trunk's (`MAPLE["twig_r"]`, maple_plan.py), for a maple's twigs and a pine's branches
/// alike (the Sky Garden's pine branch, `PINE["branch_r"]` 0.3 on a 0.7 to 1.0 trunk, is close to it).
pub const TWIG_SHARE: f64 = 0.3;

/// A tree's spur lobe's radius over its canopy's (brief 64 item 31.3's richer trees): under the diagonal lobes', so
/// the spurs fill the canopy's sides between them without reaching past it.
pub const TREE_SPUR: f64 = 0.45;
/// A rock's skirt: how far its corners reach along the ground axes over the rock's narrower semi-axis, and its
/// height over the base's. The corners stand between the base's, inside the rock's [`margin`].
pub const ROCK_SKIRT: f64 = 1.05;
pub const ROCK_SKIRT_TALL: f64 = 0.5;
/// A rock's crest: its centre's offset along x and z, its half size across the ground, and its foot and top above
/// the blob's centre, each over the blob's semi-axis that way. It stands beside the cap, inside the [`margin`].
pub const ROCK_CREST_AT: [f64; 2] = [0.45, -0.2];
pub const ROCK_CREST_HALF: f64 = 0.3;
pub const ROCK_CREST_SPAN: [f64; 2] = [0.2, 0.7];
/// The least height of a rock's skirt and crest: over the lowering's thinnest part by enough that a face stepping
/// back by the coplanar set leaves it no thinner.
pub const ROCK_LEAST: f64 = 0.2;

/// The square root of two: a square's half diagonal over its half side.
const ROOT_TWO: f64 = std::f64::consts::SQRT_2;

/// What a part is to play and finish.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    /// The blob's own mass (foliage, a rock, an umbrella's canopy), inside its ellipsoid by the kind's [`margin`].
    Mass,
    /// A `tree()` blob's trunk, where the study draws none.
    Trunk,
    /// Wood joining a mass to its trunk: a tree's limbs, a pine's branches, a maple's twigs.
    Limb,
    /// An umbrella's rib.
    Rib,
}

/// One part in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Piece {
    /// Ball, block or cylinder (its axis along `u`).
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The local axes `u`, `v`, `w` (unit, square, `u x v = w`), as `crate::lower::solid::Solid`'s.
    pub axes: [Vec3; 3],
    /// The sizes along `u`, `v` and `w`.
    pub size: [f64; 3],
    /// Its role.
    pub role: Role,
    /// The blob it replaces (or joins).
    pub mass: Mass,
}

/// The longer coordinate of the study's unit icosahedron's vertices: `phi / sqrt(1 + phi^2)`, about 0.8507.
pub fn ico_long() -> f64 {
    let phi = (1.0 + 5f64.sqrt()) / 2.0;
    phi / (1.0 + phi * phi).sqrt()
}

/// The shorter coordinate: `1 / sqrt(1 + phi^2)`, about 0.5257.
pub fn ico_short() -> f64 {
    let phi = (1.0 + 5f64.sqrt()) / 2.0;
    1.0 / (1.0 + phi * phi).sqrt()
}

/// How far a kind's mass may reach past its blob's ellipsoid, as a share of the ellipsoid's own size (a point on the
/// grown ellipsoid has ellipsoidal radius `1 + margin`):
///
/// - a tree's Balls stay inside: 0;
/// - a pine pad's and an azalea's middle Cylinder has its rim at the full radius at `SHORT` of the height:
///   `sqrt(1 + SHORT^2) - 1`, about 0.131;
/// - a maple clump's, a bamboo crown's and an umbrella canopy's middle block has its corners `LONG` across both ground axes at `SHORT` of the
///   height: `sqrt(2 LONG^2 + SHORT^2) - 1`, about 0.313;
/// - a rock's base has its lower corners `LONG` across both ground axes on the ground, `ROCK_RISE / ROCK_TALL` of the
///   height below the centre: `sqrt(2 LONG^2 + (ROCK_RISE / ROCK_TALL)^2) - 1`, about 0.375.
pub fn margin(kind: PlantKind) -> f64 {
    let long = ico_long();
    let low = match kind {
        PlantKind::Tree => return 0.0,
        PlantKind::Pine | PlantKind::Azalea => return (1.0 + ico_short().powi(2)).sqrt() - 1.0,
        PlantKind::Rock => ROCK_RISE / ROCK_TALL,
        _ => ico_short(),
    };
    (2.0 * long * long + low * low).sqrt() - 1.0
}

/// The parts of one plant, in its blobs' order.
pub fn pieces(plant: &Plant) -> Result<Vec<Piece>> {
    let mut out = Vec::new();
    for mass in &plant.masses {
        match plant.kind {
            PlantKind::Tree => tree(&mut out, mass)?,
            PlantKind::Rock => rock(&mut out, mass),
            PlantKind::Umbrella => umbrella(&mut out, mass)?,
            PlantKind::Pine | PlantKind::Maple | PlantKind::Bamboo | PlantKind::Azalea => {
                let disc = if matches!(plant.kind, PlantKind::Pine | PlantKind::Azalea) {
                    Shape::Cyl
                } else {
                    Shape::Box
                };
                lens(&mut out, mass, true, disc)?;
                if let Some(trunk) = &plant.trunk {
                    branch(&mut out, mass, trunk);
                }
            }
        }
    }
    Ok(out)
}

/// A mass's radius across the ground; an error unless it is round there (the study draws every foliage and canopy
/// blob with equal x and z).
fn round(mass: &Mass) -> Result<f64> {
    let s = mass.semi;
    if (s.x - s.z).abs() > EPS {
        return Err(LowerError::Unmapped {
            tag: mass.tag,
            why: "a foliage or canopy blob that isn't round across the ground",
        }
        .into());
    }
    Ok(s.x)
}

/// A lens of `disc`s (Cylinders or Blocks): the middle disc and the cap above it, and with `under` the cap below.
fn lens(out: &mut Vec<Piece>, mass: &Mass, under: bool, disc: Shape) -> Result<()> {
    let (a, b, c) = (round(mass)?, mass.semi.y, mass.centre);
    let (long, short) = (ico_long(), ico_short());
    let mid = (long + short) / 2.0;
    let wide = if disc == Shape::Cyl { a } else { long * a };
    out.push(level(mass, disc, c, wide, 2.0 * short * b));
    let cap = |y: f64| level(mass, disc, c + Vec3::Y * y, short * a, (long - short) * b);
    out.push(cap(mid * b));
    if under {
        out.push(cap(-mid * b));
    }
    Ok(())
}

/// A level disc of the mass at `centre`, `tall` high: an upright Cylinder `reach` in radius (its axis, local `u`, up),
/// or a Block square to the study's axes reaching `reach` along each.
fn level(mass: &Mass, disc: Shape, centre: Vec3, reach: f64, tall: f64) -> Piece {
    if disc == Shape::Cyl {
        return Piece {
            shape: Shape::Cyl,
            centre,
            axes: [Vec3::Y, Vec3::X, Vec3::Y.cross(Vec3::X)],
            size: [tall, 2.0 * reach, 2.0 * reach],
            role: Role::Mass,
            mass: *mass,
        };
    }
    block(mass, Role::Mass, centre, Vec3::X, [2.0 * reach, tall, 2.0 * reach])
}

/// A level block at `centre` with its `u` axis across the ground along `u` and `v` up.
fn block(mass: &Mass, role: Role, centre: Vec3, u: Vec3, size: [f64; 3]) -> Piece {
    Piece {
        shape: Shape::Box,
        centre,
        axes: [u, Vec3::Y, u.cross(Vec3::Y)],
        size,
        role,
        mass: *mass,
    }
}

/// A square bar `width` across from `from` to `to`; `None` when they meet.
fn bar(mass: &Mass, role: Role, from: Vec3, to: Vec3, width: f64) -> Option<Piece> {
    let d = to - from;
    let u = d.normalise().ok()?;
    let across = Vec3::Y - u * u.y;
    let v = across.normalise().unwrap_or(Vec3::X);
    Some(Piece {
        shape: Shape::Box,
        centre: (from + to) * 0.5,
        axes: [u, v, u.cross(v)],
        size: [d.length(), width, width],
        role,
        mass: *mass,
    })
}

/// A Ball `radius` round at `centre`.
fn ball(mass: &Mass, centre: Vec3, radius: f64) -> Piece {
    Piece {
        shape: Shape::Ball,
        centre,
        axes: [Vec3::X, Vec3::Y, Vec3::Z],
        size: [2.0 * radius; 3],
        role: Role::Mass,
        mass: *mass,
    }
}

/// A `tree()` blob: the trunk from the study's foot into the canopy, two limbs from the canopy's underside to two
/// opposite lobes, the four lobes on the ground diagonals and the crown.
fn tree(out: &mut Vec<Piece>, mass: &Mass) -> Result<()> {
    let (a, b, c) = (round(mass)?, mass.semi.y, mass.centre);
    let lobe = TREE_LOBE * a;
    let crown = a * a / b;
    let half = a * (MAPLE_TRUNK_R[0] + MAPLE_TRUNK_R[1]) / 2.0 / MAPLE_CANOPY;
    let foot = c - Vec3::Y * (TREE_FOOT * a);
    out.push(block(
        mass,
        Role::Trunk,
        (foot + c) * 0.5,
        Vec3::X,
        [2.0 * half, TREE_FOOT * a, 2.0 * half],
    ));
    let fork = c - Vec3::Y * lobe;
    let lobes = [(1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0), (1.0, -1.0)]
        .map(|(x, z)| c + Vec3::new(x, 0.0, z) * ((a - lobe) / ROOT_TWO));
    for at in [lobes[0], lobes[2]] {
        out.extend(bar(mass, Role::Limb, fork, at, 2.0 * half * LIMB_SHARE));
    }
    out.extend(lobes.map(|at| ball(mass, at, lobe)));
    out.push(ball(mass, c + Vec3::Y * (b - crown), crown));
    Ok(())
}

/// A `tree()` blob's richer canopy (brief 64 item 31.3): a limb to each of the two diagonal lobes [`tree`] leaves
/// bare, and a spur lobe on each side along the study's x, all inside the ellipsoid.
pub fn tree_extras(mass: &Mass) -> Result<Vec<Piece>> {
    let (a, b, c) = (round(mass)?, mass.semi.y, mass.centre);
    let lobe = TREE_LOBE * a;
    let half = a * (MAPLE_TRUNK_R[0] + MAPLE_TRUNK_R[1]) / 2.0 / MAPLE_CANOPY;
    let fork = c - Vec3::Y * lobe;
    let mut out = Vec::new();
    for (x, z) in [(-1.0, 1.0), (1.0, -1.0)] {
        let at = c + Vec3::new(x, 0.0, z) * ((a - lobe) / ROOT_TWO);
        out.extend(bar(mass, Role::Limb, fork, at, 2.0 * half * LIMB_SHARE));
    }
    // A Ball touching the ellipsoid's side from inside is no larger than the side's least radius of curvature.
    let spur = (TREE_SPUR * a).min(b * b / a);
    for side in [1.0, -1.0] {
        out.push(ball(mass, c + Vec3::X * (side * (a - spur)), spur));
    }
    Ok(out)
}

/// A rock's two more pieces (brief 64 item 31.3): a low skirt turned an eighth of a turn under the base, its corners
/// between the base's, and a crest beside the cap.
pub fn rock_extras(mass: &Mass) -> Vec<Piece> {
    let (s, c) = (mass.semi, mass.centre);
    let foot = ROCK_RISE / ROCK_TALL * s.y;
    let side = ROCK_SKIRT * ROOT_TWO * s.x.min(s.z);
    let tall = (ROCK_SKIRT_TALL * (foot + ico_short() * s.y)).max(ROCK_LEAST);
    let diagonal = Vec3::new(1.0, 0.0, 1.0) * (1.0 / ROOT_TWO);
    let skirt = block(
        mass,
        Role::Mass,
        c + Vec3::Y * (tall / 2.0 - foot),
        diagonal,
        [side, tall, side],
    );
    let [y0, y1] = ROCK_CREST_SPAN;
    let crest_tall = ((y1 - y0) * s.y).max(ROCK_LEAST);
    let crest = block(
        mass,
        Role::Mass,
        c + Vec3::new(
            ROCK_CREST_AT[0] * s.x,
            y0 * s.y + crest_tall / 2.0,
            ROCK_CREST_AT[1] * s.z,
        ),
        Vec3::X,
        [2.0 * ROCK_CREST_HALF * s.x, crest_tall, 2.0 * ROCK_CREST_HALF * s.z],
    );
    vec![skirt, crest]
}

/// A rock: the base from the ground to `SHORT` of the height and the cap from the centre to `LONG` of it, square to
/// the study's axes.
fn rock(out: &mut Vec<Piece>, mass: &Mass) {
    let (s, c) = (mass.semi, mass.centre);
    let (long, short) = (ico_long(), ico_short());
    let foot = ROCK_RISE / ROCK_TALL * s.y;
    out.push(block(
        mass,
        Role::Mass,
        c + Vec3::Y * ((short * s.y - foot) / 2.0),
        Vec3::X,
        [2.0 * long * s.x, foot + short * s.y, 2.0 * long * s.z],
    ));
    out.push(block(
        mass,
        Role::Mass,
        c + Vec3::Y * (long * s.y / 2.0),
        Vec3::X,
        [2.0 * short * s.x, long * s.y, 2.0 * short * s.z],
    ));
}

/// An umbrella: the canopy (the lens's middle block and upper cap) and two ribs from corner to corner under it, the
/// second under the first, so they cross touching rather than through each other.
fn umbrella(out: &mut Vec<Piece>, mass: &Mass) -> Result<()> {
    lens(out, mass, false, Shape::Box)?;
    let (a, b, c) = (round(mass)?, mass.semi.y, mass.centre);
    let (span, under, rib) = (
        2.0 * ROOT_TWO * ico_long() * a,
        ico_short() * b,
        UMBRELLA_POLE * RIB_SHARE,
    );
    let diagonals = [Vec3::new(1.0, 0.0, 1.0), Vec3::new(1.0, 0.0, -1.0)].map(|d| d * (1.0 / ROOT_TWO));
    for (k, u) in diagonals.into_iter().enumerate() {
        let drop = under + rib * (k as f64 + 0.5);
        out.push(block(mass, Role::Rib, c - Vec3::Y * drop, u, [span, rib, rib]));
    }
    Ok(())
}

/// A branch from `trunk` to a mass lying off it: from the trunk's centre line at the mass's underside (held within
/// the trunk's foot and head) to the mass's centre, [`TWIG_SHARE`] of the trunk across.
fn branch(out: &mut Vec<Piece>, mass: &Mass, trunk: &Trunk) {
    let c = mass.centre;
    let beside = trunk.at(c.y);
    if (c.x - beside.x).hypot(c.z - beside.z) <= trunk.half {
        return;
    }
    let from = trunk.at(c.y - ico_short() * mass.semi.y);
    out.extend(bar(mass, Role::Limb, from, c, 2.0 * trunk.half * TWIG_SHARE));
}
