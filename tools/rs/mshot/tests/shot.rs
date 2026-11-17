//! mshot's behaviour in temp folders (a git repo with the capture ignore rules).
//!
//! Run: cargo test -p mshot --test shot
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime};

use mshot::{Request, file_capture, newest_image, parse};

fn temp(tag: &str) -> PathBuf {
    let base = std::env::var("CARGO_TARGET_TMPDIR").unwrap_or_else(|_| std::env::temp_dir().to_string_lossy().into());
    let dir = Path::new(&base).join(format!("mshot-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    fs::canonicalize(dir).unwrap()
}

fn repo(tag: &str) -> PathBuf {
    let root = temp(tag);
    assert!(
        Command::new("git")
            .arg("-C")
            .arg(&root)
            .args(["init", "-q"])
            .status()
            .unwrap()
            .success()
    );
    fs::write(
        root.join(".gitignore"),
        "docs/*-captures/**/*.png\ndocs/*-captures/**/*.jpg\n",
    )
    .unwrap();
    root
}

fn req(dir: &str, name: &str, viewport: Option<&str>, force: bool) -> Request {
    Request {
        dir: dir.into(),
        name: name.into(),
        viewport: viewport.map(Into::into),
        force,
        from: None,
        source: None,
    }
}

#[test]
fn newest_image_in_an_images_folder_wins() {
    let root = temp("newest");
    let a = root.join("s1/images");
    let b = root.join("s2/images");
    let other = root.join("s3/notes");
    for d in [&a, &b, &other] {
        fs::create_dir_all(d).unwrap();
    }
    let old = a.join("1.png");
    let new = b.join("2.jpg");
    let decoy = other.join("9.png");
    for f in [&old, &new, &decoy] {
        fs::write(f, b"x").unwrap();
    }
    let t = SystemTime::now();
    fs::File::open(&old)
        .unwrap()
        .set_modified(t - Duration::from_secs(100))
        .unwrap();
    fs::File::open(&new)
        .unwrap()
        .set_modified(t - Duration::from_secs(50))
        .unwrap();
    fs::File::open(&decoy).unwrap().set_modified(t).unwrap();
    assert_eq!(newest_image(&root).unwrap(), new);
    assert!(newest_image(&temp("empty")).is_err());
}

#[test]
fn files_with_viewport_and_refuses_overwrite() {
    let root = repo("file");
    let src = root.join("in.png");
    fs::write(&src, b"one").unwrap();
    let target = file_capture(&root, &req("q70", "shot", Some("1830"), false), &src).unwrap();
    assert_eq!(target, root.join("docs/q70-captures/shot-1830.png"));
    assert_eq!(fs::read(&target).unwrap(), b"one");
    fs::write(&src, b"two").unwrap();
    assert!(
        file_capture(&root, &req("q70", "shot", Some("1830"), false), &src)
            .unwrap_err()
            .contains("--force")
    );
    assert_eq!(fs::read(&target).unwrap(), b"one");
    file_capture(&root, &req("q70", "shot", Some("1830"), true), &src).unwrap();
    assert_eq!(fs::read(&target).unwrap(), b"two");
}

#[test]
fn refuses_a_target_git_does_not_ignore() {
    let root = repo("tracked");
    let src = root.join("in.png");
    fs::write(&src, b"x").unwrap();
    // docs/<dir>-captures/ is the only place; a gif there is not ignored by this repo's rules.
    let gif = root.join("in.gif");
    fs::write(&gif, b"x").unwrap();
    assert!(file_capture(&root, &req("q70", "a", None, false), &gif).is_err());
    fs::write(root.join(".gitignore"), "").unwrap();
    assert!(
        file_capture(&root, &req("q70", "a", None, false), &src)
            .unwrap_err()
            .contains("not ignored")
    );
    assert!(!root.join("docs/q70-captures").exists());
}

#[test]
fn parses_flags_and_rejects_bad_names() {
    let a = |v: &[&str]| v.iter().map(|s| s.to_string()).collect::<Vec<_>>();
    let r = parse(&a(&["--force", "--from", "/x/y.png", "d", "n", "v"])).unwrap();
    assert_eq!(r.from, Some(PathBuf::from("/x/y.png")));
    assert!(r.force && r.viewport.as_deref() == Some("v"));
    assert!(parse(&a(&["d"])).is_err());
    assert!(parse(&a(&["../d", "n"])).is_err());
    assert!(parse(&a(&["d", ".n"])).is_err());
    assert!(parse(&a(&["--nope", "d", "n"])).is_err());
}
