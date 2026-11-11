//! [`Node`], an element: its id, kind, code and parameter fingerprints, ordered inputs and pure build function; the
//! [`BuildInputs`] its function reads, and the [`BuildError`] it may return.

use std::collections::BTreeMap;
use std::fmt;
use std::sync::Arc;

use cache::Fingerprint;
use serde::de::DeserializeOwned;

use crate::codec::{CodecError, Output, decode};
use crate::id::{InputId, NodeId, SourceId};

/// A node's build function: pure, reading only its declared inputs.
pub type BuildFn = Arc<dyn Fn(&BuildInputs) -> Result<Output, BuildError> + Send + Sync>;

/// One element of the graph.
#[derive(Clone)]
pub struct Node {
    id: NodeId,
    kind: &'static str,
    code: Fingerprint,
    params: Fingerprint,
    inputs: Vec<InputId>,
    build: BuildFn,
}

impl Node {
    /// A node: `kind` names its build function, `code` is the code hash of the crates that shape its output (the
    /// caller's `CODE_HASH`), `params` the fingerprint of its parameters (built with
    /// [`cache::FingerprintBuilder`]), `inputs` the nodes and sources it reads, in the order their hashes enter its
    /// fingerprint.
    pub fn new(
        id: NodeId,
        kind: &'static str,
        code: Fingerprint,
        params: Fingerprint,
        inputs: Vec<InputId>,
        build: impl Fn(&BuildInputs) -> Result<Output, BuildError> + Send + Sync + 'static,
    ) -> Self {
        Self {
            id,
            kind,
            code,
            params,
            inputs,
            build: Arc::new(build),
        }
    }

    /// The node's id.
    pub fn id(&self) -> &NodeId {
        &self.id
    }

    /// The build function's name.
    pub fn kind(&self) -> &'static str {
        self.kind
    }

    /// The code fingerprint.
    pub fn code(&self) -> &Fingerprint {
        &self.code
    }

    /// The parameters' fingerprint.
    pub fn params(&self) -> &Fingerprint {
        &self.params
    }

    /// The inputs, in declared order.
    pub fn inputs(&self) -> &[InputId] {
        &self.inputs
    }

    /// The build function.
    pub fn build_fn(&self) -> &BuildFn {
        &self.build
    }
}

impl fmt::Debug for Node {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Node")
            .field("id", &self.id)
            .field("kind", &self.kind)
            .field("inputs", &self.inputs)
            .finish_non_exhaustive()
    }
}

/// What a node's build function reads: the encoded value of each declared input, by id.
#[derive(Debug, Clone, Default)]
pub struct BuildInputs {
    values: BTreeMap<InputId, Arc<[u8]>>,
}

impl BuildInputs {
    /// Inputs with these values (the executor makes them; tests of a build function may too).
    pub fn new(values: BTreeMap<InputId, Arc<[u8]>>) -> Self {
        Self { values }
    }

    /// The encoded bytes of a declared input; an undeclared one is [`BuildError::Undeclared`].
    pub fn bytes(&self, id: &InputId) -> Result<&[u8], BuildError> {
        self.values
            .get(id)
            .map(|bytes| &bytes[..])
            .ok_or_else(|| BuildError::Undeclared(id.clone()))
    }

    /// A declared input decoded as a `T`.
    pub fn get<T: DeserializeOwned>(&self, id: &InputId) -> Result<T, BuildError> {
        decode(self.bytes(id)?).map_err(|error| BuildError::Input {
            input: id.clone(),
            error,
        })
    }

    /// A declared node input's output decoded as a `T`.
    pub fn node<T: DeserializeOwned>(&self, id: &NodeId) -> Result<T, BuildError> {
        self.get(&InputId::Node(id.clone()))
    }

    /// A declared source input's value decoded as a `T`.
    pub fn source<T: DeserializeOwned>(&self, id: &SourceId) -> Result<T, BuildError> {
        self.get(&InputId::Source(id.clone()))
    }
}

/// Why a node's build failed.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum BuildError {
    /// The build function's own reason.
    Failed(String),
    /// The build read an input it didn't declare.
    Undeclared(InputId),
    /// An input didn't decode as the type asked for.
    Input {
        /// The input.
        input: InputId,
        /// The codec's error.
        error: CodecError,
    },
    /// The output didn't encode.
    Output(CodecError),
    /// The build function panicked, with the panic's message.
    Panicked(String),
}

impl BuildError {
    /// A [`BuildError::Failed`] with `reason`.
    pub fn failed(reason: impl Into<String>) -> Self {
        Self::Failed(reason.into())
    }
}

impl From<CodecError> for BuildError {
    fn from(error: CodecError) -> Self {
        Self::Output(error)
    }
}

impl fmt::Display for BuildError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Failed(reason) => f.write_str(reason),
            Self::Undeclared(input) => write!(f, "read undeclared input {input}"),
            Self::Input { input, error } => write!(f, "input {input}: {error}"),
            Self::Output(error) => write!(f, "output: {error}"),
            Self::Panicked(message) => write!(f, "panicked: {message}"),
        }
    }
}

impl std::error::Error for BuildError {}
