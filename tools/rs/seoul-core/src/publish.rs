//! Publish a single producer's pages and facts together. Stage beside each destination so
//! renames stay on its filesystem. Writers must own their output set for the duration.
use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};

use crate::SeoulError;

struct Staged<'a> {
    path: &'a Path,
    temp: PathBuf,
    backup: Option<PathBuf>,
}

impl<'a> Staged<'a> {
    fn new(path: &'a Path, text: &str) -> io::Result<Self> {
        let sibling = |suffix: &str| {
            let mut name = path.as_os_str().to_owned();
            name.push(format!(".seoul-{}.{suffix}", std::process::id()));
            PathBuf::from(name)
        };
        let temp = sibling("tmp");
        let mut file = fs::File::create_new(&temp)?;
        let mut staged = Self {
            path,
            temp,
            backup: None,
        };
        file.write_all(text.as_bytes())?;
        file.sync_all()?;
        let backup = sibling("bak");
        match fs::hard_link(path, &backup) {
            Ok(()) => staged.backup = Some(backup),
            Err(e) if e.kind() == io::ErrorKind::NotFound => (),
            Err(e) => return Err(e),
        }
        Ok(staged)
    }
}

impl Drop for Staged<'_> {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.temp);
        if let Some(backup) = &self.backup
            && let Err(e) = fs::remove_file(backup)
        {
            eprintln!("could not remove backup {}: {e}", backup.display());
        }
    }
}

/// Stage the full set before replacing anything. On an I/O failure roll back in reverse
/// order, retaining and reporting any backup that could not be restored.
pub fn publish<'a>(files: impl IntoIterator<Item = (&'a Path, &'a str)>) -> Result<(), SeoulError> {
    publish_with(files, |from, to| fs::rename(from, to))
}

fn publish_with<'a>(
    files: impl IntoIterator<Item = (&'a Path, &'a str)>,
    rename: impl Fn(&Path, &Path) -> io::Result<()>,
) -> Result<(), SeoulError> {
    let mut staged = files
        .into_iter()
        .map(|(path, text)| {
            Staged::new(path, text).map_err(|source| SeoulError::Io {
                path: path.to_owned(),
                source,
            })
        })
        .collect::<Result<Vec<_>, _>>()?;
    for i in 0..staged.len() {
        let item = &staged[i];
        if let Err(e) = rename(&item.temp, item.path) {
            let path = item.path.to_owned();
            let mut message = e.to_string();
            for previous in staged[..i].iter_mut().rev() {
                // Take ownership before attempting recovery. Drop must never erase an unrestored original.
                if let Some(saved) = previous.backup.take() {
                    if let Err(err) = rename(&saved, previous.path) {
                        message.push_str(&format!(
                            "; restore {}: {err}; original retained at {}",
                            previous.path.display(),
                            saved.display()
                        ));
                    }
                } else if let Err(err) = fs::remove_file(previous.path) {
                    message.push_str(&format!("; remove new file {}: {err}", previous.path.display()));
                }
            }
            return Err(SeoulError::Io {
                path,
                source: io::Error::new(e.kind(), message),
            });
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn publication_failures_restore_pages_or_preserve_the_original() -> Result<(), Box<dyn std::error::Error>> {
        let folder = std::env::temp_dir().join(format!("seoul-publish-{}", std::process::id()));
        fs::create_dir(&folder)?;
        let section = folder.join("root.luau");
        let page = folder.join("new.luau");
        let facts = folder.join("facts.json");
        fs::write(&section, "initial\n")?;
        fs::write(&facts, "old facts")?;
        let files = [
            (section.as_path(), "new"),
            (page.as_path(), "parts"),
            (facts.as_path(), "facts"),
        ];
        let missing = folder.join("absent").join("page.luau");
        assert!(publish([files[0], (missing.as_path(), "parts")]).is_err());
        assert_eq!(fs::read_to_string(&section)?, "initial\n");
        for refuse_restore in [false, true] {
            let result = publish_with(files, |from, to| {
                if to == facts || (refuse_restore && from.extension().is_some_and(|ext| ext == "bak")) {
                    return Err(io::Error::other("injected failure"));
                }
                fs::rename(from, to)
            });
            let Err(error) = result else {
                return Err("expected publication failure".into());
            };
            assert!(!page.exists());
            assert_eq!(fs::read_to_string(&facts)?, "old facts");
            if refuse_restore {
                let backup = folder.join(format!("root.luau.seoul-{}.bak", std::process::id()));
                assert!(error.to_string().contains(&backup.display().to_string()));
                assert_eq!(fs::read_to_string(&backup)?, "initial\n");
                fs::rename(backup, &section)?;
            }
            assert_eq!(fs::read_to_string(&section)?, "initial\n");
        }
        publish(files)?;
        for (path, text) in files {
            assert_eq!(fs::read_to_string(path)?, text);
            fs::remove_file(path)?;
        }
        fs::remove_dir(folder)?;
        Ok(())
    }
}
