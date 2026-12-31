// RFC 3284 default table, independent source windows only. Bound all reads and
// output sizes. An overlapping COPY emits its entire length, including repeats.
use anyhow::{
	ensure,
	Context,
	Result,
};
#[derive(Clone, Copy, PartialEq)]
enum Op {
	Skip,
	Run,
	Add(usize),
	Copy(usize, usize),
}

// RFC 3284 section 5.6. Combined ADD/COPY codes are grouped by copy mode.
fn instructions(code: usize) -> [Op; 2] {
	use Op::*;
	match code {
		0 => [Run, Skip],
		1..=18 => [Add(code - 1), Skip],
		19..=162 => {
			let i = code - 19;
			[Copy(if i % 16 == 0 { 0 } else { i % 16 + 3 }, i / 16), Skip]
		}
		163..=234 => {
			let i = code - 163;
			[Add(1 + i % 12 / 3), Copy(4 + i % 3, i / 12)]
		}
		235..=246 => [Add(1 + (code - 235) % 4), Copy(4, 6 + (code - 235) / 4)],
		_ => [Copy(4, code - 247), Add(1)],
	}
}

fn take<'a>(input: &mut &'a [u8], n: usize) -> Result<&'a [u8]> {
	ensure!(n <= input.len(), "Truncated VCDIFF section");
	let (a, b) = input.split_at(n);
	*input = b;
	Ok(a)
}
fn byte(input: &mut &[u8]) -> Result<usize> {
	Ok(take(input, 1)?[0] as usize)
}
fn number(input: &mut &[u8]) -> Result<usize> {
	let mut n = 0;
	loop {
		let b = byte(input)?;
		ensure!(n < 1 << 24, "Oversized VCDIFF integer");
		n = n * 128 + (b & 127);
		if b < 128 {
			return Ok(n);
		}
	}
}

pub fn decode(mut patch: &[u8], source: &[u8], out: &mut Vec<u8>, limit: usize) -> Result<()> {
	ensure!(
		take(&mut patch, 5)? == b"\xd6\xc3\xc4\0\0",
		"Unsupported VCDIFF header"
	);
	while !patch.is_empty() {
		let flags = byte(&mut patch)?;
		ensure!(flags <= 1, "Unsupported window");
		let src = if flags == 1 {
			let len = number(&mut patch)?;
			let pos = number(&mut patch)?;
			source
				.get(pos..pos + len)
				.context("Invalid source window")?
		} else {
			&[]
		};
		let len = number(&mut patch)?;
		let mut window = take(&mut patch, len)?;
		let base = out.len();
		let end = base + number(&mut window)?;
		ensure!(
			end <= limit && byte(&mut window)? == 0,
			"Invalid target window"
		);
		let d = number(&mut window)?;
		let i = number(&mut window)?;
		let a = number(&mut window)?;
		let mut data = take(&mut window, d)?;
		let mut ops = take(&mut window, i)?;
		let mut addr = take(&mut window, a)?;
		ensure!(window.is_empty(), "Trailing window data");
		let mut near = [0; 4];
		let mut same = [0; 768];
		let mut next = 0;
		while !ops.is_empty() {
			for op in instructions(byte(&mut ops)?) {
				let size = match op {
					Op::Skip => continue,
					Op::Run => 0,
					Op::Add(n) | Op::Copy(n, _) => n,
				};
				let n = if size == 0 { number(&mut ops)? } else { size };
				ensure!(n > 0 && out.len() + n <= end, "Invalid instruction length");
				match op {
					Op::Run => out.resize(out.len() + n, byte(&mut data)? as u8),
					Op::Add(_) => out.extend_from_slice(take(&mut data, n)?),
					Op::Copy(_, mode) => {
						let here = src.len() + out.len() - base;
						let pos = match mode {
							0 => number(&mut addr)?,
							1 => here
								.checked_sub(number(&mut addr)?)
								.context("Invalid HERE address")?,
							2..=5 => near[mode - 2] + number(&mut addr)?,
							_ => same[(mode - 6) * 256 + byte(&mut addr)?],
						};
						ensure!(pos < here, "Invalid COPY offset");
						near[next] = pos;
						next = (next + 1) % 4;
						same[pos % 768] = pos;
						if pos < src.len() {
							out.extend_from_slice(
								src.get(pos..pos + n).context("Invalid source copy")?,
							);
						} else {
							let start = base + (pos - src.len());
							let stop = out.len() + n;
							while out.len() < stop {
								let count = (stop - out.len()).min(out.len() - start);
								out.extend_from_within(start..start + count);
							}
						}
					}
					Op::Skip => unreachable!(),
				}
			}
		}
		ensure!(
			data.is_empty() && addr.is_empty() && out.len() == end,
			"Incomplete VCDIFF window"
		);
	}
	ensure!(out.len() == limit, "Wrong output size");
	Ok(())
}

#[test]
fn copies_overlap_and_rejects_truncation() {
	// ADD 'X', COPY four bytes from the start of the target window.
	let patch = b"\xd6\xc3\xc4\0\0\0\x08\x05\0\x01\x01\x01X\xa3\0";
	let mut out = Vec::new();
	decode(patch, &[], &mut out, 5).unwrap();
	assert_eq!(out, b"XXXXX");
	for i in 0..patch.len() {
		assert!(decode(&patch[..i], &[], &mut Vec::new(), 5).is_err());
	}
	assert!(decode(patch, &[], &mut Vec::new(), 4).is_err());
}
