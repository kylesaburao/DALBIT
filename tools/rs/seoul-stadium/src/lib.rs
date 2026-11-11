//! The Seoul stadium's interface nodes (brief 62 order item 3, the port spec's section 3b): `seoul.stadium.joints.all`
//! ([`nodes::joints_all_node`]), the three towers' joint records assigned to `GALLERIES` by each record's centre
//! ([`joints`], `seoul_stadium.joints_at`). The records themselves are seoul-towers' (`seoul.towers.joint.<Tower>`).

pub mod joints;
pub mod nodes;

pub use joints::{JointsError, joints_all};
