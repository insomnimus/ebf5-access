use std::{
	fs,
	io::{
		Cursor,
		Read,
	},
	path::Path,
};

use anyhow::{
	ensure,
	Context,
	Result,
};
use serde_json::{
	json,
	Value,
};
use zip::ZipArchive;

use crate::patch::{
	self,
	hash,
	ORIGINALS,
};

const OWNED: [&str; 8] = [
	"AccessMod.swf",
	"speech",
	"factory",
	"guide",
	"licenses",
	"LICENSE",
	"README.md",
	"REP.md",
];
const MOD: &str = "ebf5-access";

fn extract(bytes: &[u8], dir: &Path) -> Result<Value> {
	let mut zip = ZipArchive::new(Cursor::new(bytes))?;
	let mut remaining = 128 * 1024 * 1024;
	for i in 0..zip.len() {
		let mut file = zip.by_index(i)?;
		let name = file.name();
		ensure!(
			name.split('/').all(|s| !s.is_empty()
				&& s != "." && s != ".."
				&& !s.ends_with(['.', ' '])
				&& !s.contains(['\\', ':'])),
			"Invalid archive path"
		);
		let root = name.split('/').next().unwrap();
		ensure!(
			OWNED.contains(&root) || matches!(root, "patches" | "MANUAL.md"),
			"Unexpected file {name}"
		);
		let path = dir.join(name);
		fs::create_dir_all(path.parent().unwrap())?;
		let mut out = fs::File::create_new(path)?;
		let n = std::io::copy(&mut file.by_ref().take(remaining + 1), &mut out)?;
		ensure!(n <= remaining && n == file.size(), "Invalid archive size");
		remaining -= n;
	}
	for name in ["factory", "licenses", "speech"] {
		ensure!(dir.join(name).is_dir(), "Missing {name}");
	}
	for name in [
		"AccessMod.swf",
		"LICENSE",
		"README.md",
		"REP.md",
		"speech/ebf5-speech.exe",
		"speech/prism.dll",
		"speech/SpeechCore.dll",
		"speech/SRAL.dll",
		"speech/tolk.dll",
		"speech/UniversalSpeech.dll",
	] {
		let file = dir.join(name);
		ensure!(
			file.is_file() && file.metadata()?.len() > 0,
			"Missing {name}"
		);
	}
	let manifest: Value = serde_json::from_slice(&fs::read(dir.join("patches/manifest.json"))?)?;
	ensure!(
		manifest["format"] == 1 && manifest["files"].as_array().map(Vec::len) == Some(2),
		"Unsupported patch manifest"
	);
	Ok(manifest)
}

// Rename within the same volume. If any rename fails, undo completed moves in reverse order.
fn commit(root: &Path, work: &Path, paths: &[String]) -> Result<()> {
	let mut moves = Vec::new();
	for name in paths {
		let live = root.join(name);
		let old = work.join("old").join(name);
		let new = work.join("new").join(name);
		fs::create_dir_all(old.parent().unwrap())?;
		if live.try_exists()? {
			moves.push((live.clone(), old));
		}
		if new.try_exists()? {
			moves.push((new, live));
		}
	}
	for (i, (from, to)) in moves.iter().enumerate() {
		if let Err(err) = fs::rename(from, to) {
			for (prev, next) in moves[..i].iter().rev() {
				fs::rename(next, prev)
					.context("Rollback failed. Keep the setup directory for recovery")?;
			}
			fs::remove_dir_all(work.join("old"))?;
			return Err(err).with_context(|| format!("Cannot replace {}", from.display()));
		}
	}
	Ok(())
}

pub fn change(root: &Path, package: Option<&[u8]>) -> Result<()> {
	let live = root.join(MOD);
	if live.try_exists()? {
		use std::os::windows::fs::MetadataExt;
		ensure!(
			fs::symlink_metadata(&live)?.file_attributes() & 0x400 == 0,
			"Refusing to replace a redirected mod directory"
		);
	}
	let work = root.join(".ebf5-access-setup");
	fs::create_dir(&work)
		.context("Cannot start setup. Check permissions or an interrupted installation")?;
	let result = stage(root, &live, &work, package);
	// Never discard old files after a failed rollback.
	if result.is_ok() || !work.join("old").exists() {
		fs::remove_dir_all(&work).context("Could not clean up setup files")?;
	}
	result
}

fn stage(root: &Path, live: &Path, work: &Path, package: Option<&[u8]>) -> Result<()> {
	let new = work.join("new");
	let payload = new.join(MOD);
	fs::create_dir_all(&payload)?;
	let installed = live.join("installed.json");
	let existing = installed.try_exists()?;
	ensure!(
		existing || package.is_some(),
		"No EBF5 Access installation found"
	);
	let previous: Value = if existing {
		serde_json::from_slice(&fs::read(installed)?)?
	} else {
		Value::Null
	};
	let manifest = package.map(|p| extract(p, &payload)).transpose()?;
	let mut state = json!({});
	let mut paths = Vec::new();
	let backups = live.join("originals");
	if !existing {
		ensure!(
			!backups.try_exists()?,
			"Existing backups found. Preserve them before continuing"
		);
		fs::create_dir(payload.join("originals"))?;
	}
	let mut inputs = Vec::new();
	for (name, expected) in ORIGINALS {
		let current = root.join(name);
		let actual = hash(&fs::read(&current).with_context(|| format!("Cannot read {name}"))?);
		ensure!(
			actual == expected || (existing && previous[name]["installed"] == actual),
			"Unknown or changed {name}. No files replaced"
		);
		let source = if existing {
			backups.join(name)
		} else {
			let backup = payload.join("originals").join(name);
			fs::copy(current, &backup)?;
			backup
		};
		ensure!(
			hash(&fs::read(&source)?) == expected,
			"Invalid backup for {name}"
		);
		inputs.push((name, expected, actual, source));
	}
	for (i, (name, expected, actual, source)) in inputs.into_iter().enumerate() {
		let out = new.join(name);
		if let Some(ref manifest) = manifest {
			let entry = &manifest["files"][i];
			ensure!(
				entry["name"] == name && entry["original"] == expected,
				"Wrong patch order or version"
			);
			let delta = fs::read(payload.join(format!("patches/{name}.vcdiff")))?;
			ensure!(entry["patch"] == hash(&delta), "Invalid patch for {name}");
			let digest =
				if existing && actual != expected && previous[name]["output"] == entry["output"] {
					actual
				} else {
					patch::apply(&source, &delta, entry, &out)
						.with_context(|| format!("Cannot patch {name}"))?
				};
			state[name] = json!({"installed":digest, "output":entry["output"]});
		} else {
			fs::copy(source, &out)?;
			ensure!(
				hash(&fs::read(&out)?) == expected,
				"Restore failed for {name}"
			);
		}
		if out.exists() {
			paths.push(name.to_owned());
		}
	}
	if package.is_some() {
		fs::write(payload.join("installed.json"), serde_json::to_vec(&state)?)?;
	}
	fs::create_dir_all(live)?;
	for item in OWNED
		.into_iter()
		.chain(["MANUAL.md", "installed.json", "originals"])
	{
		if existing && package.is_some() && item == "originals" {
			continue;
		}
		ensure!(
			existing || !live.join(item).try_exists()?,
			"Existing {item} would be overwritten"
		);
		paths.push(format!("{MOD}/{item}"));
	}
	commit(root, work, &paths)
}

#[test]
#[ignore = "requires a local Steam installation and built package"]
fn round_trip() -> Result<()> {
	let dir = format!("../.tools/install-test-{}", std::process::id());
	let root = Path::new(&dir);
	fs::create_dir(root)?;
	let game = Path::new(r"C:\Program Files (x86)\Steam\steamapps\common\Epic Battle Fantasy 5");
	let originals = game.join(MOD).join("originals");
	let game = if originals.is_dir() { &originals } else { game };
	for (name, _) in ORIGINALS {
		fs::copy(game.join(name), root.join(name))?;
	}
	let bytes = fs::read("../.tools/release/EBF5-Access.zip")?;
	let wrapper = root.join("wrapper.swf");
	let original = fs::read(&wrapper)?;
	fs::write(&wrapper, b"unsupported")?;
	assert!(change(root, Some(&bytes)).is_err());
	assert_eq!(fs::read(&wrapper)?, b"unsupported");
	assert!(!root.join("ebf5-access/installed.json").exists());
	fs::write(&wrapper, original)?;
	change(root, Some(&bytes))?;
	let guide = root.join("ebf5-access/guide/index.md");
	assert_eq!(fs::read(&guide)?, fs::read("../guide/index.md")?);
	let user = root.join("ebf5-access/user");
	fs::create_dir(&user)?;
	fs::write(user.join("test"), "keep")?;
	change(root, Some(&bytes))?;
	let backup = root.join("ebf5-access/originals/wrapper.swf");
	let original = fs::read(&backup)?;
	fs::write(&backup, b"corrupt")?;
	assert!(change(root, None).is_err());
	assert!(root.join("ebf5-access/installed.json").is_file());
	fs::write(backup, original)?;
	for (name, _) in ORIGINALS {
		println!("{} {}", name, fs::metadata(root.join(name))?.len());
	}
	change(root, None)?;
	assert!(!guide.exists());
	for (name, digest) in ORIGINALS {
		assert_eq!(hash(&fs::read(root.join(name))?), digest);
	}
	assert_eq!(fs::read(user.join("test"))?, b"keep");
	fs::remove_dir_all(root)?;
	Ok(())
}

#[test]
fn rollback_on_locked_wrapper() -> Result<()> {
	use std::os::windows::fs::OpenOptionsExt;
	let root = std::env::temp_dir().join(format!("ebf5-rollback-{}", std::process::id()));
	fs::create_dir(&root)?;
	let work = root.join("work");
	fs::create_dir_all(work.join("new"))?;
	let paths = ["game".to_owned(), "wrapper".to_owned()];
	for name in &paths {
		fs::write(root.join(name), "original")?;
		fs::write(work.join("new").join(name), "patched")?;
	}
	let lock = fs::OpenOptions::new()
		.read(true)
		.share_mode(0)
		.open(root.join("wrapper"))?;
	assert!(commit(&root, &work, &paths).is_err());
	drop(lock);
	for name in paths {
		assert_eq!(fs::read(root.join(name))?, b"original");
	}
	fs::remove_dir_all(root)?;
	Ok(())
}
