# Windows releases

Run commands in PowerShell 7 from the repository root. See [development setup](../dev/README.md)
for FFDec, Java, Python and FFmpeg and [speech setup](../speech/README.md) for Prism and MSVC Rust.

## After changing instrumentation

Keep Steam's game closed and use a clean, supported Steam installation.
Install the local xdelta3 binding once with `python -m pip install pyxdelta==0.3.0`.
Run `./release/build.ps1 -RebuildPatches`. This builds the mod, regenerates the
two whole-file patches, verifies them with xdelta3 and tests the Rust installer on
copies of the originals. Commit the changes in `release/patches/` with the source.
Never commit files under `.tools/`.

The ordered manifest names the game first and wrapper second. Each target has
one cumulative patch based on its own pristine, decompressed SWF. No patch
depends on another release. Generation removes xdelta3 filename and checksum
extensions for the installer's RFC 3284 subset. SHA-256 covers the compressed
original, patch and complete uncompressed output. The installer recompresses
using zlib level 6 and verifies the decompressed bytes again.

The launcher, AIR descriptor, Steam native extension and wrapper handlers stay
in place. The wrapper's HTMLLoader reference becomes an AIR viewport. It loads
the game in its own application domain, then loads the mod into a child domain.
Both LocalConnection endpoints now live under the original AIR app ID.
The wrapper starts the speech helper on demand. No dev host or TCP server ships.

## Regular builds

Run `./release/build.ps1` to reuse checked-in patches. This requires neither Steam
nor pyxdelta. Add `-TestInstall` on a machine with pristine game files to test
installation, updating and restoration. Patch validation rejects changes to the
instrumentation source or patch generator until deltas are regenerated.

Ship exactly these two files from `.tools/release/`:

- `EBF5-Access-Setup.exe` is the x64 Windows installer. Online mode uses Windows
  curl over HTTPS and the public releases API for `insomnimus/ebf5-access`.
- `EBF5-Access.zip` is the archive for both installation modes. Keep this asset
  name across tags. It includes the patches, mod, factory files, speech runtime,
  licenses, README, the player guide in `guide/` and the Rep guide. Add a root `MANUAL.md` when available.

## Publishing

The **Windows release** workflow builds both assets and publishes a GitHub
release with generated notes when you push a new annotated version tag.
There is no draft review step. Before tagging, verify permissions for all bundled
sounds and third-party binaries. Use a disposable Steam test profile to check
Steam overlay, playtime, achievements, window sizing, speech, keyboard input,
and a save/load round trip.

Tag the commit you want to ship and push that tag:

```powershell
git tag -a v0.1.0 -m "EBF5 Access v0.1.0"
git push origin refs/tags/v0.1.0
```

Use `vMAJOR.MINOR.PATCH` for stable releases or a suffix such as
`v0.1.0-beta.1` for a GitHub prerelease. Lightweight tags, unrelated tags
and updates to existing tags skip the build. To retry a failed build,
rerun the workflow from GitHub Actions.

## Recovery

Setup stages replacements under `.ebf5-access-setup` in the game folder, checks
both original backups, then renames files into place. A failed rename rolls back
completed moves. If setup is interrupted, keep the staging folder and
`ebf5-access/originals` until the original files have been recovered. Compare
hashes with `release/patches/manifest.json`. Steam file verification can also
restore stock game files. Keep personal files under `ebf5-access/user`.
