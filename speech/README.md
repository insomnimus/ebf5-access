# EBF5 speech helper

Build from the repository root with Windows x64 MSVC Rust and PowerShell 7.
Extract [prism-windows-x64.zip from Prism v0.18.4](https://github.com/ethindp/prism/releases/tag/v0.18.4)
into `.tools/prism`. Run `pwsh -NoProfile -File ./speech/build.ps1` to test, build and stage the runtime DLLs alongside `speech/target/release/ebf5-speech.exe`.

Start the helper once. Write UTF-8 lines to stdin and keep the pipe open during play.

```text
s "New game"
q "1 of 4"
```

Each line contains a command, one space and a JSON string. Use JSON escaping for quotes, backslashes and embedded newlines. Both LF and CRLF work. The helper passes true for Prism's interrupt flag on `s` and false on `q`. Queue behavior depends on the selected backend.

Malformed commands, empty strings and embedded NULs are ignored. There are no replies. Errors go to stderr. Closing stdin releases the backend and exits without waiting for queued speech to finish.
