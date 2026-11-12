//! The skin (layer 3, package P15): per lobe its domain ([`domain`]) and courses ([`courses`]), the strips laid
//! ([`laying`]: [`strip`], [`stretch`], [`chain`], [`plate`], [`piece`], [`corner`], split at the crest seams of
//! [`seam`]) into parts ([`part`]), the low and high plates by bay ([`lay`]; keep-outs `skin-inner`), and the spine
//! caps and crown cap ([`caps`], [`crown`]). The skin's values are in [`consts`].

pub mod caps;
pub mod chain;
pub mod consts;
pub mod corner;
pub mod courses;
pub mod crown;
pub mod domain;
pub mod lay;
pub mod laying;
pub mod part;
pub mod piece;
pub mod plate;
pub mod seam;
pub mod stretch;
pub mod strip;
