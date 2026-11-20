//! `mbridge` (brief 84 item 4, tools/rs/README.md "mbridge"): carries a stdio program over a TCP port, so Claude Code
//! inside the Linux container reaches the Roblox Studio MCP that runs on the host. The Studio MCP is a stdio JSON-RPC
//! server (`StudioMCP`, in the Studio install), which a client launches itself; the container can't launch a host
//! program, and neither macOS nor Windows has `socat`. std only, with threads.
//!
//! - [`serve`] (`mbridge serve [--port P] -- <program> [args...]`) listens on loopback only
//!   ([`serve::LOOPBACK`]; never `0.0.0.0`) and, for each connection, runs the program with its stdin and stdout piped
//!   to the socket (its stderr is mbridge's own). Connections run concurrently, each with a program of its own, so a
//!   second client never waits behind the first.
//! - [`connect`] (`mbridge connect <host:port>`) is the client end: its stdin goes to the socket and the socket to its
//!   stdout. It is the MCP command the container runs: `mbridge connect host.docker.internal:44890`.
//! - [`cli`]: the command line, the default port ([`cli::DEFAULT_PORT`]) and the `MOONLIGHT_MCP_PORT` override
//!   ([`cli::PORT_ENV`]; `--port` wins over it).
//!
//! **Why loopback is enough.** Docker Desktop (macOS and Windows) forwards a container's connection to
//! `host.docker.internal` onto the host's `127.0.0.1`, so the listener is never reachable from the network.
//!
//! **Closing.** Bytes are copied as they arrive and flushed at once ([`relay::pump`]). When the client's input ends (its
//! stdin closed, or the socket closed), the program's stdin is closed and the program is expected to exit, as MCP's stdio
//! shutdown has it; its remaining output still reaches the client, and the connection ends when the program's output
//! ends. The program is then killed if still alive and reaped, so no connection leaves a process behind.
//! When the program ends first, the socket is closed and `connect` exits.

pub mod cli;
pub mod connect;
pub mod relay;
pub mod serve;
