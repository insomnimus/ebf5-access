param([switch]$RebuildPatches, [switch]$TestInstall)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot/.."
$PSNativeCommandUseErrorActionPreference = $true

./dev/dev.ps1 release
if ($LASTEXITCODE) { throw 'Mod build failed' }
if ($RebuildPatches) {
    python -B release/patches.py
    if ($LASTEXITCODE) { throw 'Patch generation failed' }
}
python -B release/patches.py --check
if ($LASTEXITCODE) { throw 'Patch validation failed' }
./speech/build.ps1
cargo test --release --locked --manifest-path installer/Cargo.toml
if ($LASTEXITCODE) { throw 'Installer tests failed' }
cargo build --release --locked --manifest-path installer/Cargo.toml
if ($LASTEXITCODE) { throw 'Installer build failed' }
python -B release/package.py
if ($LASTEXITCODE) { throw 'Packaging failed' }
if ($TestInstall -or $RebuildPatches) {
    cargo test --release --locked --manifest-path installer/Cargo.toml -- --ignored --nocapture
    if ($LASTEXITCODE) { throw 'Install test failed' }
}
Copy-Item installer/target/release/ebf5-access-setup.exe .tools/release/EBF5-Access-Setup.exe -Force
Get-FileHash .tools/release/EBF5-Access.zip, .tools/release/EBF5-Access-Setup.exe
