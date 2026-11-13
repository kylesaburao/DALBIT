//! The compounds (package PR1, `seoul_production_compounds.py`): each compound's `Compounds` row ([`table`]), its
//! floor items as keep-outs ([`floor`], layer 1) and its `Compound%02d` model rows ([`rows`], layer 4), written by
//! sub-model ([`ground`], [`fence`], [`cabinets`], [`pylon`], [`ladder`], [`gate`]) through one writer ([`writer`]) over
//! the shared plan geometry ([`plan`], [`pieces`]); every name and detail value in [`detail`].

pub mod cabinets;
pub mod detail;
pub mod fence;
pub mod floor;
pub mod gate;
pub mod ground;
pub mod ladder;
pub mod pieces;
pub mod plan;
pub mod pylon;
pub mod rows;
pub mod table;
pub mod writer;
