//! ZIP 地圖包：ATAK Data Package（含 `MANIFEST/manifest.xml`）或一般 ZIP，
//! 取出其中的地圖來源 XML、MBTiles、PMTiles。其他檔案（CoT、KML 等）略過，留給之後的功能。

use std::fs::File;
use std::io::{self, Read};
use std::path::{Path, PathBuf};

use crate::MapDataError;

/// 包內可匯入的地圖檔種類。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MapFileKind {
    SourceXml,
    Mbtiles,
    Pmtiles,
}

impl MapFileKind {
    /// 依副檔名判斷；不是地圖檔回傳 `None`。
    pub fn from_name(name: &str) -> Option<Self> {
        let lower = name.to_ascii_lowercase();
        if lower.ends_with(".mbtiles") {
            Some(Self::Mbtiles)
        } else if lower.ends_with(".pmtiles") {
            Some(Self::Pmtiles)
        } else if lower.ends_with(".xml") && !lower.ends_with("manifest.xml") {
            Some(Self::SourceXml)
        } else {
            None
        }
    }
}

/// 單一檔案上限（4 GiB），防止惡意壓縮包耗盡空間。
const MAX_ENTRY_BYTES: u64 = 4 << 30;

/// 把 `zip_path` 內的地圖檔解到 `dest_dir`（只取檔名、不保留目錄結構，避免路徑穿越）。
/// 同名檔案自動加序號。回傳取出的檔案路徑與種類。
pub fn extract(
    zip_path: &Path,
    dest_dir: &Path,
) -> Result<Vec<(PathBuf, MapFileKind)>, MapDataError> {
    let file = File::open(zip_path)?;
    let mut zip =
        zip::ZipArchive::new(file).map_err(|e| MapDataError::InvalidPackage(e.to_string()))?;
    std::fs::create_dir_all(dest_dir)?;
    let mut out = Vec::new();
    for i in 0..zip.len() {
        let mut entry = zip
            .by_index(i)
            .map_err(|e| MapDataError::InvalidPackage(e.to_string()))?;
        if entry.is_dir() || entry.size() > MAX_ENTRY_BYTES {
            continue;
        }
        let Some(name) = entry
            .enclosed_name()
            .and_then(|p| p.file_name().map(|n| n.to_string_lossy().into_owned()))
        else {
            continue;
        };
        let Some(kind) = MapFileKind::from_name(&name) else {
            continue;
        };
        let target = unique_path(dest_dir, &name);
        let mut f = File::create(&target)?;
        let copied = io::copy(&mut (&mut entry).take(MAX_ENTRY_BYTES), &mut f)?;
        drop(f);
        if copied == 0 {
            std::fs::remove_file(&target)?;
            continue;
        }
        out.push((target, kind));
    }
    if out.is_empty() {
        return Err(MapDataError::EmptyPackage);
    }
    Ok(out)
}

fn unique_path(dir: &Path, name: &str) -> PathBuf {
    let p = dir.join(name);
    if !p.exists() {
        return p;
    }
    let (stem, ext) = match name.rfind('.') {
        Some(i) => (&name[..i], &name[i..]),
        None => (name, ""),
    };
    (1..)
        .map(|n| dir.join(format!("{stem}-{n}{ext}")))
        .find(|p| !p.exists())
        .expect("unbounded")
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    fn make_zip(path: &Path, entries: &[(&str, &[u8])]) {
        let mut w = zip::ZipWriter::new(File::create(path).unwrap());
        for (name, data) in entries {
            w.start_file(*name, zip::write::SimpleFileOptions::default())
                .unwrap();
            w.write_all(data).unwrap();
        }
        w.finish().unwrap();
    }

    #[test]
    fn extracts_only_map_files_without_traversal() {
        let dir = tempfile::tempdir().unwrap();
        let zip_path = dir.path().join("pkg.zip");
        make_zip(
            &zip_path,
            &[
                ("MANIFEST/manifest.xml", b"<MissionPackageManifest/>"),
                ("maps/topo.xml", b"<customMapSource/>"),
                ("../../evil/area.mbtiles", b"SQLite"),
                ("a/area.mbtiles", b"SQLite2"),
                ("notes.cot", b"<event/>"),
            ],
        );
        let dest = dir.path().join("out");
        let got = extract(&zip_path, &dest).unwrap();
        let names: Vec<_> = got
            .iter()
            .map(|(p, k)| (p.file_name().unwrap().to_string_lossy().into_owned(), *k))
            .collect();
        assert!(names.contains(&("topo.xml".into(), MapFileKind::SourceXml)));
        assert!(names.contains(&("area.mbtiles".into(), MapFileKind::Mbtiles)));
        assert!(got.iter().all(|(p, _)| p.starts_with(&dest)));
        assert!(!names.iter().any(|(n, _)| n == "manifest.xml"));
    }

    #[test]
    fn empty_and_invalid() {
        let dir = tempfile::tempdir().unwrap();
        let zip_path = dir.path().join("pkg.zip");
        make_zip(&zip_path, &[("readme.txt", b"hi")]);
        assert_eq!(
            extract(&zip_path, dir.path()).unwrap_err().code(),
            "MAPDATA_EMPTY_PACKAGE"
        );
        let bad = dir.path().join("bad.zip");
        std::fs::write(&bad, b"nope").unwrap();
        assert_eq!(
            extract(&bad, dir.path()).unwrap_err().code(),
            "MAPDATA_INVALID_PACKAGE"
        );
    }
}
