use std::{
	fs,
	io::{
		Read,
		Write,
	},
	path::Path,
};

use anyhow::{
	ensure,
	Context,
	Result,
};
use flate2::{
	read::ZlibDecoder,
	write::ZlibEncoder,
	Compression,
};
use serde_json::Value;
use sha2::{
	Digest,
	Sha256,
};

pub const ORIGINALS: [(&str, &str); 2] = [
	(
		"Epic Battle Fantasy 5.swf",
		"c480ff0f61feb48cf8815a00ba6a6ddd4bcca20eaeaa82158981d2c3b0ae2b92",
	),
	(
		"wrapper.swf",
		"49a8369e9706211870d16babcab66db6803a747c48bcd84fb61eb4cafdcca139",
	),
];

pub fn hash(bytes: &[u8]) -> String {
	format!("{:x}", Sha256::digest(bytes))
}

fn unpack(bytes: &[u8]) -> Result<Vec<u8>> {
	ensure!(
		bytes.len() >= 8 && bytes.starts_with(b"CWS"),
		"Expected compressed SWF"
	);
	let size = u32::from_le_bytes(bytes[4..8].try_into()?) as usize;
	ensure!((8..=400_000_000).contains(&size), "Invalid SWF size");
	let mut result = Vec::with_capacity(size);
	result.extend_from_slice(&bytes[..8]);
	result[0] = b'F';
	ZlibDecoder::new(&bytes[8..])
		.take(size as u64)
		.read_to_end(&mut result)?;
	ensure!(result.len() == size, "Incomplete SWF");
	Ok(result)
}

pub fn apply(original: &Path, delta: &[u8], entry: &Value, out: &Path) -> Result<String> {
	ensure!(entry["patch"] == hash(delta), "Damaged patch");
	let size = entry["size"].as_u64().context("Missing SWF size")?;
	ensure!((8..=400_000_000).contains(&size), "Invalid target size");
	let source = unpack(&fs::read(original)?)?;
	let mut output = Vec::with_capacity(size as usize);
	crate::delta::decode(delta, &source, &mut output, size as usize)?;
	drop(source);
	ensure!(
		output.len() as u64 == size
			&& output.starts_with(b"FWS")
			&& entry["output"] == hash(&output),
		"Wrong result after applying patch"
	);
	let mut file = fs::File::create_new(out)?;
	file.write_all(b"CWS")?;
	file.write_all(&output[3..8])?;
	let mut z = ZlibEncoder::new(file, Compression::new(6));
	z.write_all(&output[8..])?;
	z.finish()?.sync_all()?;
	drop(output);
	let compressed = fs::read(out)?;
	ensure!(
		entry["output"] == hash(&unpack(&compressed)?),
		"Recompression verification failed"
	);
	Ok(hash(&compressed))
}
