//! [`Datum`], the loaded values (the Plan scalars and what derives from them), and the graph source items: one
//! [`DatumSource`] per [`Item`] and one per Plan scalar, each fingerprinted so a node reading it rebuilds only when
//! what decides it changes: the fingerprint hashes the item's name, its encoded value and, for a value derived from
//! Plan, kit's fingerprint of each Plan entry it reads.

use std::path::Path;
use std::sync::Arc;

use cache::{Fingerprint, FingerprintBuilder};
use graph::{CodecError, Graph, Output, SourceId, encode};
use kit::Kit;
use serde::Serialize;

use crate::designs::{DESIGNS, DesignName};
use crate::detail::DETAIL;
use crate::error::DatumError;
use crate::flat::{Line, flatten};
use crate::items::Item;
use crate::plan::{PlanDerived, PlanScalars};
use crate::scalars::{
    ALTITUDE_M, FADE_GONE, GROUND_Z, M_PER_STUD, PLAIN_MULLION, SEED, STADIUM_LOW_DEPTH, SUN, SUN_ELEV, TAXI_SAMPLES,
    TAXI_TOWER_MARGIN,
};
use crate::tables::{CITY, OWN, TAXI_ROUTES, TIER};
use crate::towers::TOWERS;

/// The fingerprint domain of a datum source item.
pub const FINGERPRINT_DOMAIN: &str = "datum.source";
/// The first segment of every datum source id: `datum.<NAME>`.
pub const SOURCE_PREFIX: &str = "datum";
/// The name segment of a Plan scalar's source id: `datum.P.<KEY>`.
pub const PLAN_SEGMENT: &str = "P";

/// Something done with an item's value, whatever its type.
trait Visit {
    /// The result.
    type Out;
    /// Does it with `value`.
    fn value<T: Serialize + ?Sized>(&mut self, value: &T) -> Self::Out;
}

/// Encodes a value as a graph output.
struct Encode;

impl Visit for Encode {
    type Out = Result<Output, CodecError>;
    fn value<T: Serialize + ?Sized>(&mut self, value: &T) -> Self::Out {
        encode(value)
    }
}

/// Flattens a value to lines under a root name.
struct Flatten(String);

impl Visit for Flatten {
    type Out = Result<Vec<Line>, DatumError>;
    fn value<T: Serialize + ?Sized>(&mut self, value: &T) -> Self::Out {
        flatten(&self.0, value)
    }
}

/// A graph source item for one datum value: its id, fingerprint and encoded value.
#[derive(Debug, Clone)]
pub struct DatumSource {
    /// `datum.<NAME>`.
    pub id: SourceId,
    /// The fingerprint readers key on.
    pub fingerprint: Fingerprint,
    /// The value, encoded as `graph::encode` encodes it.
    pub value: Output,
}

impl DatumSource {
    /// Adds the item to `graph`.
    pub fn add_to(self, graph: &mut Graph) -> Result<(), DatumError> {
        Ok(graph.add_source(self.id, self.fingerprint, self.value)?)
    }
}

/// The datum: the Plan scalars read through kit and the values derived from them. The values that don't depend on
/// Plan are this crate's constants and statics.
#[derive(Debug, Clone)]
pub struct Datum {
    plan: PlanScalars,
    derived: PlanDerived,
}

impl Datum {
    /// Loads Kit (and Plan through it) under `repo_root`; a generator that already holds a [`Kit`] shares it
    /// through [`Datum::from_kit`] instead.
    pub fn load(repo_root: &Path) -> Result<Self, DatumError> {
        Self::from_kit(Arc::new(Kit::load(repo_root)?))
    }

    /// Reads the Plan scalars from `kit` and derives context_plan.py's values from them.
    pub fn from_kit(kit: Arc<Kit>) -> Result<Self, DatumError> {
        let plan = PlanScalars::new(kit);
        let derived = PlanDerived::from_plan(&plan)?;
        Ok(Self { plan, derived })
    }

    /// context_plan.py `P`.
    pub fn plan(&self) -> &PlanScalars {
        &self.plan
    }

    /// The values derived from `P`.
    pub fn derived(&self) -> &PlanDerived {
        &self.derived
    }

    /// The source item for `item`.
    pub fn source(&self, item: Item) -> Result<DatumSource, DatumError> {
        let value = self.visit(item, &mut Encode)?;
        self.make(&item.name(), value, item.plan_inputs())
    }

    /// The lines of `item`'s value under its name ([`crate::flatten`]): the parity test's view, and a dump.
    pub fn lines(&self, item: Item) -> Result<Vec<Line>, DatumError> {
        self.visit(item, &mut Flatten(item.name()))
    }

    /// Does `v` with `item`'s value.
    fn visit<V: Visit>(&self, item: Item, v: &mut V) -> V::Out {
        let d = &self.derived;
        match item {
            Item::MPerStud => v.value(&M_PER_STUD),
            Item::AltitudeM => v.value(&ALTITUDE_M),
            Item::GroundZ => v.value(&GROUND_Z),
            Item::FadeGone => v.value(&FADE_GONE),
            Item::Sun => v.value(&SUN),
            Item::SunElev => v.value(&*SUN_ELEV),
            Item::PlainMullion => v.value(&PLAIN_MULLION),
            Item::Seed => v.value(&SEED),
            Item::TaxiTowerMargin => v.value(&TAXI_TOWER_MARGIN),
            Item::TaxiSamples => v.value(&TAXI_SAMPLES),
            Item::TaxiRoutes => v.value(&*TAXI_ROUTES),
            Item::StadiumLowDepth => v.value(&STADIUM_LOW_DEPTH),
            Item::Towers => v.value(&*TOWERS),
            Item::Design(name) => visit_design(name, v),
            Item::Tier => v.value(&TIER),
            Item::Own => v.value(&OWN),
            Item::Detail => v.value(&DETAIL),
            Item::City => v.value(&*CITY),
            Item::Plate => v.value(&d.plate),
            Item::ZMain => v.value(&d.z_main),
            Item::ZLower => v.value(&d.z_lower),
            Item::OwnTowerFloor => v.value(&d.own_tower_floor),
            Item::FallMargin => v.value(&d.fall_margin),
            Item::FallZ => v.value(&d.fall_z),
            Item::Centre => v.value(&d.centre),
        }
    }

    /// Every item's source, in [`Item::all`]'s order.
    pub fn sources(&self) -> Result<Vec<DatumSource>, DatumError> {
        Item::all().into_iter().map(|item| self.source(item)).collect()
    }

    /// The source item for the Plan scalar `key` (`datum.P.<key>`).
    pub fn plan_source(&self, key: &str) -> Result<DatumSource, DatumError> {
        let value = encode(&self.plan.value(key)?)?;
        self.make(&format!("{PLAN_SEGMENT}.{key}"), value, &[key])
    }

    /// A source: the id from `name`, the fingerprint of the name, the encoded value and each Plan input's kit
    /// fingerprint.
    fn make(&self, name: &str, value: Output, plan_inputs: &[&str]) -> Result<DatumSource, DatumError> {
        let mut builder = FingerprintBuilder::new(FINGERPRINT_DOMAIN)
            .str(name)
            .bytes(value.as_bytes())
            .u64(plan_inputs.len() as u64);
        for key in plan_inputs {
            builder = builder.str(key).fingerprint(&self.plan.fingerprint(key)?);
        }
        Ok(DatumSource {
            id: SourceId::new(format!("{SOURCE_PREFIX}.{name}"))?,
            fingerprint: builder.finish(),
            value,
        })
    }
}

/// Does `v` with design `name`.
fn visit_design<V: Visit>(name: DesignName, v: &mut V) -> V::Out {
    let d = &*DESIGNS;
    match name {
        DesignName::HanjiLantern => v.value(&d.hanji_lantern),
        DesignName::DancheongFrame => v.value(&d.dancheong_frame),
        DesignName::JadePagoda => v.value(&d.jade_pagoda),
        DesignName::DragonGarden => v.value(&d.dragon_garden),
        DesignName::LotusStar => v.value(&d.lotus_star),
        DesignName::BambooPrism => v.value(&d.bamboo_prism),
        DesignName::InkStone => v.value(&d.ink_stone),
        DesignName::GardenBreaks => v.value(&d.garden_breaks),
        DesignName::SkyPark => v.value(&d.sky_park),
        DesignName::ConservatoryRing => v.value(&d.conservatory_ring),
    }
}
