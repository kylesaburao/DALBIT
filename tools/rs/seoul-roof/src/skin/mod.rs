//! The skin (layer 3, package P15). Per lobe its domain ([`domain`]: decision 3, through [`crate::tower_offset`]) and
//! courses ([`courses`]); a strip laid ([`laying`]: [`strip`], [`stretch`], [`chain`], [`plate`], [`piece`],
//! [`corner`], [`cells`]) split at the crest seams ([`seam`], decision 4) with their joint strips ([`crest`]), its
//! plates lifted once over the keep-outs ([`lift`], decision 5) into parts ([`part`]); the low and high courses by rib
//! bay ([`bay`], nodes [`lay`]), the spine caps and crown cap ([`capping`], [`crown`], nodes [`caps`]); each element's
//! rows and `skin-inner` keep-outs ([`emit`]); the head joints' verdict ([`accept`]). The skin's values are in
//! [`consts`].

pub mod accept;
pub mod bay;
pub mod capping;
pub mod caps;
pub mod cells;
pub mod chain;
pub mod consts;
pub mod corner;
pub mod courses;
pub mod crest;
pub mod crown;
pub mod domain;
pub mod emit;
pub mod lay;
pub mod laying;
pub mod lift;
pub mod part;
pub mod piece;
pub mod plate;
pub mod seam;
pub mod stretch;
pub mod strip;
