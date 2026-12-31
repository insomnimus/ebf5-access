use std::{
	os::windows::process::CommandExt,
	process::Command,
};

use anyhow::{
	ensure,
	Context,
	Result,
};
use serde_json::Value;

const API: &str = "https://api.github.com/repos/insomnimus/ebf5-access/releases";
const ASSETS: &str = "https://github.com/insomnimus/ebf5-access/releases/download/";

#[derive(Clone)]
pub struct Release {
	pub label: String,
	url: String,
	digest: Option<String>,
}

// Use Windows' built-in curl with system TLS trust and no user configuration.
fn get(url: &str) -> Result<Vec<u8>> {
	let output = Command::new(
		std::path::PathBuf::from(
			std::env::var_os("SystemRoot").context("Missing Windows directory")?,
		)
		.join("System32/curl.exe"),
	)
	.args([
		"-q",
		"--proto",
		"=https",
		"--proto-redir",
		"=https",
		"--fail",
		"--silent",
		"--show-error",
		"--location",
		"--max-time",
		"120",
		"--max-filesize",
		"134217728",
		"--user-agent",
		"EBF5-Access-Setup",
		url,
	])
	.creation_flags(0x08000000)
	.output()
	.context("Cannot start Windows curl. Try offline installation")?;
	ensure!(
		output.status.success(),
		"GitHub download failed. {} Try offline installation.",
		String::from_utf8_lossy(&output.stderr)
	);
	Ok(output.stdout)
}

impl Release {
	fn parse(item: &Value) -> Option<Self> {
		if item["draft"] == true {
			return None;
		}
		let asset = item["assets"]
			.as_array()?
			.iter()
			.find(|a| a["name"] == "EBF5-Access.zip")?;
		let url = asset["browser_download_url"].as_str()?;
		if !url.starts_with(ASSETS) {
			return None;
		}
		let tag = item["tag_name"].as_str()?;
		let date = item["published_at"].as_str()?.get(..10)?;
		let suffix = if item["prerelease"] == true {
			" (pre-release)"
		} else {
			""
		};
		Some(Self {
			label: format!("{tag} — {date}{suffix}"),
			url: url.into(),
			digest: asset["digest"].as_str().map(String::from),
		})
	}

	pub fn download(self) -> Result<Vec<u8>> {
		let bytes = get(&self.url)?;
		if let Some(expected) = self.digest {
			ensure!(
				format!("sha256:{}", crate::patch::hash(&bytes)) == expected,
				"Release checksum mismatch"
			);
		}
		Ok(bytes)
	}
}

pub fn releases() -> Result<Vec<Release>> {
	let mut list = Vec::new();
	for page in 1.. {
		let items: Vec<Value> =
			serde_json::from_slice(&get(&format!("{API}?per_page=100&page={page}"))?)?;
		list.extend(items.iter().filter_map(Release::parse));
		if items.len() < 100 {
			break;
		}
	}
	ensure!(
		!list.is_empty(),
		"No published EBF5 Access packages found on GitHub."
	);
	let mut latest = get(&format!("{API}/latest"))
		.ok()
		.and_then(|bytes| serde_json::from_slice::<Value>(&bytes).ok())
		.and_then(|item| Release::parse(&item))
		.unwrap_or_else(|| list[0].clone());
	latest.label = format!("Latest - {}", latest.label);
	list.insert(0, latest);
	Ok(list)
}

#[test]
fn filters_assets() {
	let mut item = serde_json::json!({"tag_name":"v1.2.3","published_at":"2026-12-01T10:21:00Z",
        "assets":[{"name":"EBF5-Access.zip","browser_download_url":format!("{ASSETS}v1.2.3/EBF5-Access.zip")}]});
	assert_eq!(Release::parse(&item).unwrap().label, "v1.2.3 — 2026-12-01");
	item["draft"] = true.into();
	assert!(Release::parse(&item).is_none());
}
