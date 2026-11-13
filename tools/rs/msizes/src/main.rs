//! The `msizes` binary: the disk side or the compare.

use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::process;

use msizes::cli::{self, Action, COMPARE, PAGE, PAGE_SIZE, SNIPPET};
use msizes::compare::{compare, render};
use msizes::disk::disk;
use msizes::error::Error;
use msizes::snippet;
use msizes::tsv::{self, place_path, write_disk};

/// The program's name, as the printed compare command gives it (on PATH, tools/rs/README.md "msizes").
const PROGRAM: &str = "msizes";
/// The exit code when every script matches, or the disk side wrote its TSV.
const OK_EXIT: i32 = 0;
/// The exit code when any script differs.
const DIFFER_EXIT: i32 = 1;
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code when a file or rojo couldn't be read or run.
const ERROR_EXIT: i32 = 3;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let code = match cli::parse(&args) {
        Ok(Action::Help) => print(&cli::usage(), OK_EXIT),
        Ok(Action::Disk { project, out, checkout }) => run_disk(&project, &out, checkout),
        Ok(Action::Snippet { disk, page, page_size }) => run_snippet(&disk, page, page_size),
        Ok(Action::Compare { disk, places }) => run_compare(&disk, &places),
        Err(reason) => fail(&reason, USAGE_EXIT),
    };
    process::exit(code);
}

fn absolute(path: &Path) -> Result<PathBuf, Error> {
    if path.is_absolute() {
        return Ok(path.to_owned());
    }
    let cwd = std::env::current_dir().map_err(|error| Error::io("read the current folder", path, error))?;
    Ok(cwd.join(path))
}

fn run_disk(project: &str, out: &Path, checkout: Option<PathBuf>) -> i32 {
    let result = (|| {
        let checkout = match checkout {
            Some(checkout) => absolute(&checkout)?,
            None => std::env::current_dir().map_err(|error| Error::io("read the current folder", ".", error))?,
        };
        let out = absolute(out)?;
        let out_text = out.display().to_string();
        let place = place_path(&out_text)?;
        let found = disk(&checkout, project, &std::env::temp_dir())?;
        fs::write(&out, write_disk(&found.table)).map_err(|error| Error::io("write", &out, error))?;
        let pages = snippet::page_count(found.table.rows.len(), snippet::DEFAULT_PAGE_SIZE);
        let text = format!(
            "msizes disk: {} scripts that {project} maps in {}\n\
             disk tsv: {out_text}\n\
             snippet: {PROGRAM} {SNIPPET} {out_text} {PAGE} <1 to {pages}> [{PAGE_SIZE} <rows>] (run each page with execute_luau)\n\
             place tsv: {place} (save the pages' rows here, one after another)\n\
             compare: {PROGRAM} {COMPARE} {out_text} {place}\n",
            found.table.rows.len(),
            checkout.display(),
        );
        Ok::<_, Error>((text, found.warnings))
    })();
    match result {
        Ok((text, warnings)) => {
            for warning in warnings {
                eprintln!("{PROGRAM}: warning: {warning}");
            }
            print(&text, OK_EXIT)
        }
        Err(error) => fail(&error.to_string(), ERROR_EXIT),
    }
}

fn read(path: &Path) -> Result<String, Error> {
    fs::read_to_string(path).map_err(|error| Error::io("read", path, error))
}

fn run_snippet(disk: &Path, page: usize, page_size: usize) -> i32 {
    let result = (|| {
        let table = tsv::parse_disk(&read(disk)?, &disk.display().to_string())?;
        snippet::render(&table, page, page_size)
    })();
    match result {
        Ok(text) => print(&text, OK_EXIT),
        Err(error) => fail(&error.to_string(), ERROR_EXIT),
    }
}

fn run_compare(disk: &Path, places: &[PathBuf]) -> i32 {
    let result = (|| {
        let disk_table = tsv::parse_disk(&read(disk)?, &disk.display().to_string())?;
        let texts = places
            .iter()
            .map(|place| Ok((read(place)?, place.display().to_string())))
            .collect::<Result<Vec<_>, Error>>()?;
        let files: Vec<(&str, &str)> = texts
            .iter()
            .map(|(text, name)| (text.as_str(), name.as_str()))
            .collect();
        let place_rows = tsv::parse_place_files(&files)?;
        compare(&disk_table, &place_rows)
    })();
    match result {
        Ok(report) => print(&render(&report), if report.passed() { OK_EXIT } else { DIFFER_EXIT }),
        Err(error) => fail(&error.to_string(), ERROR_EXIT),
    }
}

fn print(text: &str, code: i32) -> i32 {
    let mut out = io::stdout().lock();
    match out.write_all(text.as_bytes()).and_then(|()| out.flush()) {
        Ok(()) => code,
        Err(error) => fail(&error.to_string(), ERROR_EXIT),
    }
}

fn fail(reason: &str, code: i32) -> i32 {
    eprintln!("{PROGRAM}: {reason}");
    code
}
