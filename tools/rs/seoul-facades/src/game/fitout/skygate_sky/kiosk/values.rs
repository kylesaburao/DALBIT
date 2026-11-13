//! The tea kiosk's house values: the drinks cart's (`studio/build/Build/Service.luau` `Service.cart` and
//! `cartLayout`), its fridges' (`Fitout.vitrine`), its stools' (`Furniture.stool` "counter") and its props' (the
//! terrace's cart props, `Build/init.luau`), each read from its Kit or Plan path, with the fingerprint of their text.

use cache::{Fingerprint, FingerprintBuilder};
use kit::{Kit, KitError};

/// Kit's table of Plan.
const PLAN: &str = "Plan";
/// Kit's table of Detail.
const DETAIL: &str = "Detail";
/// The fingerprint domain of the kiosk's values.
const DOMAIN: &str = "seoul-facades.game.fitout.skygate_sky.kiosk";
/// The Luau list indices of a plan rect's four numbers.
const RECT: [&str; 4] = ["1", "2", "3", "4"];

/// Reads Kit's numbers, fingerprinting each path's text.
struct Reader<'a> {
    kit: &'a Kit,
    print: FingerprintBuilder,
}

impl Reader<'_> {
    fn number(&mut self, path: &[&str]) -> Result<f64, KitError> {
        let print = std::mem::replace(&mut self.print, FingerprintBuilder::new(DOMAIN));
        self.print = print.fingerprint(&self.kit.fingerprint(path)?);
        self.kit.number(path)
    }

    /// The first `N` numbers of the list at `table.name`.
    fn list<const N: usize>(&mut self, table: &str, name: &str) -> Result<[f64; N], KitError> {
        let mut out = [0.0; N];
        for (v, i) in out.iter_mut().zip(RECT) {
            *v = self.number(&[table, name, i])?;
        }
        Ok(out)
    }
}

/// Declares a struct of numbers and its reader, each field from `table.KEY`.
macro_rules! numbers {
    ($(#[$m:meta])* $name:ident in $table:ident { $($(#[$fm:meta])* $field:ident = $key:literal,)* }) => {
        $(#[$m])*
        #[derive(Clone, Copy, Debug, PartialEq)]
        pub struct $name {
            $($(#[$fm])* pub $field: f64,)*
        }

        impl $name {
            fn read(r: &mut Reader<'_>) -> Result<Self, KitError> {
                Ok(Self { $($field: r.number(&[$table, $key])?,)* })
            }
        }
    };
}

numbers! {
    /// Plan's numbers the cart reads.
    CartPlan in PLAN {
        /// The main floor's plan z, the cart's floor.
        z_main = "Z_MAIN",
        /// A counter's top over its floor.
        counter_z = "COUNTER_Z",
        /// A footrest's top over its floor.
        footrest_z = "FOOTREST_Z",
        /// A bar stool's seat over its floor.
        bar_seat_z = "BAR_SEAT_Z",
        /// The stools' pitch along the counter.
        stool_pitch = "STOOL_PITCH",
        /// A stool's half width.
        stool_half = "STOOL_HALF",
        /// A chair's seat over its floor (a footrest under a stool's sitter).
        seat_z = "SEAT_Z",
        /// A standing avatar's height.
        avatar_h = "AVATAR_H",
        /// The guest stools' plan x.
        stool_x = "CART_STOOL_X",
    }
}

numbers! {
    /// The cart's own Detail values (`Kit.Detail.CART_*`).
    Cart in DETAIL {
        /// The canopy frame's faces in from the cart's rect.
        frame_in = "CART_FRAME_IN",
        /// The gables' section.
        post = "CART_POST",
        /// The rails' section.
        rail = "CART_RAIL",
        /// The eaves over a standing head.
        headroom = "CART_HEADROOM",
        /// The ridge over the eaves.
        rise = "CART_RISE",
        /// The canopy past the frame.
        canopy_over = "CART_CANOPY_OVER",
        /// The valances' depth.
        valance_h = "CART_VALANCE_H",
        /// The posts' collars over the floor.
        collar_z = "CART_COLLAR_Z",
        /// A collar's height.
        collar_h = "CART_COLLAR_H",
        /// The top past the body on the guest side.
        overhang = "CART_OVERHANG",
        /// The top's thickness.
        top_t = "CART_TOP_T",
        /// The top's brass edge's width.
        edge = "CART_EDGE",
        /// The top's lip past the body and the fridges.
        top_over = "CART_TOP_OVER",
        /// A fridge's depth along the counter.
        fridge_d = "CART_FRIDGE_D",
        /// A fridge's base.
        fridge_base = "CART_FRIDGE_BASE",
        /// A fridge's shelves.
        fridge_shelves = "CART_FRIDGE_SHELVES",
        /// Rows of jars on each tier.
        fridge_rows = "CART_FRIDGE_ROWS",
        /// The ware in a row on the counter.
        ware = "CART_WARE",
        /// An urn's radius.
        urn_r = "CART_URN_R",
        /// An urn's body height.
        urn_h = "CART_URN_H",
        /// An urn's foot ring.
        urn_foot = "CART_URN_FOOT",
        /// An urn's lid.
        urn_lid_h = "CART_URN_LID_H",
        /// An urn lid's knob.
        urn_knob = "CART_URN_KNOB",
        /// The tap's reach.
        tap_l = "CART_TAP_L",
        /// The tap's section.
        tap_w = "CART_TAP_W",
        /// The tap over the urn's foot.
        tap_z = "CART_TAP_Z",
        /// The drip tray across.
        drip_w = "CART_DRIP_W",
        /// The drip tray's thickness.
        drip_t = "CART_DRIP_T",
        /// The pot's radius.
        pot_r = "CART_POT_R",
        /// The pot's height.
        pot_h = "CART_POT_H",
        /// The pot's band.
        pot_band = "CART_POT_BAND",
        /// The pot's surface.
        broth_t = "CART_BROTH_T",
        /// The ladle's radius.
        ladle_r = "CART_LADLE_R",
        /// The ladle's run.
        ladle_l = "CART_LADLE_L",
        /// The ladle's rise.
        ladle_rise = "CART_LADLE_RISE",
        /// The canopy light's carrier under the ridge.
        light_drop = "CART_LIGHT_DROP",
        /// The upturned glasses on the tray.
        glasses = "CART_GLASSES",
        /// The glasses' tray's side.
        glass_tray = "CART_GLASS_TRAY",
    }
}

numbers! {
    /// The fit-out's shared Detail values the cart's body, fridges and frame read (`Fitout.block`, `footRail`,
    /// `vitrine`).
    Fit in DETAIL {
        /// A kick's set-back.
        kick_d = "KICK_D",
        /// A kick's height.
        kick_h = "KICK_H",
        /// A brass line's height.
        brass_line = "BRASS_LINE",
        /// A brass line's projection.
        brass_line_d = "BRASS_LINE_D",
        /// A foot rail's section.
        foot_rail = "FOOT_RAIL",
        /// A foot rail's centre off its face.
        foot_rail_set = "FOOT_RAIL_SET",
        /// A vitrine's cap.
        vitrine_cap_h = "VITRINE_CAP_H",
        /// A back panel's thickness.
        back_t = "BACK_T",
        /// A mullion's width.
        mullion = "MULLION",
        /// Glass's thickness.
        glass_t = "GLASS_T",
        /// A shelf's thickness.
        shelf_t = "WALL_SHELF_T",
        /// A glow strip's width.
        glow_w = "GLOW_W",
        /// A glow strip's thickness.
        diffuser_t = "DIFFUSER_T",
        /// A sabot's height.
        sabot_h = "SABOT_H",
        /// A collar's projection.
        collar_d = "COLLAR_D",
        /// Fabric's thickness.
        fabric_t = "FABRIC_T",
        /// The coplanar set-back.
        coplanar_set = "COPLANAR_SET",
        /// A hidden light carrier's side.
        carrier_t = "CARRIER_T",
    }
}

numbers! {
    /// The counter stool's Detail values (`Furniture.stool` "counter").
    Stool in DETAIL {
        /// The cushion's height.
        cushion_h = "STOOL_CUSHION_H",
        /// The cushion's top panel.
        panel_t = "PANEL_T",
        /// A welt's projection.
        welt_d = "WELT_D",
        /// A welt's height.
        welt_h = "WELT_H",
        /// The legs' inset under the seat.
        leg_inset = "STOOL_LEG_INSET",
        /// A leg's section at its top.
        leg = "STOOL_LEG",
        /// A leg's section at its foot.
        leg_foot = "STOOL_LEG_FOOT",
        /// The seat pan.
        pan_t = "STOOL_PAN_T",
        /// The aprons' depth.
        apron_h = "STOOL_APRON_H",
        /// The legs' splay.
        splay = "STOOL_SPLAY",
        /// A leg's sections.
        segs = "STOOL_POST_SEGS",
        /// A stretcher's section.
        stretcher = "STRETCHER",
    }
}

numbers! {
    /// The props' Detail values (`Props.bottle`, `tumbler`, `tray`).
    Props in DETAIL {
        /// Jars along a fridge's row.
        pitch = "CASE_BOTTLE_PITCH",
        /// A jar's body radius.
        jar_r = "BOTTLE_R",
        /// A jar's body height.
        jar_h = "BOTTLE_H",
        /// A jar's neck radius.
        neck_r = "NECK_R",
        /// A jar's neck height.
        neck_h = "NECK_H",
        /// A tray's thickness.
        tray_t = "TRAY_T",
        /// A tumbler's radius.
        tumbler_r = "TUMBLER_R",
        /// A tumbler's height.
        tumbler_h = "TUMBLER_H",
    }
}

/// Every value the kiosk reads.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct KioskValues {
    /// `Plan.CART_RECT`: the cart's footprint (x0, y0, x1, y1).
    pub rect: [f64; 4],
    /// `Plan.CART_COUNTER`: the counter's top.
    pub counter: [f64; 4],
    /// `Plan.CART_Y`: the stools' run along the counter.
    pub stools_y: [f64; 2],
    /// `Plan.CART_BAR_POST`: the bartender's post (x, y) and the yaw it faces (`Kit.yaw` degrees).
    pub post: [f64; 3],
    /// `Plan.CART_BAR_PICKUP`: its pickup (x, y).
    pub pickup: [f64; 2],
    /// Plan's numbers.
    pub plan: CartPlan,
    /// The cart's own.
    pub cart: Cart,
    /// The shared fit-out values.
    pub fit: Fit,
    /// The stools'.
    pub stool: Stool,
    /// The props'.
    pub props: Props,
}

impl KioskValues {
    /// Reads them from `kit`, with the fingerprint of their text.
    pub fn read(kit: &Kit) -> Result<(Self, Fingerprint), KitError> {
        let mut r = Reader {
            kit,
            print: FingerprintBuilder::new(DOMAIN),
        };
        let values = Self {
            rect: r.list(PLAN, "CART_RECT")?,
            counter: r.list(PLAN, "CART_COUNTER")?,
            stools_y: r.list(PLAN, "CART_Y")?,
            post: r.list(PLAN, "CART_BAR_POST")?,
            pickup: r.list(PLAN, "CART_BAR_PICKUP")?,
            plan: CartPlan::read(&mut r)?,
            cart: Cart::read(&mut r)?,
            fit: Fit::read(&mut r)?,
            stool: Stool::read(&mut r)?,
            props: Props::read(&mut r)?,
        };
        Ok((values, r.print.finish()))
    }
}
