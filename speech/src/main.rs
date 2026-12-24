use std::{
	ffi::{
		c_char,
		c_void,
		CString,
	},
	io::{
		self,
		BufRead,
	},
	ptr,
};

#[link(name = "prism", kind = "raw-dylib")]
extern "C" {
	fn prism_init(config: *mut c_void) -> *mut c_void;
	fn prism_shutdown(context: *mut c_void);
	fn prism_registry_create_best(context: *mut c_void) -> *mut c_void;
	fn prism_backend_free(backend: *mut c_void);
	fn prism_backend_speak(backend: *mut c_void, text: *const c_char, interrupt: bool) -> i32;
}

fn parse(line: &[u8]) -> Option<(CString, bool)> {
	let (interrupt, json) = match line {
		[b's', b' ', rest @ ..] => (true, rest),
		[b'q', b' ', rest @ ..] => (false, rest),
		_ => return None,
	};
	let text = serde_json::from_slice::<String>(json).ok()?;
	if text.is_empty() {
		return None;
	}
	// Prism uses NUL-terminated UTF-8. Reject embedded NULs instead of truncating.
	Some((CString::new(text).ok()?, interrupt))
}

fn commands(input: impl BufRead, mut speak: impl FnMut(CString, bool)) -> io::Result<()> {
	for line in input.split(b'\n') {
		if let Some((text, interrupt)) = parse(&line?) {
			speak(text, interrupt);
		}
	}
	Ok(())
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
	// All Prism calls stay on this thread. Release the backend before its context,
	// including on a read error or when the game closes the pipe.
	unsafe {
		let context = prism_init(ptr::null_mut());
		if context.is_null() {
			return Err("Prism initialization failed".into());
		}
		let backend = prism_registry_create_best(context);
		if backend.is_null() {
			prism_shutdown(context);
			return Err("No Prism speech backend available".into());
		}
		let result = commands(io::stdin().lock(), |text, interrupt| {
			let code = prism_backend_speak(backend, text.as_ptr(), interrupt);
			if code != 0 {
				eprintln!("Prism speech error {code}");
			}
		});
		prism_backend_free(backend);
		prism_shutdown(context);
		result?;
	}
	Ok(())
}

#[cfg(test)]
mod tests {
	use super::*;

	#[test]
	fn ignores_empty_utterances() {
		assert!(parse(br#"s """#).is_none());
	}

	#[test]
	fn dispatches_in_order_and_recovers_after_bad_input() {
		let input = "s \"Hello, 世界\"\r\nq \"a\\nb\\\"c\"\ns null\nq \"\\u0000\"\nx \"no\"\ns \"\\ud83d\\ude00\"\n";
		let mut calls = vec![];
		commands(input.as_bytes(), |text, interrupt| {
			calls.push((text.into_string().unwrap(), interrupt));
		})
		.unwrap();
		assert_eq!(
			calls,
			[
				("Hello, 世界".into(), true),
				("a\nb\"c".into(), false),
				("😀".into(), true)
			]
		);
	}
}
