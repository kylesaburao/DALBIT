//! [`SpineError`]: what the spines' curve, layout and crown refuse, each where the Python raises or where a rule of
//! the design (A2, A3, A9) can't hold.

use std::fmt;

use seoul_core::facts::tower_key::TowerKey;

/// What went wrong.
#[derive(Debug)]
pub enum SpineError {
    /// The Shell's evaluator failed.
    Shell(seoul_roofshell::ShellError),
    /// A solid couldn't be built.
    Geom(geom::GeomError),
    /// A keep-out query failed.
    KeepOut(keepout::KeepOutError),
    /// A row couldn't be written.
    Core(seoul_core::SeoulError),
    /// The Shell holds no seat for the tower.
    NoSeat(TowerKey),
    /// No spine curve to lay out (the crown needs every tower's).
    NoCurves,
    /// A curve with fewer than two points.
    ShortCurve(TowerKey),
    /// Rule A2's drop stopped lowering the curve while a chord still stood over S.
    UnderStalled {
        /// The tower.
        tower: TowerKey,
        /// The worst chord's height over S.
        over: f64,
    },
    /// Rule A3: the curve's last point lies inside its stop (`a spine's curve ends inside its stop`).
    EndsInStop(TowerKey),
    /// A record point lies off the spring's line to the centre by more than `JOINT_TOL`.
    OffLine {
        /// The tower.
        tower: TowerKey,
        /// The point's index.
        index: usize,
        /// How far off.
        off: f64,
    },
    /// A record point lies within `MIN_BAY` of the spine's ends.
    NearEnd {
        /// The tower.
        tower: TowerKey,
        /// The point's plan t.
        t: f64,
        /// The first bay's start.
        first: f64,
        /// The spine's end on the hub.
        end: f64,
    },
    /// Rule A9: the web's work points didn't settle in `FIT_STEPS` passes.
    WorkPoints(TowerKey),
    /// The crown's hub half isn't a quadrilateral with a pair of parallel sides and a common span
    /// (`seoul_stadium_parts.prism`'s refusal, or its oblique branch, which the hub never takes).
    Prism(&'static str),
    /// A Roof name or keep-out failed.
    Roof(Box<crate::error::RoofError>),
}

impl fmt::Display for SpineError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Shell(e) => write!(f, "spines: the Shell: {e}"),
            Self::Geom(e) => write!(f, "spines: {e}"),
            Self::KeepOut(e) => write!(f, "spines: keep-out: {e}"),
            Self::Core(e) => write!(f, "spines: {e}"),
            Self::NoSeat(t) => write!(f, "spines: the Shell has no seat for {}", t.key()),
            Self::NoCurves => f.write_str("spines: the crown has no spine curve"),
            Self::ShortCurve(t) => write!(f, "spines: {}'s curve has fewer than two points", t.key()),
            Self::UnderStalled { tower, over } => write!(
                f,
                "spines: {}'s drop under S stopped with a chord {over} over S (rule A2)",
                tower.key()
            ),
            Self::EndsInStop(t) => write!(
                f,
                "spines: {}'s curve ends inside its stop (a rig member's clearance, rule A3)",
                t.key()
            ),
            Self::OffLine { tower, index, off } => write!(
                f,
                "spines: {}'s record point {index} lies {off} off the spring's line to the centre",
                tower.key()
            ),
            Self::NearEnd { tower, t, first, end } => write!(
                f,
                "spines: {}'s record point at t {t} lies within MIN_BAY of the spine's ends ({first}, {end})",
                tower.key()
            ),
            Self::WorkPoints(t) => write!(
                f,
                "spines: {}'s web work points didn't settle in FIT_STEPS passes (rule A9)",
                t.key()
            ),
            Self::Prism(why) => write!(f, "spines: the crown hub's prism: {why}"),
            Self::Roof(e) => e.fmt(f),
        }
    }
}

impl std::error::Error for SpineError {}

impl From<seoul_roofshell::ShellError> for SpineError {
    fn from(e: seoul_roofshell::ShellError) -> Self {
        Self::Shell(e)
    }
}

impl From<geom::GeomError> for SpineError {
    fn from(e: geom::GeomError) -> Self {
        Self::Geom(e)
    }
}

impl From<keepout::KeepOutError> for SpineError {
    fn from(e: keepout::KeepOutError) -> Self {
        Self::KeepOut(e)
    }
}

impl From<seoul_core::SeoulError> for SpineError {
    fn from(e: seoul_core::SeoulError) -> Self {
        Self::Core(e)
    }
}

impl From<crate::error::RoofError> for SpineError {
    fn from(e: crate::error::RoofError) -> Self {
        Self::Roof(Box::new(e))
    }
}

/// The spines' result.
pub type Result<T> = std::result::Result<T, SpineError>;
