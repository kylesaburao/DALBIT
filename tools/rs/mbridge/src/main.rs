//! The `mbridge` binary: `serve` and `connect` ([`mbridge::cli`]).

use std::io;
use std::net::TcpStream;
use std::process;

use mbridge::cli::{self, Action, PORT_ENV};
use mbridge::{connect, serve};

/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code when the bridge could not start or broke.
const FAILED_EXIT: i32 = 1;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let env_port = std::env::var(PORT_ENV).ok();
    let code = match cli::parse(&args, env_port.as_deref()) {
        Ok(Action::Help) => {
            print!("{}", cli::usage());
            0
        }
        Ok(Action::Serve { port, program }) => report(serve_program(port, &program)),
        Ok(Action::Connect { address }) => report(connect_to(&address)),
        Err(reason) => {
            eprintln!("{}{reason}", serve::ERROR_PREFIX);
            USAGE_EXIT
        }
    };
    process::exit(code);
}

fn serve_program(port: u16, program: &[String]) -> io::Result<()> {
    let listener = serve::bind(port)?;
    println!("{}", serve::start_line(listener.local_addr()?, program));
    serve::run(&listener, program)
}

fn connect_to(address: &str) -> io::Result<()> {
    let stream =
        TcpStream::connect(address).map_err(|error| io::Error::new(error.kind(), format!("{address}: {error}")))?;
    connect::run(&stream, io::stdin(), io::stdout())
}

fn report(result: io::Result<()>) -> i32 {
    match result {
        Ok(()) => 0,
        Err(error) => {
            eprintln!("{}{error}", serve::ERROR_PREFIX);
            FAILED_EXIT
        }
    }
}
