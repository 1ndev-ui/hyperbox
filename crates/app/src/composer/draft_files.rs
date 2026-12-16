//! Import desktop files on the ordered draft writer. The editor holds metadata only;
//! the same SQLite transaction saves the selected bytes for autosave, mirror and send.
use super::*;
use base64::Engine;
use cxx_qt_lib::QUrl;
use hyperbox_core::contract::{Result, model::DraftAttachment};
use serde_json::Value;
use std::fs::{File, OpenOptions};
use std::io::{Read, Write};
use std::os::unix::fs::OpenOptionsExt;
use std::path::{Path, PathBuf};
use uuid::Uuid;

pub(super) fn position(id: &str) -> Result<i64> {
    id.strip_prefix("stored:")
        .and_then(|s| s.parse::<i64>().ok())
        .filter(|p| *p >= 0)
        .ok_or_else(|| Error::Invalid("Unknown draft attachment.".into()))
}

pub(super) struct Selection {
    pub positions: Vec<i64>,
    pub additions: Vec<(i64, DraftAttachment)>,
    pub metadata: Vec<Value>,
    /// The images the HTML shows, with their stored size.
    pub inline: Vec<Value>,
    pub notices: Vec<String>,
}

enum Import {
    File(DraftAttachment, Option<String>),
    /// A folder, as one .zip of its files.
    Folder(DraftAttachment),
    /// A folder over the zip limits: nothing is attached.
    FolderTooLarge,
}

/// What a folder may hold to go as a zip. Every provider's send limit (70 MB at most) is far
/// below it; it only stops a dropped home folder from filling the memory.
const ZIP_MAX_BYTES: u64 = 256 * 1024 * 1024;
const ZIP_MAX_FILES: usize = 10_000;

/// The folder's files and subfolders, under the folder's own name, as a deflated zip. Links and
/// special files are left out: a link could point anywhere on the computer. `None` when the
/// folder holds more than the limits.
fn zip_folder(dir: &Path, name: &str) -> std::io::Result<Option<Vec<u8>>> {
    use zip::write::SimpleFileOptions;
    let options = SimpleFileOptions::default()
        .compression_method(zip::CompressionMethod::Deflated)
        .large_file(true);
    let mut writer = zip::ZipWriter::new(std::io::Cursor::new(Vec::new()));
    let (mut bytes, mut files) = (0u64, 0usize);
    let mut pending = vec![(dir.to_path_buf(), name.to_owned())];
    while let Some((folder, prefix)) = pending.pop() {
        writer
            .add_directory(format!("{prefix}/"), options)
            .map_err(std::io::Error::other)?;
        let mut entries = std::fs::read_dir(&folder)?.collect::<std::io::Result<Vec<_>>>()?;
        entries.sort_by_key(|e| e.file_name());
        // Subfolders after the files, in name order.
        for entry in entries.iter().rev() {
            let kind = entry.file_type()?;
            let path = format!("{prefix}/{}", entry.file_name().to_string_lossy());
            if kind.is_dir() {
                pending.push((entry.path(), path));
            } else if kind.is_file() {
                files += 1;
                bytes += entry.metadata()?.len();
                if files > ZIP_MAX_FILES || bytes > ZIP_MAX_BYTES {
                    return Ok(None);
                }
            }
        }
        for entry in &entries {
            if !entry.file_type()?.is_file() {
                continue;
            }
            let path = format!("{prefix}/{}", entry.file_name().to_string_lossy());
            writer
                .start_file(path, options)
                .map_err(std::io::Error::other)?;
            std::io::copy(&mut File::open(entry.path())?, &mut writer)?;
        }
    }
    Ok(Some(
        writer.finish().map_err(std::io::Error::other)?.into_inner(),
    ))
}

fn import(url: &str) -> std::io::Result<Import> {
    let path = QUrl::from(url)
        .to_local_file()
        .ok_or_else(|| std::io::Error::other("Choose a local file."))?;
    let local = PathBuf::from(path.to_string());
    let metadata = std::fs::metadata(&local)?;
    if metadata.is_dir() {
        let folder = local
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_else(|| "Folder".into());
        return Ok(match zip_folder(&local, &folder)? {
            Some(data) => Import::Folder(DraftAttachment {
                name: format!("{folder}.zip"),
                mime_type: "application/zip".into(),
                content_id: None,
                data,
            }),
            None => Import::FolderTooLarge,
        });
    }
    if !metadata.is_file() {
        return Err(std::io::Error::other("Choose a regular file."));
    }
    let mut input = File::open(&local)?;
    let mut data = Vec::new();
    input.read_to_end(&mut data)?;
    let mime_type = qobject::hyperbox_app_file_mime(&path).to_string();
    let name = local
        .file_name()
        .unwrap_or_default()
        .to_string_lossy()
        .into_owned();
    let thumb = match crate::attachment_kind::declared(&name, &mime_type) {
        kind @ (crate::attachment_kind::Kind::Image | crate::attachment_kind::Kind::Pdf) => {
            let bytes = crate::attachment_files::qobject::hyperbox_app_thumbnail(
                &path,
                kind == crate::attachment_kind::Kind::Pdf,
            );
            (!bytes.is_empty()).then(|| {
                format!(
                    "data:image/png;base64,{}",
                    base64::engine::general_purpose::STANDARD.encode(bytes)
                )
            })
        }
        _ => None,
    };
    Ok(Import::File(
        DraftAttachment {
            name,
            mime_type,
            content_id: None,
            data,
        },
        thumb,
    ))
}

pub(super) async fn selection(
    s: &Service,
    key: &str,
    state: &mut Value,
    discarded: Option<&hyperbox_sync::DiscardedEditor>,
) -> Result<Option<Selection>> {
    // The chips, then the inline images of a quoted HTML original: those keep their
    // Content-ID and have no chip.
    let chips = state["attachments"].as_array().cloned();
    let inline = state["inlineFiles"].as_array().cloned();
    if chips.is_none() && inline.is_none() {
        return Ok(None);
    }
    let entries = chips.into_iter().flatten().map(|e| (e, false));
    let entries: Vec<_> = entries
        .chain(inline.into_iter().flatten().map(|e| (e, true)))
        .collect();
    let mut stored = s.engine.editor_file_metadata(key.to_owned()).await?;
    if let Some(undo) = discarded {
        stored.extend(undo.file_metadata());
    }
    let mut selection = Selection {
        positions: Vec::new(),
        additions: Vec::new(),
        metadata: Vec::new(),
        inline: Vec::new(),
        notices: Vec::new(),
    };
    for (index, (mut entry, inline)) in entries.into_iter().enumerate() {
        let pos = match entry["fileId"].as_str() {
            Some(id) => position(id)?,
            None => index as i64, // Draft imported before file chips had stable IDs.
        };
        entry["fileId"] = json!(format!("stored:{pos}"));
        entry["state"] = json!("ready");
        let (name, mime, size) =
            if let Some((_, name, mime, size)) = stored.iter().find(|f| f.0 == pos) {
                (name.clone(), mime.clone(), *size)
            } else if let Some(url) = entry["sourceUrl"].as_str() {
                let url = url.to_owned();
                let result = tokio::task::spawn_blocking(move || import(&url))
                    .await
                    .map_err(|_| Error::Storage("Could not read the attachment.".into()))?;
                match result {
                    Ok(Import::FolderTooLarge) => {
                        selection.notices.push(format!(
                            "{} is too large to zip. Zip it yourself or share a link to it",
                            entry["name"].as_str().unwrap_or_default()
                        ));
                        continue;
                    }
                    Ok(Import::Folder(file)) => {
                        selection.notices.push(format!(
                            "Hyperbox attached {} as {}",
                            entry["name"].as_str().unwrap_or_default(),
                            file.name
                        ));
                        let meta = (
                            file.name.clone(),
                            file.mime_type.clone(),
                            file.data.len() as u64,
                        );
                        selection.additions.push((pos, file));
                        meta
                    }
                    Ok(Import::File(mut file, thumb)) => {
                        if let Some(url) = thumb {
                            entry["thumbnailUrl"] = json!(url);
                        }
                        if inline {
                            file.content_id = entry["contentId"].as_str().map(str::to_owned);
                        }
                        let meta = (
                            file.name.clone(),
                            file.mime_type.clone(),
                            file.data.len() as u64,
                        );
                        selection.additions.push((pos, file));
                        meta
                    }
                    // A missing inline image leaves a broken image, not a draft that cannot send.
                    Err(_) if inline => continue,
                    Err(_) => {
                        entry["state"] = json!("unreadable");
                        selection.metadata.push(entry);
                        continue;
                    }
                }
            } else {
                return Err(Error::Storage(
                    "The saved attachment could not be found.".into(),
                ));
            };
        entry["name"] = json!(name);
        entry["mimeType"] = json!(mime);
        entry["size"] = json!(size);
        selection.positions.push(pos);
        if inline {
            selection.inline.push(entry);
        } else {
            selection.metadata.push(entry);
        }
    }
    state["attachments"] = json!(&selection.metadata);
    state["inlineFiles"] = json!(&selection.inline);
    Ok(Some(selection))
}

impl qobject::Composer {
    pub(super) fn clipboard_attachments(&self) -> QString {
        qobject::hyperbox_app_clipboard_attachments()
    }

    pub(super) fn prepare_draft_file(&self, draft: &QString, file: &QString, _name: &QString) {
        let key = draft.to_string();
        let id = file.to_string();
        let qt = self.qt_thread();
        let s = service();
        s.spawn(async move {
            let result = async {
                let attachment = s.engine.editor_file(key.clone(), position(&id)?).await?;
                tokio::task::spawn_blocking(move || {
                    let dir = crate::attachment_files::open_dir(&Uuid::new_v4().to_string())?;
                    let path = dir.join(hyperbox_sync::safe_name(&attachment.name));
                    let mut output = OpenOptions::new()
                        .write(true)
                        .create_new(true)
                        .mode(0o600)
                        .open(&path)?;
                    output.write_all(&attachment.data)?;
                    Ok::<_, std::io::Error>(path)
                })
                .await
                .map_err(|_| Error::Storage("Could not open the attachment.".into()))?
                .map_err(|e| Error::Storage(e.to_string()))
            }
            .await;
            let (path, error) = match result {
                Ok(path) => (path.to_string_lossy().into_owned(), String::new()),
                Err(e) => (String::new(), e.to_string()),
            };
            let _ = qt.queue(move |c| {
                c.draft_file_prepared(
                    QString::from(&key),
                    QString::from(&id),
                    QString::from(&path),
                    QString::from(&error),
                )
            });
        });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_folder_zips_its_files_and_subfolders_but_no_links() {
        let home = tempfile::tempdir().unwrap();
        let dir = home.path().join("Trip photos");
        std::fs::create_dir_all(dir.join("day 2")).unwrap();
        std::fs::create_dir(dir.join("empty")).unwrap();
        std::fs::write(dir.join("notes.txt"), "one").unwrap();
        std::fs::write(dir.join("day 2/plan.txt"), "two").unwrap();
        std::fs::write(home.path().join("secret.txt"), "no").unwrap();
        std::os::unix::fs::symlink(home.path().join("secret.txt"), dir.join("link.txt")).unwrap();
        std::os::unix::fs::symlink(home.path(), dir.join("home")).unwrap();

        let data = zip_folder(&dir, "Trip photos").unwrap().unwrap();
        let mut zip = zip::ZipArchive::new(std::io::Cursor::new(data)).unwrap();
        let mut names: Vec<String> = (0..zip.len())
            .map(|i| zip.by_index(i).unwrap().name().unwrap().into_owned())
            .collect();
        names.sort();
        assert_eq!(
            names,
            [
                "Trip photos/",
                "Trip photos/day 2/",
                "Trip photos/day 2/plan.txt",
                "Trip photos/empty/",
                "Trip photos/notes.txt",
            ]
        );
        let mut plan = String::new();
        zip.by_name("Trip photos/day 2/plan.txt")
            .unwrap()
            .read_to_string(&mut plan)
            .unwrap();
        assert_eq!(plan, "two");
    }

    #[test]
    fn a_folder_over_the_file_limit_is_not_zipped() {
        let home = tempfile::tempdir().unwrap();
        for i in 0..=ZIP_MAX_FILES {
            File::create(home.path().join(i.to_string())).unwrap();
        }
        assert!(zip_folder(home.path(), "Many").unwrap().is_none());
    }
}
