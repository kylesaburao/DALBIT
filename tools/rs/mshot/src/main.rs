//! `mshot`: see the crate's `lib.rs` for the contract.

use std::process::ExitCode;

/// Exit code for any refusal or failure.
const FAIL_EXIT: u8 = 1;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match mshot::run(&args) {
        Ok(target) => {
            println!("{}", target.display());
            ExitCode::SUCCESS
        }
        Err(message) => {
            eprintln!("mshot: {message}");
            ExitCode::from(FAIL_EXIT)
        }
    }
}
