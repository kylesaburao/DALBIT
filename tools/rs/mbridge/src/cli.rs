//! `mbridge`'s command line.

/// The port `serve` listens on when neither `--port` nor [`PORT_ENV`] gives one.
pub const DEFAULT_PORT: u16 = 44890;
/// The environment variable that overrides [`DEFAULT_PORT`]; `--port` wins over it.
pub const PORT_ENV: &str = "MOONLIGHT_MCP_PORT";
/// The `serve` subcommand.
pub const SERVE: &str = "serve";
/// The `connect` subcommand.
pub const CONNECT: &str = "connect";
/// Sets the port (`0` asks the system for a free one).
pub const PORT: &str = "--port";
/// Ends the options; the program and its arguments follow.
pub const PROGRAM_MARK: &str = "--";
/// Asks for the help text.
pub const HELP: [&str; 2] = ["--help", "-h"];
/// The help text; [`DEFAULT_FIELD`] stands for [`DEFAULT_PORT`] and [`ENV_FIELD`] for [`PORT_ENV`] ([`usage`]).
const USAGE: &str = "\
mbridge: carries a stdio program over a loopback TCP port (tools/rs/README.md \"mbridge\").

usage: mbridge serve [--port P] -- <program> [args...]
  Listens on 127.0.0.1:P only (default {default}, or ${env}) and runs the program once per connection,
  its stdin and stdout on the socket. Prints one line on start: the address and the program. P 0 picks a free port.
       mbridge connect <host:port>
  Copies its stdin to the socket and the socket to its stdout; the command a client in a container runs.
";
/// Where [`USAGE`] names the default port.
const DEFAULT_FIELD: &str = "{default}";
/// Where [`USAGE`] names the environment variable.
const ENV_FIELD: &str = "{env}";

/// The help text.
pub fn usage() -> String {
    USAGE
        .replace(DEFAULT_FIELD, &DEFAULT_PORT.to_string())
        .replace(ENV_FIELD, PORT_ENV)
}

/// What the command line asks for.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the help text.
    Help,
    /// Listen on loopback at this port and run the program for each connection.
    Serve {
        /// The port; `0` for any free one.
        port: u16,
        /// The program, then its arguments (never empty).
        program: Vec<String>,
    },
    /// Connect to this `host:port` and copy the standard streams.
    Connect {
        /// The address to connect to.
        address: String,
    },
}

/// Parses the arguments after the program name; `env_port` is [`PORT_ENV`]'s value when set. The error is a one-line
/// reason.
pub fn parse(args: &[String], env_port: Option<&str>) -> Result<Action, String> {
    match args {
        [flag] if HELP.contains(&flag.as_str()) => Ok(Action::Help),
        [command, rest @ ..] if command == SERVE => parse_serve(rest, env_port),
        [command, address] if command == CONNECT => Ok(Action::Connect {
            address: address.clone(),
        }),
        _ => Err(format!("unexpected arguments {args:?}; see --help")),
    }
}

fn parse_serve(args: &[String], env_port: Option<&str>) -> Result<Action, String> {
    let (options, program) = match args.iter().position(|arg| arg == PROGRAM_MARK) {
        Some(mark) => (&args[..mark], &args[mark + 1..]),
        None => {
            return Err(format!(
                "{SERVE} needs {PROGRAM_MARK} and the program after its options"
            ));
        }
    };
    if program.is_empty() {
        return Err(format!("{SERVE} needs a program after {PROGRAM_MARK}"));
    }
    let port = match options {
        [] => match env_port {
            Some(text) => port_from(text, PORT_ENV)?,
            None => DEFAULT_PORT,
        },
        [flag, text] if flag == PORT => port_from(text, PORT)?,
        _ => {
            return Err(format!(
                "{SERVE} takes only {PORT} P before {PROGRAM_MARK}, not {options:?}"
            ));
        }
    };
    Ok(Action::Serve {
        port,
        program: program.to_vec(),
    })
}

fn port_from(text: &str, source: &str) -> Result<u16, String> {
    text.parse()
        .map_err(|_| format!("{source} needs a port number (0 to 65535), not {text:?}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(parts: &[&str]) -> Vec<String> {
        parts.iter().map(|part| (*part).to_owned()).collect()
    }

    fn serve(port: u16, program: &[&str]) -> Result<Action, String> {
        Ok(Action::Serve {
            port,
            program: args(program),
        })
    }

    #[test]
    fn the_port_is_the_flag_then_the_environment_then_the_default() {
        let line = ["serve", "--", "cat", "-u"];
        assert_eq!(parse(&args(&line), None), serve(DEFAULT_PORT, &["cat", "-u"]));
        assert_eq!(parse(&args(&line), Some("5000")), serve(5000, &["cat", "-u"]));
        let flagged = ["serve", "--port", "7", "--", "cat"];
        assert_eq!(parse(&args(&flagged), Some("5000")), serve(7, &["cat"]));
    }

    #[test]
    fn serve_needs_a_program_and_a_port_number() {
        assert!(parse(&args(&["serve"]), None).is_err());
        assert!(parse(&args(&["serve", "--"]), None).is_err());
        assert!(parse(&args(&["serve", "--port", "x", "--", "cat"]), None).is_err());
        assert!(parse(&args(&["serve", "--port", "70000", "--", "cat"]), None).is_err());
        assert!(parse(&args(&["serve", "--", "cat"]), Some("nope")).is_err());
        assert!(parse(&args(&["serve", "--bind", "0.0.0.0", "--", "cat"]), None).is_err());
    }

    #[test]
    fn connect_takes_one_address() {
        assert_eq!(
            parse(&args(&["connect", "host.docker.internal:44890"]), None),
            Ok(Action::Connect {
                address: "host.docker.internal:44890".to_owned()
            })
        );
        assert!(parse(&args(&["connect"]), None).is_err());
        assert!(parse(&args(&[]), None).is_err());
        assert_eq!(parse(&args(&["--help"]), None), Ok(Action::Help));
    }
}
