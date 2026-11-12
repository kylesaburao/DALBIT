//! Production's row names as the Python writes them: the sourceId patterns (house ids and the id forms new fixtures
//! take), the Meta components, the model names and the model attributes the client reads. Each cites its Python
//! constant; the functions fill a pattern's fields the way its `%` format does. The shared attributes (ShowDomain,
//! ShowSample) and the venue are `seoul_core::rows::names`'.

/// A house id's prefix (`HOUSE`, `seoul_production_rig.py:121`).
pub const HOUSE: &str = "house";
/// An id's separator (`ID_SEP`, `seoul_production_rig.py:120`).
pub const ID_SEP: &str = ".";

/// The sourceId and fixture-id patterns' fixed parts.
pub mod source {
    /// `RISER_ID` (`seoul_production.py:144`): `house.production.service_riser.%03d`.
    pub const RISER: &str = "house.production.service_riser";
    /// `GATE_ID` (`seoul_production.py:142`): `house.production.compound_gate.%03d`.
    pub const GATE: &str = "house.production.compound_gate";
    /// `WASH_ID` (`seoul_production.py:140`): `house.rigging.drum_wash.%03d`.
    pub const WASH: &str = "house.rigging.drum_wash";
    /// `REVEAL_ID` (`seoul_production.py:141`): `house.stage.platform_reveal.%02d`.
    pub const REVEAL: &str = "house.stage.platform_reveal";
    /// `WASH_MOUNT_ID` (`seoul_production.py:232`): the washes' mount, the Stadium's inner fascia.
    pub const WASH_MOUNT: &str = "house.stadium.inner_fascia.001";
    /// An LED strip run's id, fixture id and show domain (`RIG_RUN_ID`, `seoul_show_runs.py:68`):
    /// `house.rigging.led_strip.%03d`.
    pub const LED_STRIP: &str = "house.rigging.led_strip";
    /// `HANGER_ID` (`seoul_production_rigtable.py:71`): `house.rigging.ring_hanger.%03d`.
    pub const RING_HANGER: &str = "house.rigging.ring_hanger";
    /// `SADDLE_ID_FORMAT` (`seoul_production_spines.py:100`): `house.rigging.hanger_saddle.%03d`.
    pub const HANGER_SADDLE: &str = "house.rigging.hanger_saddle";
    /// `NEW_RING_ID` (`seoul_production_rings.py:58`): `house.rigging.outer_annulus.%03d`.
    pub const OUTER_RING: &str = "house.rigging.outer_annulus";
    /// `NEW_HEAD_ID` (`seoul_production_rings.py:59`): `production.moving_head.%03d`.
    pub const HOUSE_HEAD: &str = "production.moving_head";
    /// `PYLON_ID` with the projector role (`seoul_production_laserrows.py:73`): `production.laser_projector.%03d`.
    pub const PYLON_LASER: &str = "production.laser_projector";
    /// `RING_ID` with the ring laser role (`seoul_production_laserrows.py:74`): `rigging.ring_laser.%03d`.
    pub const RING_LASER: &str = "rigging.ring_laser";
    /// `POST_ID` (`seoul_production_laserrows.py:75`): `house.production.laser_post.%03d`.
    pub const LASER_POST: &str = "house.production.laser_post";
    /// `HATCH_ID` (`seoul_production_compounds.py:144`): `house.production.riser_hatch.%03d`.
    pub const RISER_HATCH: &str = "house.production.riser_hatch";
    /// `WELL_GUARD_ID` (`seoul_production_compounds.py:145`): `house.production.riser_guard.%03d`.
    pub const RISER_GUARD: &str = "house.production.riser_guard";
}

/// The Meta components the client or the checks read.
pub mod component {
    /// A laser post's Meta role (`LASER_POST`, `seoul_production_rig.py:230`).
    pub const LASER_POST: &str = "laser_post";
    /// A PA ram's fixed bracket (`RAM_FIXED_BRACKET`, `seoul_production_rig.py:235`).
    pub const RAM_FIXED_BRACKET: &str = "pa_ram_fixed_bracket";
    /// Its sleeve (`RAM_SLEEVE`, `seoul_production_rig.py:236`).
    pub const RAM_SLEEVE: &str = "pa_ram_sleeve";
    /// Its rod (`RAM_ROD`, `seoul_production_rig.py:237`).
    pub const RAM_ROD: &str = "pa_ram_rod";
    /// Its ring bracket (`RAM_RING_BRACKET`, `seoul_production_rig.py:238`).
    pub const RAM_RING_BRACKET: &str = "pa_ram_ring_bracket";
    /// Every LED strip part's name and component (`PART_STRIP`, `seoul_production_strips.py:51`).
    pub const STRIP: &str = "Strip";
    /// A sensor's Meta role (`META_SENSOR`, `seoul_production_fixtures.py:118`).
    pub const SENSOR: &str = "sensor";
    /// A monitor's Meta role (`META_MONITOR`, `seoul_production_fixtures.py:119`).
    pub const MONITOR: &str = "monitor";
}

/// The model names.
pub mod model {
    /// The frame's model and every frame part's PlacementGroup (`PLACEMENT`, `seoul_production_rig.py:122`).
    pub const FRAME: &str = "Frame";
    /// `CHUNK_FOOTINGS` (`seoul_production_rig.py:218`).
    pub const FOOTINGS: &str = "Footings";
    /// `CHUNK_COLUMNS` (`seoul_production_rig.py:219`).
    pub const COLUMNS: &str = "Columns";
    /// `CHUNK_BEAMS` (`seoul_production_rig.py:220`).
    pub const BEAMS: &str = "Beams";
    /// `CHUNK_HANGERS` (`seoul_production_rig.py:222`).
    pub const HANGERS: &str = "Hangers";
    /// `CHUNK_RINGS` (`seoul_production_rig.py:225`).
    pub const RINGS: &str = "Rings";
    /// `CHUNK_CROSS` (`seoul_production_rig.py:226`).
    pub const CROSS_MEMBERS: &str = "CrossMembers";
    /// `CHUNK_PA` (`seoul_production_rig.py:227`).
    pub const PA_STEEL: &str = "PaSteel";
    /// `CHUNK_RING_LINES` (`seoul_production_rig.py:228`).
    pub const RING_LINES: &str = "RingLines";
    /// `CHUNK_LASER_POSTS` (`seoul_production_rig.py:229`).
    pub const LASER_POSTS: &str = "LaserPosts";
    /// A chunk past the first's separator (`CHUNK_SEP`, `seoul_production_rig.py:231`): `<stem>_<n>`.
    pub const CHUNK_SEP: &str = "_";
    /// `COMPOUND_NAME` (`seoul_production_compounds.py:141`): `Compound%02d`.
    pub const COMPOUND: &str = "Compound";
    /// `PLACEMENT` (`seoul_production_compounds.py:143`): a compound part's PlacementGroup, `compound.%02d`.
    pub const COMPOUND_PLACEMENT: &str = "compound";
    /// A compound's sub-models (`SUB`, `seoul_production_compounds.py:142`), in the Python's order.
    pub const COMPOUND_SUBS: [&str; 6] = ["Ground", "Fence", "Gate", "Cabinets", "Pylon", "Ladder"];
    /// The show rig's model (`RIG_MODEL`, `seoul_production_fixtures.py:102`): fixtures are `Rig/<group>/<BindingKey>`.
    pub const RIG: &str = "Rig";
    /// The LED strip runs' group model under the rig (`GROUP_MODEL`, `seoul_production_strips.py:50`).
    pub const LED: &str = "led";
    /// The sensors' and monitors' model (`SENSORS_MODEL`, `seoul_production_fixtures.py:103`).
    pub const SENSORS: &str = "Sensors";
    /// A moving head's pan model (`PAN_MODEL`, `seoul_production_fixtures.py:99`).
    pub const PAN: &str = "Pan";
    /// Its tilt model (`TILT_MODEL`, `seoul_production_fixtures.py:100`).
    pub const TILT: &str = "Tilt";
    /// A model path's separator.
    pub const PATH_SEP: &str = "/";
}

/// The model attributes, tags and attachments the client reads.
pub mod attr {
    /// `ATTR_ID` (`seoul_production_fixtures.py:107`).
    pub const FIXTURE_ID: &str = "FixtureId";
    /// `ATTR_FAMILY` (`seoul_production_fixtures.py:108`).
    pub const FIXTURE_FAMILY: &str = "FixtureFamily";
    /// `ATTR_GROUP` (`seoul_production_fixtures.py:109`).
    pub const FIXTURE_GROUP: &str = "FixtureGroup";
    /// `ATTR_SECTOR` (`seoul_production_fixtures.py:110`).
    pub const FIXTURE_SECTOR: &str = "FixtureSector";
    /// `PIVOT_ATTR` (`seoul_production_fixtures.py:98`).
    pub const PIVOT: &str = "Pivot";
    /// `ATT_ORIGIN` (`seoul_production_fixtures.py:113`).
    pub const ORIGIN: &str = "Origin";
    /// `ATT_END` (`seoul_production_fixtures.py:114`).
    pub const END: &str = "End";
    /// `ATT_TARGET` (`seoul_production_fixtures.py:115`): `Target<n>`.
    pub const TARGET: &str = "Target";
    /// `NON_SHOW_TAG` (`seoul_production_fixtures.py:104`).
    pub const NON_SHOW_TAG: &str = "SeoulNonShow";
    /// `RAM_ATTR_SPAN` (`seoul_production_rig.py:240`).
    pub const PA_RAM_SPAN: &str = "PaRamSpan";
    /// `RAM_ATTR_RING` (`seoul_production_rig.py:241`).
    pub const PA_RAM_RING: &str = "PaRamRing";
}

/// `<stem>.<n:03>`: a three-digit numbered id (`RISER_ID`, `GATE_ID`, `WASH_ID`, `LED_ID` and the rest).
#[must_use]
pub fn numbered(stem: &str, n: u32) -> String {
    format!("{stem}{ID_SEP}{n:03}")
}

/// `house.stage.platform_reveal.<n:02>` (`REVEAL_ID`).
#[must_use]
pub fn reveal_id(n: u32) -> String {
    format!("{}{ID_SEP}{n:02}", source::REVEAL)
}

/// `Compound<n:02>` (`COMPOUND_NAME`).
#[must_use]
pub fn compound_model(n: u32) -> String {
    format!("{}{n:02}", model::COMPOUND)
}

/// `compound.<n:02>` (`PLACEMENT`).
#[must_use]
pub fn compound_placement(n: u32) -> String {
    format!("{}{ID_SEP}{n:02}", model::COMPOUND_PLACEMENT)
}

/// A frame chunk's model: the stem for the first, `<stem>_<n>` past it (`n` from 2).
#[must_use]
pub fn chunk_model(stem: &str, n: u32) -> String {
    if n <= 1 {
        stem.to_owned()
    } else {
        format!("{stem}{}{n}", model::CHUNK_SEP)
    }
}

/// A fixture's model path, `Rig/<group>/<BindingKey>`.
#[must_use]
pub fn fixture_model(group: &str, binding_key: &str) -> String {
    let sep = model::PATH_SEP;
    format!("{}{sep}{group}{sep}{binding_key}", model::RIG)
}

/// A beam target attachment's name, `Target<n>`.
#[must_use]
pub fn target(n: u32) -> String {
    format!("{}{n}", attr::TARGET)
}
