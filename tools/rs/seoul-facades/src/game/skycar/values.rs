//! The names the bays write for the runtime that finds them, each read from the constants table that runtime reads
//! (Kit, or sky-car's `SkyCarNames` where Kit holds no copy), never written in the crate (`docs/detail-notes/68/
//! runtime.md` "Pads"; `proposals.md` (a), (b), (c) and (d)):
//!
//! - **Pads:** each a tagged Attachment ([`Values::pad_tag`]) with its bay's key, its bay's name and its role;
//! - **edge lights:** each pad's lights tagged [`Values::pad_light_tag`], with its bay, its pad's role and its pad's
//!   number;
//! - **posts:** the bay stand's and the bar's staff posts, tagged [`Values::post_tag`], with the bay and the role
//!   Life posts there: the bay host's (`Kit.Npc.SkyCar.HostRole`) and the bars' bartender's
//!   (`Kit.Food.Kitchen.Bar.Role`), the two LifeSkyCar matches its posts by;
//! - **the desk site:** on the stand's tablet, tagged `Kit.Party.Desks.Tag` with its key `Kit.Party.Desks.SkyCar`;
//! - **the bar's tablet place:** `Kit.SkyCar.Bar`'s place, key and name, its MENU title;
//! - **the stand boxes:** each deck's walking top, tagged `Kit.Updraft.StandTag`;
//! - **the bar stools' Seats:** each `Kit.Detail.SEAT_T` thick.
//!
//! [`Values::read`] reads them with the fingerprint of every entry read, so the bays' elements rebuild when one
//! changes.

use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};
use kit::{Kit, KitError};

/// sky-car's names module, repo-relative (`ReplicatedStorage.DalbitSkyCar.SkyCarNames`).
pub const SKY_CAR_NAMES: &str = "studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau";
/// The names module's name in messages.
const SKY_CAR_NAMES_NAME: &str = "SkyCarNames";
/// The fingerprint domain of the values.
const DOMAIN: &str = "seoul-facades.game.skycar.values";

/// One bay's own values: its key and its name.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BayNames {
    /// The bay's key (`Bay`).
    pub key: String,
    /// Its name in the prompt and the HUD, upper case (`BayName`).
    pub name: String,
}

/// The names the bays write (module doc).
#[derive(Clone, Debug, PartialEq)]
pub struct Values {
    /// MOONLIGHT's bay: `Kit.Npc.SkyCar.HouseBay`, named by the house's wordmark (`Kit.Loading.Latin`).
    pub moonlight: BayNames,
    /// The Sky Garden's: `Kit.Npc.SkyCar.ParkBay`, named `Kit.SkyGarden.Name.en`.
    pub sky_garden: BayNames,
    /// `Kit.SkyCar.Names.PadTag`.
    pub pad_tag: String,
    /// `Kit.SkyCar.Names.PostTag`.
    pub post_tag: String,
    /// `Kit.SkyCar.Names.BayAttribute`.
    pub bay_attr: String,
    /// `Kit.SkyCar.Names.RoleAttribute`.
    pub role_attr: String,
    /// `SkyCarNames.Attr.BayName`.
    pub bay_name_attr: String,
    /// `SkyCarNames.Attr.Pad`: a pad light's pad number.
    pub pad_attr: String,
    /// `SkyCarNames.Role.Home`.
    pub home: String,
    /// `SkyCarNames.Role.Arrival`.
    pub arrival: String,
    /// `Kit.SkyCar.PadLightTag`.
    pub pad_light_tag: String,
    /// The stand's post's role (`Kit.Npc.SkyCar.HostRole`) and the bar's (`Kit.Food.Kitchen.Bar.Role`).
    pub stand_role: String,
    /// See [`Values::stand_role`].
    pub bar_role: String,
    /// `Kit.Party.Desks.Tag`.
    pub desk_tag: String,
    /// `Kit.Party.Desks.KeyAttribute`.
    pub desk_attr: String,
    /// `Kit.Party.Desks.SkyCar`.
    pub desk_key: String,
    /// `Kit.SkyCar.Bar.Place`.
    pub bar_place: String,
    /// `Kit.SkyCar.Bar.Key`.
    pub bar_key: String,
    /// `Kit.SkyCar.Bar.Name`, the bar's MENU title (`Kit.Food.Menu.PlaceNames`' for its place).
    pub bar_title: String,
    /// `Kit.Updraft.StandTag`.
    pub stand_tag: String,
    /// `Kit.Npc.AisleGap`: how far behind the stand its host stands.
    pub aisle_gap: f64,
    /// `Kit.Detail.SEAT_T`: a bar stool's Seat's thickness.
    pub seat_t: f64,
}

/// Paths into Kit.
const HOUSE_BAY: [&str; 3] = ["Npc", "SkyCar", "HouseBay"];
const PARK_BAY: [&str; 3] = ["Npc", "SkyCar", "ParkBay"];
const HOST_ROLE: [&str; 3] = ["Npc", "SkyCar", "HostRole"];
const BAR_ROLE: [&str; 4] = ["Food", "Kitchen", "Bar", "Role"];
const WORDMARK: [&str; 2] = ["Loading", "Latin"];
const GARDEN_NAME: [&str; 3] = ["SkyGarden", "Name", "en"];
const PAD_TAG: [&str; 3] = ["SkyCar", "Names", "PadTag"];
const POST_TAG: [&str; 3] = ["SkyCar", "Names", "PostTag"];
const BAY_ATTR: [&str; 3] = ["SkyCar", "Names", "BayAttribute"];
const ROLE_ATTR: [&str; 3] = ["SkyCar", "Names", "RoleAttribute"];
const PAD_LIGHT_TAG: [&str; 2] = ["SkyCar", "PadLightTag"];
const DESK_TAG: [&str; 3] = ["Party", "Desks", "Tag"];
const DESK_ATTR: [&str; 3] = ["Party", "Desks", "KeyAttribute"];
const DESK_KEY: [&str; 3] = ["Party", "Desks", "SkyCar"];
const BAR_PLACE: [&str; 3] = ["SkyCar", "Bar", "Place"];
const BAR_KEY: [&str; 3] = ["SkyCar", "Bar", "Key"];
const BAR_TITLE: [&str; 3] = ["SkyCar", "Bar", "Name"];
const STAND_TAG: [&str; 2] = ["Updraft", "StandTag"];
const AISLE_GAP: [&str; 2] = ["Npc", "AisleGap"];
const SEAT_T: [&str; 2] = ["Detail", "SEAT_T"];
/// Paths into SkyCarNames.
const BAY_NAME_ATTR: [&str; 2] = ["Attr", "BayName"];
const PAD_ATTR: [&str; 2] = ["Attr", "Pad"];
const HOME: [&str; 2] = ["Role", "Home"];
const ARRIVAL: [&str; 2] = ["Role", "Arrival"];

/// Reads strings from one module, folding each entry's fingerprint into one print.
struct Reader<'a> {
    module: &'a Kit,
    print: FingerprintBuilder,
}

impl Reader<'_> {
    fn text(&mut self, path: &[&str]) -> Result<String, KitError> {
        let print = std::mem::replace(&mut self.print, FingerprintBuilder::new(DOMAIN));
        self.print = print.fingerprint(&self.module.fingerprint(path)?);
        Ok(self.module.str(path)?.to_owned())
    }
}

impl Values {
    /// The values, read from Kit and SkyCarNames in `repo`, with their fingerprint.
    pub fn read(kit: &Kit, repo: &Path) -> Result<(Self, Fingerprint), KitError> {
        let names = Kit::load_module(repo, SKY_CAR_NAMES, SKY_CAR_NAMES_NAME)?;
        let mut k = Reader {
            module: kit,
            print: FingerprintBuilder::new(DOMAIN),
        };
        let bar_place = k.text(&BAR_PLACE)?;
        let mut values = Self {
            moonlight: BayNames {
                key: k.text(&HOUSE_BAY)?,
                name: k.text(&WORDMARK)?,
            },
            sky_garden: BayNames {
                key: k.text(&PARK_BAY)?,
                name: k.text(&GARDEN_NAME)?,
            },
            pad_tag: k.text(&PAD_TAG)?,
            post_tag: k.text(&POST_TAG)?,
            bay_attr: k.text(&BAY_ATTR)?,
            role_attr: k.text(&ROLE_ATTR)?,
            bay_name_attr: String::new(),
            pad_attr: String::new(),
            home: String::new(),
            arrival: String::new(),
            pad_light_tag: k.text(&PAD_LIGHT_TAG)?,
            stand_role: k.text(&HOST_ROLE)?,
            bar_role: k.text(&BAR_ROLE)?,
            desk_tag: k.text(&DESK_TAG)?,
            desk_attr: k.text(&DESK_ATTR)?,
            desk_key: k.text(&DESK_KEY)?,
            bar_key: k.text(&BAR_KEY)?,
            bar_title: k.text(&BAR_TITLE)?,
            bar_place,
            stand_tag: k.text(&STAND_TAG)?,
            aisle_gap: kit.number(&AISLE_GAP)?,
            seat_t: kit.number(&SEAT_T)?,
        };
        k.print = k.print.fingerprint(&kit.fingerprint(&AISLE_GAP)?);
        k.print = k.print.fingerprint(&kit.fingerprint(&SEAT_T)?);
        let mut n = Reader {
            module: &names,
            print: k.print,
        };
        values.bay_name_attr = n.text(&BAY_NAME_ATTR)?;
        values.pad_attr = n.text(&PAD_ATTR)?;
        values.home = n.text(&HOME)?;
        values.arrival = n.text(&ARRIVAL)?;
        Ok((values, n.print.finish()))
    }
}
