//! The study's material keys: every key the three towers' exports hold (boxes, triangles and blobs), plus `glass`,
//! which the glass prisms open in every tower and leave empty (their faces go to `glass0` to `glass2`). The study's
//! `MAT` table (html line 1104) gives each its look; the lowering maps each to a game finish.

use super::named_enum;

named_enum! {
    /// One study material key.
    pub enum Mat {
        /// The Sky Garden's azalea shrubs (park blobs).
        Azalea => "azalea",
        /// The Sky Garden's bamboo (park boxes and blobs).
        Bamboo => "bamboo",
        /// Balustrade glass (the park's and terraces' guards).
        Bglass => "bglass",
        /// Dark steel: frames, blades, lattice.
        Bronze => "bronze",
        /// The park's umbrella canopies (blobs).
        Canopy => "canopy",
        /// Dark metal: louvres and the loggias' frames and recesses.
        Dark => "dark",
        /// The tiled eaves (giwa).
        Giwa => "giwa",
        /// The glass prisms' own key, always empty: their faces take [`Mat::Glass0`] to [`Mat::Glass2`].
        Glass => "glass",
        /// Glass over the busiest, warmest lit-room texture (low down).
        Glass0 => "glass0",
        /// Glass over the middle lit-room texture.
        Glass1 => "glass1",
        /// Glass over the sparsest, palest lit-room texture (high up).
        Glass2 => "glass2",
        /// Plain dark glass with no rooms (insets, NEEDLE's fin-flank quads, the lintel's glass).
        GlassBox => "glassBox",
        /// Planting: the trees' canopies and the park's greens.
        Green => "green",
        /// Hanji screens, lit warm.
        Hanji => "hanji",
        /// The park's lawns.
        Lawn => "lawn",
        /// The white light lines on lips and chamfers.
        Line => "line",
        /// The Sky Garden's maples (park blobs).
        Maple => "maple",
        /// Oak: bands, eaves' tiers, frames.
        Oak => "oak",
        /// Paving: the park's paths and forecourts.
        Pave => "pave",
        /// The Sky Garden's pines (park blobs).
        Pine => "pine",
        /// Light rails and handrails.
        Rail => "rail",
        /// The Sky Garden's rocks (park boxes and blobs).
        Rock => "rock",
        /// The seals' red block.
        Seal => "seal",
        /// The tower's signature metal on NEEDLE's finial.
        SigAbronze => "sig_abronze",
        /// The tower's signature metal where the study draws bronze.
        SigBronze => "sig_bronze",
        /// The tower's signature metal where the study draws dark metal.
        SigDark => "sig_dark",
        /// The tower's signature metal where the study draws rail.
        SigRail => "sig_rail",
        /// The soffits under the bands and the lintel.
        Soffit => "soffit",
        /// Smooth light-grey concrete, the stadium's.
        Stone => "stone",
        /// The Sky Garden's tree trunks (park boxes).
        Trunk => "trunk",
        /// Warm glowing panels (GUST's junction storey).
        Warm => "warm",
        /// The Sky Garden's water.
        Water => "water",
        /// The seals' white grid, standing in for their strokes.
        White => "white",
    }
}
