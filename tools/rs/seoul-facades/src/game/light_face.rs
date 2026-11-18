//! The one owner of a light's or sign's face (an `Enum.NormalId` name) on its host part, from the host's lowered
//! frame: its solid's plan axes `u`, `v`, `w`, which rows.md lowers to Roblox's local X, -Z and Y
//! (`geom::frame`), so `+u` is Right, `+v` Front and `+w` Top ([`FACES`]). One mapping serves both readers:
//!
//! - [`face_toward`], the face whose normal lies nearest a plan direction, for a face that only has to look the right
//!   way (the sky car's signs and pad lights);
//! - [`face_aimed`], the face whose normal is a world direction ([`Aim`]) within [`AIM_DOT`], an error for a host
//!   turned off every axis ([`OFF_AXIS`]): the kit lights' faces, since `Kit.light` applies a face in the part's own
//!   frame and the junction storey's parts are lowered turned (J's up on the row's `v`, so their Front looks up).
//!
//! **The kit lights' aims** ([`kit_aim`], one table): `GardenUplight` up, `LiftCar` down, `Soffit` down, and
//! `GardenStep` away from its host on the side its point sits (a landing's underside down, the pond rim's top up). The
//! park's ceiling Soffits aim up (brief 79 item 12, onto the wood between the beams): a Soffit is the park's when the
//! hall is built and its point lies outside MOONLIGHT's plate, the hall table's `plate` keep-out, since the park is the
//! hall's floor, the court round the plate (`docs/detail-notes/66/hall-park.md` section 0 item 1; [`soffit_aim`]).
//! The point lights (`GardenBollard`, `GardenLantern`) have no face. `Kit.Light`'s own faces stay as they are for its
//! unturned users.

use geom::Vec3;
use geom::solid::polyhedron::NORMAL_DOT;

use crate::game::hall::keys::{KeepId, LightKind};
use crate::game::hall::table::table as hall_table;
use crate::game::junction::Switch;
use crate::lower::solid::Solid;
use crate::{FacadeError, Result};

/// The `Enum.NormalId` names of a solid's axes, `+` then `-`: `u` Right and Left, `v` Front and Back, `w` Top and
/// Bottom (module doc).
pub const FACES: [[&str; 2]; 3] = [["Right", "Left"], ["Front", "Back"], ["Top", "Bottom"]];
/// How near a face's normal lies to an aim, as a cosine: geom's square-faces tolerance.
pub const AIM_DOT: f64 = NORMAL_DOT;
/// Why [`face_aimed`] fails: no face of the host looks along the aim.
pub const OFF_AXIS: &str = "a kit light's host has no face along its aim";
/// Why [`kit_face`] fails for a seated light: its point lies on neither the top nor the underside of its host.
pub const UNSEATED: &str = "a kit light sits on neither side of its host";
/// Why [`soffit_aim`] fails: the hall table has no `plate` keep-out.
pub const NO_PLATE: &str = "the hall table has no plate keep-out for the park's Soffits";
/// J's frame: the horizontal axes x and z (y is up), the plate keep-out's footprint.
const J_ACROSS: [usize; 2] = [0, 2];

/// A world direction a light shines.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Aim {
    /// Plan +z.
    Up,
    /// Plan -z.
    Down,
}

impl Aim {
    /// The plan direction.
    #[must_use]
    pub fn plan(self) -> Vec3 {
        match self {
            Self::Up => Vec3::Z,
            Self::Down => -Vec3::Z,
        }
    }
}

/// How a kit light kind aims ([`kit_aim`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum KindAim {
    /// Always this way (a Soffit's the default, [`soffit_aim`] its own).
    Fixed(Aim),
    /// Away from its host on the side its point sits.
    Seated,
    /// No face: a point light.
    Unfaced,
}

/// The aim of each kit light kind (module doc).
#[must_use]
pub const fn kit_aim(kind: LightKind) -> KindAim {
    match kind {
        LightKind::Soffit | LightKind::LiftCar => KindAim::Fixed(Aim::Down),
        LightKind::GardenUplight => KindAim::Fixed(Aim::Up),
        LightKind::GardenStep => KindAim::Seated,
        LightKind::GardenBollard | LightKind::GardenLantern => KindAim::Unfaced,
    }
}

/// The face of `s` whose normal lies nearest the plan direction `d`.
#[must_use]
pub fn face_toward(s: &Solid, d: Vec3) -> &'static str {
    let (k, dot) = nearest(s, d);
    FACES[k][usize::from(dot < 0.0)]
}

/// The face of `s` whose normal is `aim` within [`AIM_DOT`]; [`OFF_AXIS`] when none is.
pub fn face_aimed(s: &Solid, aim: Aim) -> Result<&'static str> {
    let (k, dot) = nearest(s, aim.plan());
    if dot.abs() < AIM_DOT {
        return Err(FacadeError::Junction(OFF_AXIS));
    }
    Ok(FACES[k][usize::from(dot < 0.0)])
}

/// The axis of `s` most along `d`, and its cosine with `d`.
fn nearest(s: &Solid, d: Vec3) -> (usize, f64) {
    s.axes
        .iter()
        .map(|a| a.dot(d))
        .enumerate()
        .max_by(|a, b| a.1.abs().total_cmp(&b.1.abs()))
        .unwrap_or((FACES.len() - 1, 1.0))
}

/// A Soffit's aim at `at` (J's frame) with the hall `hall`: up over the park, down elsewhere (module doc).
pub fn soffit_aim(hall: Switch, at: [f64; 3]) -> Result<Aim> {
    if !hall.is_on() {
        return Ok(Aim::Down);
    }
    let plate = hall_table()?
        .keep
        .iter()
        .find(|k| k.id == KeepId::Plate)
        .ok_or(FacadeError::Junction(NO_PLATE))?;
    let over_plate = J_ACROSS.iter().all(|&i| plate.lo[i] <= at[i] && at[i] <= plate.hi[i]);
    Ok(if over_plate { Aim::Down } else { Aim::Up })
}

/// The row face of a `kind` light at `at` (plan space; `j_at` the same point in J's frame) on the host `host`, with
/// the hall `hall`: "" for a point light, else the face along its aim (module doc).
pub fn kit_face(kind: LightKind, host: &Solid, at: Vec3, j_at: [f64; 3], hall: Switch) -> Result<String> {
    let aim = match kit_aim(kind) {
        KindAim::Unfaced => return Ok(String::new()),
        KindAim::Fixed(_) if kind == LightKind::Soffit => soffit_aim(hall, j_at)?,
        KindAim::Fixed(aim) => aim,
        KindAim::Seated => {
            let rise = (at - host.centre).dot(Vec3::Z);
            if rise > 0.0 {
                Aim::Up
            } else if rise < 0.0 {
                Aim::Down
            } else {
                return Err(FacadeError::Junction(UNSEATED));
            }
        }
    };
    face_aimed(host, aim).map(str::to_owned)
}

#[cfg(test)]
mod tests {
    //! The owner on its own: every face of the identity frame, of GUST's lowered frame (Roblox orientation (90, -31,
    //! 0), the measured one) and of a plain yaw, each face's world normal checked against Roblox's own local normals
    //! turned by the row's frame (`geom::frame::row_rotation`), so the test reads no axis of the owner's; an off-axis
    //! host is refused; the aims' table; the park's Soffits.
    //!
    //! Run: `cargo test -p seoul-facades light_face` (from `tools/rs`).
    #![allow(clippy::unwrap_used)]

    use geom::Mat3;
    use geom::frame::{RowAngles, row_rotation};
    use seoul_core::rows::Shape;

    use super::*;

    /// Roblox's local face normals by name (X right, Y up, Z back), in Roblox's world axes.
    const ROBLOX: [(&str, [f64; 3]); 6] = [
        ("Right", [1.0, 0.0, 0.0]),
        ("Left", [-1.0, 0.0, 0.0]),
        ("Top", [0.0, 1.0, 0.0]),
        ("Bottom", [0.0, -1.0, 0.0]),
        ("Back", [0.0, 0.0, 1.0]),
        ("Front", [0.0, 0.0, -1.0]),
    ];
    /// Equal within rounding.
    const NEAR: f64 = 1e-9;
    /// GUST's measured lowered orientation as row angles: Roblox (90, -31, 0) is yaw -31, roll 90.
    const GUST: RowAngles = RowAngles {
        yaw: -31.0,
        pitch: 0.0,
        roll: 90.0,
    };
    /// A plain yaw.
    const YAWED: RowAngles = RowAngles {
        yaw: 35.0,
        pitch: 0.0,
        roll: 0.0,
    };
    /// A turn off every axis.
    const OFF: RowAngles = RowAngles {
        yaw: 10.0,
        pitch: 20.0,
        roll: 30.0,
    };

    /// The solid of a row with angles `a`.
    fn solid(a: RowAngles) -> Solid {
        let r = row_rotation(a);
        let col = |k: usize| Vec3::new(r.rows[0][k], r.rows[1][k], r.rows[2][k]);
        Solid {
            shape: Shape::Box,
            centre: Vec3::ZERO,
            axes: [col(0), col(1), col(2)],
            size: [1.0; 3],
        }
    }

    /// The world normal of the face `name` on a row with angles `a`, Roblox's frame turned by the row's own
    /// composition `Ry(yaw) Rz(pitch) Rx(roll)`, then taken to plan (x, -z, y).
    fn world(a: RowAngles, name: &str) -> Vec3 {
        let r = Mat3::rotation_y(a.yaw.to_radians())
            * Mat3::rotation_z(a.pitch.to_radians())
            * Mat3::rotation_x(a.roll.to_radians());
        let (_, n) = ROBLOX.iter().find(|(f, _)| *f == name).unwrap();
        let w = r * Vec3::new(n[0], n[1], n[2]);
        Vec3::new(w.x, -w.z, w.y)
    }

    fn near(a: Vec3, b: Vec3) -> bool {
        (a - b).length() <= NEAR
    }

    /// Catches a face named for the wrong axis or sign: on each frame, every face's own world normal gives back that
    /// face, both nearest and aimed, and Up and Down give the faces whose normals they are.
    #[test]
    fn every_face_is_its_world_normal() {
        for a in [RowAngles::default(), GUST, YAWED] {
            let s = solid(a);
            for (name, _) in ROBLOX {
                assert_eq!(face_toward(&s, world(a, name)), name, "{a:?}");
            }
            for aim in [Aim::Up, Aim::Down] {
                let f = face_aimed(&s, aim).unwrap();
                assert!(near(world(a, f), aim.plan()), "{a:?} {aim:?}: {f}");
            }
        }
    }

    /// Catches the measured fault coming back: on GUST's frame the kinds' Kit faces look sideways
    /// ((0.51, 0, -0.86) world for Bottom, so plan (0.51, 0.86, 0)), and the aimed faces are Front up and Back down.
    #[test]
    fn gusts_frame_looks_up_through_its_front() {
        let s = solid(GUST);
        let (sin, cos) = GUST.yaw.to_radians().sin_cos();
        assert!(near(world(GUST, "Bottom"), Vec3::new(-sin, cos, 0.0)));
        assert_eq!(face_aimed(&s, Aim::Up).unwrap(), "Front");
        assert_eq!(face_aimed(&s, Aim::Down).unwrap(), "Back");
        let plain = solid(YAWED);
        assert_eq!(face_aimed(&plain, Aim::Up).unwrap(), "Top");
        assert_eq!(face_aimed(&plain, Aim::Down).unwrap(), "Bottom");
    }

    /// Catches a turned host passed through: a host off every axis has no aimed face.
    #[test]
    fn an_off_axis_host_is_refused() {
        assert_eq!(
            face_aimed(&solid(OFF), Aim::Up).unwrap_err(),
            FacadeError::Junction(OFF_AXIS)
        );
    }

    /// Catches a kind aimed the wrong way or a point light given a face: the table, and a seated light by its side.
    #[test]
    fn each_kind_aims_as_its_table_says() {
        let s = solid(GUST);
        let below = Vec3::new(0.0, 0.0, -0.5);
        let above = Vec3::new(0.0, 0.0, 0.5);
        let j = [0.0; 3];
        let face = |kind, at| kit_face(kind, &s, at, j, Switch::Off).unwrap();
        assert_eq!(face(LightKind::GardenUplight, above), "Front");
        assert_eq!(face(LightKind::LiftCar, below), "Back");
        assert_eq!(face(LightKind::Soffit, below), "Back");
        assert_eq!(face(LightKind::GardenStep, below), "Back");
        assert_eq!(face(LightKind::GardenStep, above), "Front");
        assert_eq!(face(LightKind::GardenBollard, above), "");
        assert_eq!(face(LightKind::GardenLantern, above), "");
        assert_eq!(
            kit_face(LightKind::GardenStep, &s, Vec3::ZERO, j, Switch::Off).unwrap_err(),
            FacadeError::Junction(UNSEATED)
        );
    }

    /// Catches the park's Soffits aimed down or the plate's up: with the hall built a Soffit over the court aims up and
    /// one over the plate down; without the hall every Soffit aims down.
    #[test]
    fn the_parks_soffits_aim_up() {
        let plate = hall_table()
            .unwrap()
            .keep
            .iter()
            .find(|k| k.id == KeepId::Plate)
            .unwrap();
        let mid: [f64; 3] = std::array::from_fn(|i| (plate.lo[i] + plate.hi[i]) / 2.0);
        let mut court = mid;
        court[J_ACROSS[0]] = plate.hi[J_ACROSS[0]] + 1.0;
        assert_eq!(soffit_aim(Switch::On, mid).unwrap(), Aim::Down);
        assert_eq!(soffit_aim(Switch::On, court).unwrap(), Aim::Up);
        assert_eq!(soffit_aim(Switch::Off, court).unwrap(), Aim::Down);
    }
}
