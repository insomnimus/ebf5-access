# EBF5 Access feasibility

## Installed Steam build

Read-only inspection of the local Windows installation found the following startup sequence.

1. `Epic Battle Fantasy 5.exe` and the bundled Adobe AIR 21.0.0.215 runtime are both x86 (PE machine 0x014c).
2. `META-INF/AIR/application.xml` identifies the application as `EpicBattleFantasy5`, lists desktop and extendedDesktop profiles, and starts `wrapper.swf`.
3. The wrapper contains references to HTMLLoader and `wrapper.html`. The HTML embeds `Epic Battle Fantasy 5.swf` as a Flash object. Put AIR-specific operations in the wrapper.
4. Both compressed SWFs contain ActionScript 3 bytecode. The game contains `app#EpicBattleFantasy5:EBF5toWrapper` and `EBF5toGame`. The wrapper contains `EBF5toWrapper` and `localhost:EBF5toGame`. Both reference LocalConnection and unlockMedal. Inspect that method's call sites to confirm the sender and receiver before editing. [AIR LocalConnection reference](https://airsdk.dev/reference/actionscript/3.0/flash/net/LocalConnection.html)

The wrapper also contains save, Steam and display handling. Preserve it. The bundled README describes the standalone Flash path as lacking Steam features and using separate saves.

### SHA-256 fingerprints of installed originals

- `wrapper.swf` (one DoABC block) — `49a8369e9706211870d16babcab66db6803a747c48bcd84fb61eb4cafdcca139`
- `Epic Battle Fantasy 5.swf` (two DoABC blocks) — `c480ff0f61feb48cf8815a00ba6a6ddd4bcca20eaeaa82158981d2c3b0ae2b92`

## Recommended speech path

Use an x64 Windows helper on x64 Windows. [Prism v0.18.4](https://github.com/ethindp/prism/releases/tag/v0.18.4) lists standalone Windows x64 and ARM64 packages. No separate Win32 package was listed. An x86 AIR process cannot load an x64 DLL directly.

1. Test a console helper with the matching x64 DLL, import library and headers. Load Prism from the helper directory. Follow the [Prism C API example](https://github.com/ethindp/prism) to initialize once, create a backend, log its name, speak UTF-8 text with interrupt control, then free the backend and shut down on EOF. Verify the intended screen reader actually receives speech. Hearing generic TTS alone is insufficient.
2. On a working copy, check [NativeProcess.isSupported](https://airsdk.dev/reference/actionscript/3.0/flash/desktop/NativeProcess.html) in the wrapper. Its bytecode references NativeProcess and QRes.exe. Start the fixed helper executable once and write a startup announcement to stdin. Drain output and error streams, handle exit, and keep gameplay usable if speech fails.
3. Add a dedicated speech method to the wrapper's LocalConnection receiver. Accept bounded text and an interrupt flag only. Send a test announcement from a game keypress using the existing sender. Then connect one real menu focus change. Check rapid navigation, Unicode, duplicate announcements, normal Steam startup and clean shutdown.

If in-process loading is required, first verify a Win32 Prism build and its dependencies. Implement a Windows-x86 [AIR Native Extension](https://airsdk.dev/docs/building/using-native-extensions) exposing speech via [ExtensionContext](https://airsdk.dev/reference/actionscript/3.0/flash/external/ExtensionContext.html). Register a separate extension ID and mirror the installed FRESteamWorks extension layout. Its extension.xml declares a native DLL, initializer and finalizer. Prism alone does not provide that AIR interface. Test deployment against the bundled runtime.

## Modding workflow

[Kupo Games documented Tough Love](https://kupogames.com/2021/08/16/ebf5-tough-love-mod/) as a Discord-distributed patch. No general-purpose EBF5 plugin loader was verified. The [developer's class source announcement](https://kupogames.com/2020/03/15/ebf5-mods-and-source-code/) says animation assets were omitted, preventing a full rebuild.

Use [JPEXS FFDec](https://github.com/jindrapetrik/jpexs-decompiler/wiki/Features) to inspect selected methods. Prefer small bytecode edits with reproducible patches against verified originals. [EBF5 Main issue 2413](https://www.free-decompiler.com/flash/issues/2413-ebf5-main-script-doesn-t-correctly-recompile-with-and-without-deobfuscation) reports a recompile bug fixed in nightly 3050. Test unchanged behavior before adding hooks. Distribute mod code and patches, keeping game files and saves local.

Static inspection only. No runtime, decompiler round-trip or screen reader test has been performed.
