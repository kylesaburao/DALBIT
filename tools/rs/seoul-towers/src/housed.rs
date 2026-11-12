//! `seoul.towers.housed.all` (design section 8, package P11): the rig columns their towers house, with the z ranges
//! they are housed over (`seoul_roof_fit.housed_ranges`). A column envelope (role `column`) belongs to the tower whose
//! ring 0 lies nearest its plan centre (`seoul_towers_venue_checks.tower_of`); it is housed when every one of that
//! tower's rig rules covering it ([`rig_rules`], `RIG_RULES`, each clipped to the envelope's heights by `rules_for`) is
//! HOUSED, and its ranges are those rules' ranges merged where they meet or overlap (`seoul_roof_fit.merged`). The
//! list is in the envelopes' order.
//!
//! A tower's ring 0 is its kit form's lowest ring (`seoul_towers_kit.rings(spec)[0]`): the outline at the bottom of the
//! lowest run of heights over which blocks stand, one block's own outline or the hull of several blocks' ([`ring0`]),
//! brought to the most points any run's bottom ring has by halving its longest edge (`_split`).
//!
//! The node reads `seoul.production.rig_envelopes.all` and each tower's `seoul.towers.form.<Tower>` (the kit spec's
//! form is the placed form), all in the interface layer.

pub mod ring;

pub use ring::{LAYOUT_EPS, ccw, poly_dist, ring0, tower_of};

use cache::{Fingerprint, FingerprintBuilder};
use geom::Vec2;
use graph::{BuildInputs, InputId, Node, NodeId, encode};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{HousedRange, ZRange};

use crate::error::{Result, TowersError};
use crate::nodes::{CODE_HASH, form_id};
use crate::towers::ALL;

/// The node's id (`seoul.towers.housed.all`).
pub const HOUSED_ID: &str = "seoul.towers.housed.all";
/// The node's build function.
pub const HOUSED_KIND: &str = "housed";
/// Production's envelope list, which the node reads (`seoul.production.rig_envelopes.all`).
pub const RIG_ENVELOPES_ID: &str = "seoul.production.rig_envelopes.all";
/// The domain of the node's parameters.
const PARAMS_DOMAIN: &str = "seoul.towers.housed";

/// The street: plan z is above it (`STREET_Z`, `studio/context/seoul_towers_venue_checks.py:91`).
pub const STREET_Z: f64 = 0.0;
/// NEEDLE's housed columns, megacolumns 1 and 2 (`RIG_RULES`, `studio/context/seoul_towers_venue_checks.py:108`;
/// `RIG_ID`, `studio/context/seoul_production_rigtable.py:40`).
pub const NEEDLE_HOUSED: [&str; 2] = ["rigging.portal_column.001", "rigging.portal_column.002"];
/// GUST's housed columns, megacolumns 5 and 6 (`studio/context/seoul_towers_venue_checks.py:110`).
pub const GUST_HOUSED: [&str; 2] = ["rigging.portal_column.005", "rigging.portal_column.006"];
/// SKY GATE's housed columns, `HOUSED_COLUMNS` (4,) (`studio/context/seoul_tower_skygate.py:166`, `HOUSED_IDS` `:173`).
pub const SKY_GATE_HOUSED: [&str; 1] = ["rigging.portal_column.004"];

/// A rule's mode (`HOUSED`, `EXPOSED`, `studio/context/seoul_towers_venue_checks.py:90`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RuleMode {
    /// Stone round the steel.
    Housed,
    /// The member stands in front of the glass.
    Exposed,
}

/// The envelopes a rule covers.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RuleIds {
    /// These Ids.
    Listed(&'static [&'static str]),
    /// The members exposed at this tower (`RT.EXPOSED`, the envelopes' `Exposed`) but these Ids.
    ExposedBut(TowerKey, &'static [&'static str]),
}

/// One rig rule (`RigRule`): its mode, the envelopes it covers and its heights (`None` the envelope's own end).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RigRule {
    /// The mode.
    pub mode: RuleMode,
    /// The envelopes.
    pub ids: RuleIds,
    /// From (`None`: the envelope's bottom).
    pub z0: Option<f64>,
    /// To (`None`: the envelope's top).
    pub z1: Option<f64>,
}

impl RuleIds {
    /// Whether the rule covers `env`.
    fn covers(&self, env: &RigEnvelope) -> bool {
        match *self {
            Self::Listed(ids) => ids.contains(&env.id.as_str()),
            Self::ExposedBut(key, but) => env.exposed == Some(key) && !but.contains(&env.id.as_str()),
        }
    }
}

const NEEDLE_RULES: [RigRule; 1] = [RigRule {
    mode: RuleMode::Housed,
    ids: RuleIds::Listed(&NEEDLE_HOUSED),
    z0: Some(STREET_Z),
    z1: None,
}];
const GUST_RULES: [RigRule; 1] = [RigRule {
    mode: RuleMode::Housed,
    ids: RuleIds::Listed(&GUST_HOUSED),
    z0: Some(STREET_Z),
    z1: None,
}];
const SKY_GATE_RULES: [RigRule; 2] = [
    RigRule {
        mode: RuleMode::Housed,
        ids: RuleIds::Listed(&SKY_GATE_HOUSED),
        z0: Some(STREET_Z),
        z1: None,
    },
    RigRule {
        mode: RuleMode::Exposed,
        ids: RuleIds::ExposedBut(TowerKey::SkyGate, &SKY_GATE_HOUSED),
        z0: None,
        z1: None,
    },
];

/// `RIG_RULES[key]` (`studio/context/seoul_towers_venue_checks.py:106`).
#[must_use]
pub fn rig_rules(key: TowerKey) -> &'static [RigRule] {
    match key {
        TowerKey::Needle => &NEEDLE_RULES,
        TowerKey::Gust => &GUST_RULES,
        TowerKey::SkyGate => &SKY_GATE_RULES,
    }
}

/// `rules_for(env, key)`: the rules of `key` covering `env`, each with its range clipped to the envelope's.
#[must_use]
pub fn rules_for(env: &RigEnvelope, key: TowerKey) -> Vec<(RigRule, ZRange)> {
    let (ez0, ez1) = env.zrange();
    rig_rules(key)
        .iter()
        .filter(|r| r.ids.covers(env))
        .filter_map(|r| {
            let z0 = r.z0.map_or(ez0, |z| ez0.max(z));
            let z1 = r.z1.map_or(ez1, |z| ez1.min(z));
            (z0 < z1).then_some((*r, ZRange { z0, z1 }))
        })
        .collect()
}

/// `merged(ranges)`: the ranges joined where they meet or overlap, lowest first.
#[must_use]
pub fn merged(ranges: &[ZRange]) -> Vec<ZRange> {
    let mut sorted = ranges.to_vec();
    sorted.sort_by(|a, b| a.z0.total_cmp(&b.z0).then(a.z1.total_cmp(&b.z1)));
    let mut out: Vec<ZRange> = Vec::new();
    for r in sorted {
        match out.last_mut() {
            Some(last) if r.z0 <= last.z1 => last.z1 = last.z1.max(r.z1),
            _ => out.push(r),
        }
    }
    out
}

/// `housed_ranges(ctx, envelopes)` (module doc), given each tower's ring 0 in `TOWERS`' order.
pub fn housed(envelopes: &[RigEnvelope], rings: &[(TowerKey, Vec<Vec2>)]) -> Result<Vec<HousedRange>> {
    let mut out: Vec<HousedRange> = Vec::new();
    for e in envelopes.iter().filter(|e| e.role == RigRole::Column) {
        let rules = rules_for(e, tower_of(Vec2::new(e.c.x, e.c.y), rings)?);
        if rules.is_empty() || rules.iter().any(|(r, _)| r.mode != RuleMode::Housed) {
            continue;
        }
        let ranges = rules.iter().map(|(_, z)| *z);
        match out.iter_mut().find(|h| h.column == e.id) {
            Some(h) => h.ranges.extend(ranges),
            None => out.push(HousedRange {
                column: e.id.clone(),
                ranges: ranges.collect(),
            }),
        }
    }
    for h in &mut out {
        h.ranges = merged(&h.ranges);
    }
    Ok(out)
}

/// `seoul.towers.housed.all` (module doc): inputs the rig envelopes, then each tower's form in `TOWERS`' order.
pub fn housed_node() -> Result<Node> {
    let rig = NodeId::new(RIG_ENVELOPES_ID)?;
    let forms: Vec<(TowerKey, NodeId)> = ALL.into_iter().map(|k| Ok((k, form_id(k)?))).collect::<Result<_>>()?;
    let mut inputs = vec![InputId::Node(rig.clone())];
    inputs.extend(forms.iter().map(|(_, f)| InputId::Node(f.clone())));
    let code = Fingerprint::from_hex(CODE_HASH).map_err(|e| TowersError::Graph(e.to_string()))?;
    let params = FingerprintBuilder::new(PARAMS_DOMAIN).str(HOUSED_KIND).finish();
    Ok(Node::new(
        NodeId::new(HOUSED_ID)?,
        HOUSED_KIND,
        code,
        params,
        inputs,
        move |ins: &BuildInputs| {
            let envelopes: Vec<RigEnvelope> = ins.node(&rig)?;
            let mut rings = Vec::with_capacity(forms.len());
            for (key, id) in &forms {
                let form: PlacedForm = ins.node(id)?;
                rings.push((*key, ring0(&form)?));
            }
            Ok(encode(&housed(&envelopes, &rings)?)?)
        },
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ranges_merge_where_they_meet() {
        let r = |z0, z1| ZRange { z0, z1 };
        assert_eq!(
            merged(&[r(5.0, 6.0), r(0.0, 2.0), r(2.0, 3.0)]),
            [r(0.0, 3.0), r(5.0, 6.0)]
        );
    }
}
