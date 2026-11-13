//! The hall's Kit values ([`HallValues`]): README section 4's clearances, and the house's mega-column (`Structure.luau`
//! `megaColumn`) and tile field (`Surfaces.luau` `tileField`) values the package reads, each from its Kit path, read once a run through the
//! package's [`super::super::Package::read`].

use cache::{Fingerprint, FingerprintBuilder};
use kit::{Kit, KitError};

use super::super::ReadValues;

/// The fingerprint domain of the hall's Kit values.
const DOMAIN: &str = "seoul-facades.game.fitout.gust_lobby";

/// `Kit.Plan.COL_R`.
const COL_R: [&str; 2] = ["Plan", "COL_R"];
/// `Kit.Plan.CLEAR_PRIMARY`.
const CLEAR_PRIMARY: [&str; 2] = ["Plan", "CLEAR_PRIMARY"];
/// `Kit.Plan.CLEAR_AISLE`.
const CLEAR_AISLE: [&str; 2] = ["Plan", "CLEAR_AISLE"];
/// `Kit.Plan.CLEAR_COLUMN`.
const CLEAR_COLUMN: [&str; 2] = ["Plan", "CLEAR_COLUMN"];
/// `Kit.Plan.PAVING`.
const PAVING: [&str; 2] = ["Plan", "PAVING"];
/// `Kit.Detail.BAND`.
const BAND: [&str; 2] = ["Detail", "BAND"];
/// `Kit.Detail.TONE`.
const TONE: [&str; 2] = ["Detail", "TONE"];
/// `Kit.Detail.RECESS`.
const RECESS: [&str; 2] = ["Detail", "RECESS"];
/// `Kit.Detail.RING_H`.
const RING_H: [&str; 2] = ["Detail", "RING_H"];
/// `Kit.Detail.JOINT`.
const JOINT: [&str; 2] = ["Detail", "JOINT"];
/// `Kit.Detail.FINISH_T`.
const FINISH_T: [&str; 2] = ["Detail", "FINISH_T"];
/// `Kit.Detail.TILE_TONE`.
const TILE_TONE: [&str; 2] = ["Detail", "TILE_TONE"];

/// The hall's Kit values, studs (tones in RGB steps).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct HallValues {
    /// `Plan.CLEAR_PRIMARY`: a primary route's clear width.
    pub clear_primary: f64,
    /// `Plan.CLEAR_AISLE`: an aisle's clear width, the least a zone is reached at.
    pub clear_aisle: f64,
    /// `Plan.CLEAR_COLUMN`: the clearance kept round a column.
    pub clear_column: f64,
    /// `Plan.COL_R`: a mega-column's radius.
    pub col_r: f64,
    /// `Detail.BAND`: a board-formed concrete band's height, about.
    pub band: f64,
    /// `Detail.TONE`: the tone step between alternate bands.
    pub tone: i64,
    /// `Detail.RECESS`: how far a column's ring stands proud.
    pub recess: f64,
    /// `Detail.RING_H`: a column ring's height.
    pub ring_h: f64,
    /// `Plan.PAVING`: a floor tile's side.
    pub paving: f64,
    /// `Detail.JOINT`: the joint between tiles.
    pub joint: f64,
    /// `Detail.FINISH_T`: a floor finish's thickness over the slab.
    pub finish_t: f64,
    /// `Detail.TILE_TONE`: a tile's tone range, either way.
    pub tile_tone: i64,
}

impl HallValues {
    /// Reads them from `kit`, with the fingerprint of their text.
    pub fn read(kit: &Kit) -> Result<(Self, Fingerprint), KitError> {
        let paths = [
            CLEAR_PRIMARY,
            CLEAR_AISLE,
            CLEAR_COLUMN,
            COL_R,
            PAVING,
            BAND,
            TONE,
            RECESS,
            RING_H,
            JOINT,
            FINISH_T,
            TILE_TONE,
        ];
        let mut print = FingerprintBuilder::new(DOMAIN);
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let values = Self {
            clear_primary: kit.number(&CLEAR_PRIMARY)?,
            clear_aisle: kit.number(&CLEAR_AISLE)?,
            clear_column: kit.number(&CLEAR_COLUMN)?,
            col_r: kit.number(&COL_R)?,
            band: kit.number(&BAND)?,
            tone: step(kit.number(&TONE)?),
            recess: kit.number(&RECESS)?,
            ring_h: kit.number(&RING_H)?,
            paving: kit.number(&PAVING)?,
            joint: kit.number(&JOINT)?,
            finish_t: kit.number(&FINISH_T)?,
            tile_tone: step(kit.number(&TILE_TONE)?),
        };
        Ok((values, print.finish()))
    }
}

/// A tone step as the finish keys write it (a whole RGB step; Kit's are whole numbers).
fn step(v: f64) -> i64 {
    v.round() as i64
}

/// The package's [`super::super::Package::read`]: its values, boxed.
pub fn read(kit: &Kit) -> ReadValues {
    let (values, print) = HallValues::read(kit)?;
    Ok((Box::new(values), print))
}
