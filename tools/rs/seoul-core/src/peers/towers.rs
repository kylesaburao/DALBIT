//! The Towers rows' classifier (`seoul_roof_tower_rules.tower_tag`), the one every reader of Towers' page peers hands
//! [`super::rows::peer_rows`] (the Roof's peer rows among them), so each reader gets the same classes.

use crate::consts::seat::SHOE_ROLE;
use crate::consts::towers::{BEARER_BEAM_ROLE, COMPONENT, COMPONENT_CAP, COMPONENT_PILASTER};

/// A Towers row of no other class (`seoul_roof_tower_rules.PEER_TOWER`, `:39`).
pub const PEER_TOWER: &str = "tower";
/// A roof shoe's row (`seoul_roof_tower_rules.PEER_SHOE`, `:39`).
pub const PEER_SHOE: &str = "shoe";
/// SKY GATE's tip beam (`seoul_roof_tower_rules.PEER_BEARER`, `:39`).
pub const PEER_BEARER: &str = "bearer_beam";
/// The kit's proud stone (`seoul_roof_tower_rules.PEER_STONE`, `:39`).
pub const PEER_STONE: &str = "kit_stone";

/// A house id's separator (`seoul_roof_tower_rules.ID_SEP`, `:38`).
pub const ID_SEP: char = '.';

/// The kit's proud stone's Meta components (`seoul_roof_tower_rules.stone_components`).
const STONE_COMPONENTS: [&str; 3] = [COMPONENT, COMPONENT_PILASTER, COMPONENT_CAP];

/// A Towers row's class (`seoul_roof_tower_rules.tower_tag`): a shoe by its house id's role, the kit's stone and the
/// tip beam by their Meta components, else a tower row.
#[must_use]
pub fn tower_tag(source: &str, component: &str) -> &'static str {
    if role_of(source) == SHOE_ROLE {
        PEER_SHOE
    } else if STONE_COMPONENTS.contains(&component) {
        PEER_STONE
    } else if component == BEARER_BEAM_ROLE {
        PEER_BEARER
    } else {
        PEER_TOWER
    }
}

/// A house id's role, its second-last part (`seoul_roof_tower_rules.role_of`; "" for an id without one).
#[must_use]
pub fn role_of(source: &str) -> &str {
    source.rsplit(ID_SEP).nth(1).unwrap_or("")
}
