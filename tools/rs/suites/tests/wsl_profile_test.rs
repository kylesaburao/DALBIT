//! Exercise only the profile functions with a disposable home and synthetic block.
//! Run: cargo test -p suites --test wsl_profile_test
#![allow(clippy::unwrap_used)]

use std::fs;
use std::os::unix::fs::{PermissionsExt, symlink};
use std::path::PathBuf;
use std::process::Command;

const BLOCK: &str = "BEGIN\nnew\nEND\n";
const FILES: [&str; 2] = [".profile", ".bashrc"];

struct Home(PathBuf);

impl Home {
    fn new(name: &str) -> Self {
        let dir = std::env::temp_dir().join(format!("wsl profile {name}-{}", std::process::id()));
        fs::create_dir(&dir).unwrap();
        fs::write(dir.join("profile.block"), BLOCK).unwrap();
        Self(dir)
    }

    fn run(&self, inject: &str, success: bool) -> String {
        let functions = include_str!("../../../../docker/wsl-setup.sh")
            .split_once("# BEGIN profile functions\n")
            .unwrap()
            .1
            .split_once("# END profile functions\n")
            .unwrap()
            .0;
        let script = format!("{functions}\n{inject}\nwrite_profiles \"$HOME/.profile\" \"$HOME/.bashrc\"");
        let output = Command::new("sh")
            .env_clear()
            .env("HOME", &self.0)
            .env("WORK", &self.0)
            .env("PROFILE_BEGIN", "BEGIN")
            .env("PROFILE_END", "END")
            .args(["-uc", &script])
            .output()
            .unwrap();
        let error = String::from_utf8(output.stderr).unwrap();
        assert_eq!(output.status.success(), success, "{error}");
        for entry in fs::read_dir(&self.0).unwrap() {
            let name = entry.unwrap().file_name();
            assert!(
                !name.to_str().unwrap().starts_with(".profile.") && !name.to_str().unwrap().starts_with(".bashrc."),
                "leaked {name:?}"
            );
        }
        error
    }

    fn contents(&self) -> [Vec<u8>; 2] {
        FILES.map(|file| fs::read(self.0.join(file)).unwrap())
    }
}

impl Drop for Home {
    fn drop(&mut self) {
        fs::remove_dir_all(&self.0).unwrap();
    }
}

#[test]
fn malformed_block_in_either_file_preserves_both() {
    let home = Home::new("damage");
    for damaged in FILES {
        for (markers, reason) in [
            ("BEGIN\nBEGIN\nEND\nEND", "nested"),
            ("BEGIN\nEND\nBEGIN\nEND", "repeated"),
            ("END\nBEGIN", "unexpected closing"),
            ("END", "unexpected closing"),
            ("BEGIN\nEND\nEND", "unexpected closing"),
            ("BEGIN", "unterminated"),
        ] {
            for file in FILES {
                fs::write(home.0.join(file), "untouched").unwrap();
            }
            fs::write(home.0.join(damaged), format!("start\n{markers}\npersonal")).unwrap();
            let before = home.contents();
            let error = home.run("", false);
            assert!(
                error.contains(&format!("{damaged}: {reason}")) && error.contains("replaced: none"),
                "{error}"
            );
            assert_eq!(home.contents(), before);
        }
    }
}

#[test]
fn moves_block_above_guard_preserving_bytes_and_modes() {
    let home = Home::new("refresh");
    let guard = "case $- in *i*) ;; *) return;; esac\n";
    let modes = [0o640, 0o600];
    for ((file, mode), text) in FILES.into_iter().zip(modes).zip([
        "\n\nlocal=1\r\nlast".to_owned(),
        format!("{guard}BEGIN\nold\nEND\n\n\nlocal=2\n"),
    ]) {
        let path = home.0.join(file);
        fs::write(&path, text).unwrap();
        fs::set_permissions(path, fs::Permissions::from_mode(mode)).unwrap();
    }
    for _ in 0..2 {
        home.run("", true);
        assert_eq!(
            home.contents(),
            [
                format!("{BLOCK}\n\n\nlocal=1\r\nlast").into_bytes(),
                format!("{BLOCK}\n{guard}\nlocal=2\n").into_bytes(),
            ]
        );
        for (file, mode) in FILES.into_iter().zip(modes) {
            assert_eq!(
                fs::metadata(home.0.join(file)).unwrap().permissions().mode() & 0o777,
                mode
            );
        }
    }
}

#[test]
fn absent_profiles_get_just_one_block() {
    let home = Home::new("missing");
    for _ in 0..2 {
        home.run("", true);
        assert_eq!(home.contents(), FILES.map(|_| BLOCK.as_bytes().to_vec()));
    }
}

#[test]
fn refuses_links_and_directories_before_publication() {
    let home = Home::new("unsafe");
    let path = home.0.join(".bashrc");
    symlink(home.0.join("profile.block"), &path).unwrap();
    assert!(home.run("", false).contains(".bashrc: unsafe"));
    assert!(path.is_symlink());
    assert_eq!(fs::read_to_string(home.0.join("profile.block")).unwrap(), BLOCK);
    assert!(!home.0.join(".profile").exists());
    fs::remove_file(&path).unwrap();
    fs::create_dir(&path).unwrap();
    assert!(home.run("", false).contains(".bashrc: unsafe"));
    assert!(!home.0.join(".profile").exists());
}

#[test]
fn second_write_or_rename_failure_reports_actual_publication() {
    let home = Home::new("failure");
    for file in FILES {
        fs::write(home.0.join(file), "personal").unwrap();
    }
    let before = home.contents();
    let error = home.run(
        r#"cat() { command cat "$@" && [ "$target" != "$HOME/.bashrc" ]; }"#,
        false,
    );
    assert!(
        error.contains(".bashrc: cannot write temporary; replaced: none"),
        "{error}"
    );
    assert_eq!(home.contents(), before);
    let error = home.run(
        r#"mv() { [ "$target" != "$HOME/.bashrc" ] && command mv "$@"; }"#,
        false,
    );
    assert!(
        error.contains(&format!(
            ".bashrc: cannot replace; replaced: {}/.profile",
            home.0.display()
        )),
        "{error}"
    );
    assert_eq!(
        home.contents(),
        [format!("{BLOCK}\npersonal").into_bytes(), before[1].clone()]
    );
}
