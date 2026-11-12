//! `studio/context/seoul_landscape.py`'s values the skeleton needs ([`LANDSCAPE_PY`]). `LINK_STEPS` isn't ported: the
//! boulevard link's line is placed by its rule, not found by passes (design section 5). `JOINT_TOL` is Kit's
//! (`seoul_core::consts::kit_refs::JOINT_TOL_PATH`).

/// The file.
pub const LANDSCAPE_PY: &str = "studio/context/seoul_landscape.py";

/// `YARD_LINK` (`seoul_landscape.py:91`): the path from the yard to the east tower's walk.
pub const YARD_LINK: &str = "yard_needle";

// The plaza and the lawn (package S4).

/// The fewest pieces a ring holds (`ring_pieces`' `max(4, ...)`, `seoul_landscape.py:98`).
pub const RING_MIN_PIECES: usize = 4;
/// The joint bed's rings stop this short of the plaza's edge (`plaza_bed`'s `D["plaza_r"] - 1e-6`,
/// `seoul_landscape.py:173`): a ring ending on the edge is the last.
pub const BED_EDGE_EPS: f64 = 1e-6;
/// A lawn run shorter than this is done (`lawn`'s `while b - a > 1e-6`, `seoul_landscape.py:1050`).
pub const LAWN_RUN_EPS: f64 = 1e-6;

// The yard, the service heads and the pieces (package S6).

/// The guard booth's lettered plates, top row first (`seoul_landscape.py:761`).
pub const BOOTH_SIGNS: [&str; 2] = ["경비실", "SECURITY"];
/// A service head's lit sign's plates, top row first (`seoul_landscape.py:892`).
pub const HEAD_SIGNS: [&str; 2] = ["서비스 출입구", "SERVICE ENTRANCE"];
/// The yard's and its booth's Meta placement (`seoul_landscape.py:714`, `:748`).
pub const YARD_PLACEMENT: &str = "yard";
/// The kerbs' and landings' Meta placement (`seoul_landscape.py:925`, `:974`).
pub const SITE_PLACEMENT: &str = "site";
/// The pad's placement where a head's path meets the yard's link (`seoul_landscape.py:784`).
pub const HEAD_PAD: &str = "head";
/// The pad's placement where a landing's path meets the yard's link (`seoul_landscape.py:991`).
pub const APPROACH_PAD: &str = "approach";
/// A head's path's name: the head's name and this (`seoul_landscape.py:778`, `f"{head['name']} path"`).
pub const PATH_SUFFIX: &str = " path";
/// Two ring benches stand this many joints apart besides their lengths (`seoul_landscape.py:311`,
/// `bench["l"] + JOINT * 10`).
pub const BENCH_GAP_JOINTS: f64 = 10.0;
/// A path lamp keeps its foot's reach and this much off an owner (`seoul_landscape.py:1083`, `reach + 1`).
pub const LAMP_OWNER_MARGIN: f64 = 1.0;
/// The grove centres' draws at most (`seoul_landscape.py:1109`).
pub const GROVE_TRIES: u32 = 20_000;
/// A grove tree's jitter is the pitch over this, each way (`seoul_landscape.py:1118`, `pitch / 4`).
pub const GROVE_JITTER_DIV: f64 = 4.0;
/// A grove tree's seed is drawn below 2 to this power (`seoul_landscape.py:1122`, `randrange(1, 1 << 30)`).
pub const TREE_SEED_BITS: u32 = 30;
/// A path lamp on a tower's walk stands on its outer edge: a path whose name starts with this and holds
/// [`WALK_WORD`] (`seoul_landscape.py:1076`).
pub const TOWER_PATH_PREFIX: &str = "tower";
/// See [`TOWER_PATH_PREFIX`].
pub const WALK_WORD: &str = "walk";
/// The ramp's kerb's owner name, after the `S5` prefix (`seoul_landscape.py:927`, `S5 + "ramp"`).
pub const RAMP_NAME: &str = "ramp";
/// The ramp's railed sides: west, east and its north end (`seoul_landscape.py:927`).
pub const RAMP_SIDES: [u8; 3] = [0, 2, 3];
/// A shaft's kerbed sides: all four (`seoul_landscape.py:928`).
pub const SHAFT_SIDES: [u8; 4] = [0, 1, 2, 3];
/// Kit's table of Plan's values (Plan.luau through Kit): `DOOR_H`'s path is this and `kit_reads::DOOR_H`
/// (`seoul_landscape_base.py:61`, `plan_scalar("DOOR_H")`).
pub const PLAN_TABLE: &str = "Plan";
