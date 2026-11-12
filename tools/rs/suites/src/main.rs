//! The `run_suites` binary: the command line to [`suites::app::main_with`] and its exit code.

fn main() {
    let argv: Vec<String> = std::env::args().skip(1).collect();
    std::process::exit(suites::app::main_with(&argv));
}
