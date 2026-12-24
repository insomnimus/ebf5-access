$ErrorActionPreference = 'Stop'
$originalPath = $env:PATH
Push-Location $PSScriptRoot
try {
    $bin = '../.tools/prism/dynamic/release/bin'
    if (!(Test-Path "$bin/prism.dll")) {
        throw 'Extract prism-windows-x64.zip into .tools/prism first. See speech/README.md.'
    }
    $env:PATH = "$(Resolve-Path $bin);$env:PATH"
    cargo test --locked
    if ($LASTEXITCODE) { throw 'Tests failed' }
    cargo build --release --locked
    if ($LASTEXITCODE) { throw 'Build failed' }
    Copy-Item "$bin/*.dll" target/release/
} finally {
    $env:PATH = $originalPath
    Pop-Location
}
