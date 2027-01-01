# EBF5 development host

From the repository root, use PowerShell 7.2+, JDK 8 (both `java` and `javac` on PATH), Python 3.11, FFmpeg (both `ffmpeg` and `ffprobe` on PATH) and the Steam Windows install. Extract the [FFDec 26.6.0 portable zip](https://github.com/jindrapetrik/jpexs-decompiler/releases/tag/version26.6.0) under `.tools/ffdec` for its flashlib SWCs and Java library. The build downloads and checks the Flex 4.6 compiler on first use.

```powershell
pwsh -NoProfile -File dev/dev.ps1 start -CaptureOnly
python dev/client.py status
python dev/client.py state
python dev/client.py tree --depth 1
python dev/client.py log
```

The launcher copies the installed runtime and launcher to ignored `.tools/dev`, prepares an instrumented Game.swf there and waits for the first mod generation. Never distribute that directory. Close the Steam game first and keep it closed during development. The game probes the original wrapper through LocalConnection. With the wrapper absent, two initial status errors are normal and the game switches to its standalone save behavior. This host has its own AIR app ID. Test Steam integration and .meow saves separately.

## Diagnosing freezes

Both dev launch modes start a hidden 32-bit Windows PowerShell monitor after the host is ready. It checks the game window independently of the dev server. After two consecutive unresponsive checks it saves two native minidumps and thread reports two seconds apart under `.tools/dev/hangs/<timestamp>-<pid>/`. Leave the game open for about 20 seconds after a freeze to allow capture. The monitor rearms after the window responds and exits with the game. Check `.tools/dev/hang-monitor.err` for startup errors.

The dev host records log messages, speech requests and navigation key codes (Enter, Escape, Page Up/Down, Home, End and arrows) in `.tools/dev/activity.jsonl`. It keeps one previous segment. The monitor copies both available segments into each incident folder. Read the previous segment first and look for the latest start marker. Dumps and speech can contain private data. Keep them local and delete old incident folders when finished. Direct Steam launches without the dev host do not run these diagnostics.

## Steam development

Leave the EBF5 Access release installed. With the game closed, run `./start.ps1 -Steam -Compile` from the repository root. Omit `-Compile` to reuse the last build. Use `./reload.ps1 -Compile`, `./reload.ps1` or `./dev/dev.ps1 watch` as usual. Check for `"steam": true` in `python dev/client.py status`. Close the game normally. The dev server rejects `quit` in this mode.

Steam handles launch and achievements. This session uses real saves, installed settings, labels, macros and factory data. Use the isolated host for automation. Adding `-CaptureOnly` only silences speech. Changes to instrumentation require an updated installed release.

Steam start, reload and watch copy the checkout’s `factory/` tree into the Steam installation’s `ebf5-access/factory/` before loading the mod, even when you skip compilation. Reload and watch detect Steam through the dev server. These changes persist after exit. Matching files are overwritten, extra files are retained and `user/` is untouched.

The script checks both installed SWFs against the installer record and temporarily replaces `ebf5-access/AccessMod.swf` with the dev host. After startup or timeout it restores the installed mod. The running host reads the mod and speech helper from this checkout's `.tools/dev`. Normal Steam launches and release builds stay independent of the dev server.

If PowerShell is killed during startup, close the game and check the installation's `ebf5-access` folder. If `AccessMod.swf` still matches `.tools/dev/Host.swf`, restore `AccessMod.swf.before-dev` over it. Remove any leftover `AccessMod.swf.dev-new` before retrying.

## Game instrumentation

When the release is installed, both `start.ps1` and `dev/dev.ps1 start` use the original game SWF from `ebf5-access/originals` in the Steam folder. Without that backup they use the game SWF in the installation root. Both paths require the supported original hash. Only the copy under `.tools/dev` is instrumented.

`itemObtained` records a positive inventory change with `source` (steal, drop, treasure or shop), `type`, `id`, localized `name` and `amount`. The patch observes quantity and ownership writes in the four grant methods, excluding initialization, save loading and forge previews. Shop and treasure menus keep their own announcements. Steals and drops are spoken with the combat results and included in the battle log.

To check Steal Item, take separate speech and event cursors before committing the skill. On success expect one steal event before display style 75, then one matching item announcement with the damage when the action advances. If dialogue opens, advance it before checking speech. A miss should produce neither a steal event nor an item announcement. For treasure, verify that an already-owned equip or spell produces no new event.

`mod/GameEvents.as` owns the bridge listener and routes combat and medal events. The hook in `Medals.unlock` emits `medalUnlocked` after the successful unlock flag write. Compare its `id` and `name` with speech on the next frame. Save loading and repeated unlock attempts should emit nothing.

On start, `instrumentation/prepare.py` checks the installed SWF against the original SHA-256 in RESEARCH.md. It compiles the bridge, uses FFDec to insert calls into the game ABC, then replaces only the development copy. The cache checks the patch sources and output hash. Restart after changing instrumentation. If the original hash changes, review the new methods before updating the fingerprint.

Edit `mod/CombatEvents.as` and reload to change grouping or speech. The bridge keeps a bounded history and pending action data across mod generations. Run `python dev/client.py events --since 0` and pass the returned `next` as the next cursor. Repeated idle advances are suppressed. Compare hit and hitResolved HP with display amounts to distinguish overkill from HP loss. Check failures and the host log for listener exceptions.

For action timing, `select` is the player commitment point. The same action can trigger `skill`, animation, cast and multiple hit events. Announce it once and preserve that decision through tutorial dialogue and reloads. The next `advance` closes the group. Synthetic weather and summon casters must never speak as combatants.

Enemy action animations use `mod/FoeMoves.as` immediately. For an unclassified animation, keep “acts” pending across dialogue and reloads. When Lance plays `shoot1` and casts `Plasma`, expect only “Lance uses Plasma Shot” in both speech and the battle log. If still unknown, announce “acts” once before the first hit, reinforcement or reported result, or when the action ends without results. Check that a subsequent action after `advance` still gets its own announcement. Run `python -B dev/foe_moves.py --audit` to review classifications from the local FFDec export. Run without flags to regenerate the table or with `--check` to verify it. Normal builds use the checked-in table. Only add rules for complete methods with predictable behavior across branches and difficulty levels.

Use the post-return hooks for arrivals. `waveResolved` sees the complete roster and updated foe bars. `reinforcement` reads the slot replaced by Foe.makeFoe. The game also calls nextWave on victory, so check Battle.end before announcing entrants.

Run `python -B dev/combat_events.py` in capture-only mode on an English solo Matt turn against Water Slimes. It reloads twice, consumes a Defend turn, advances any battle dialogue and checks that action speech precedes separate result speech.

To check **Announce effects applied by weather**, disable it during Sandstorm or Rain and compare the next turn's events, speech and combat log. Dry or Wet from weather should have `weather: true`, appear in the log and stay silent. A summon applying the same status should still speak. Both can use the same caster. When replaying those weather events, use `Spells.weatherPlaceholder` as the selected skill because `Skills.initWeather` sets it before the hits.

## Working loop

`mod/GameState.as` reads the native interface for input routing, page updates and menu sounds. Compare `state.nativeUI` (native screen, map panel path, movement routing and shop type) with `gui` (accessible focus and actions). Native panel names can differ from shortcut names, such as `minimap` and `overworld.map`. Movement routing only indicates whether the interface allows map input. The player can still be busy.

Run `python -B dev/shop.py` facing shop0 on map 153 with enough funds for the first material. It navigates Buy and Sell through menu actions, compares quantity and total price against the native display, and checks focus restoration after Escape and Cancel. It never confirms a trade.

- Run `pwsh -NoProfile -File dev/dev.ps1 watch` in another terminal. It builds once and polls `mod/**/*.as` and MP3 and WAV files under `extra-sounds/` every 500 ms. Ctrl+C stops watching.
- For a single rebuild and swap use `pwsh -NoProfile -File dev/dev.ps1 reload`. Use `build` for an offline compile of both SWFs.
- Run `python dev/client.py reload` to reload the last compiled SWF without rebuilding.
- Use `python dev/client.py quit` to exit. Restart after changing files in `dev/host`.
- On a fresh session at language selection, `python -B dev/smoke.py` selects English, opens Options, reloads three times and checks for duplicate key handling. It also checks speech and screenshots, then returns to the title. Run with `-CaptureOnly` to include the queued speech test.

From the English overworld with default bindings, run `python -B dev/overworld.py` to check cursor movement, bearings, sound rotation, all 12 page shortcuts, inventory tabs, item buffers, skill lists and comparisons, character stats, speech and Escape. Use `wait overworld` after closing dialogue. The `state` command reports player coordinates, facing, movement status and the tile and object ahead. The `gui` command lists the active shortcuts.

Run `python -B dev/combat.py` from `combat.bottom` on an English turn with default bindings, Matt alone, two enemies in the first two slots and no Limit Break. It checks lanes, buffer wrapping, scan visibility, search, group targeting and focus restoration. It cancels Attack and Scan Foes before execution.

The persistent host owns the game Loader and TCP listener. Each rebuild gets a new child ApplicationDomain of the game domain. Get game classes via `domain.getDefinition("Game")`. Keep mod constructors free of side effects. Attach listeners in `start` and release all listeners, timers and references held by game objects in `dispose`. Handle partial startup in disposal. The host starts the candidate before retiring the previous generation. A load or startup error keeps the old module active. Changes already made to game state are not rolled back.

The `state.scanner` object reports the active category, sorting mode, zero-based selection (-1 for none) and ordered items with stable IDs, coordinates and Manhattan distances from the cursor in `nearestCursor` mode and from the player otherwise.

Build, start and reload copy `factory/` into `.tools/dev/ebf5-access/`. Watch also tracks factory JSON and Rep script changes. Ship the same `factory/` directory under `ebf5-access/` beside the launcher. Leave `user/` intact on updates.

Use the scanner item's `labelKey` in `factory/overworld-name-overrides/<code>.json` or `user/overworld-name-overrides/<code>.json`. Map keys use `map:21`, named objects use `map:21:push2`, and unnamed tiles use `map:21:tile:12,6`. The scanner's `id` remains separate for navigation and numbering. Both files map keys to strings such as `"Outside {0}"` or `"Game console"`. The optional `{0}` inserts the default name. User entries take precedence within the active language (`en`, `es`, `pt`, `fr`, `de`, `pl`, `ru`, `zh-Hans`, `zh-Hant`, `vi`, `ko`, `ja`). Reload after manual edits. Known exits resolve the destination map before applying any label specific to the exit. Interaction requirements are added after resolving the name.

The `state.cursor` object reports the cursor coordinates, tile ID, occupancy, follow setting, successful sound count and most recent sample number (1–2 for open tiles, 1–3 for occupied tiles).

The `state` fields `footsteps` and `wallBumps` count successful sound starts since the last mod reload. With sound enabled, expect one footstep per player tile moved or one bump for each blocked WASD step. Shift+Arrow cursor steps bump at map boundaries and when entering walls (1, 14, 68, 69). Movement inputs while busy produce no bump. `state.wallGains` reports the last bump's left and right channel gains. `state.cues` counts successful menu open, close, selection and dialogue begin and end sound starts since reload.

From the title screen with default bindings, run `python -B dev/dialogue.py` to start a new game and test the opening scene. It leaves the player in Matt's house. The inspector exposes `dialogue.advance` and `dialogue.repeat` while the dialogue box is open.

## Driving the mod

Use `input mod.open` or `key 121 --alt` to toggle the mod menu. The inspector reports `mod.capture` while waiting for a key and `mod.confirm` while waiting for Enter or Escape. For example, `key 75 --ctrl --alt --shift` sends Ctrl+Alt+Shift+K.

The dev host keeps game saves and options in `%APPDATA%\org.ebf5access.dev\Local Store\#SharedObjects\Game.swf`. Back up `.tools/dev/ebf5-access/user/` before cleaning the build directory. It contains `config.json` and `overworld-name-overrides/`. Missing files are imported from the previous `ebf5-access/` in Local Store, then from the old layout beside the launcher. The oldest `ebf5-access.json` in Local Store remains a config fallback.

When the wrapper probe fails, the development SWF loads `EBF5options.sol` once and applies saved fullscreen mode to the AIR stage. To check persistence, change music to a distinctive value and toggle fullscreen in Options. Restart the host and verify both settings and the actual window mode. A mod reload alone keeps the running game in memory.

The `bindings` object maps stable action IDs to chords such as `Ctrl+75` or to `null` for explicitly unbound actions. Missing entries inherit the current defaults. Explicit choices are resolved before defaults. The smoke suite expects default bindings, exercises a rebind across reload and resets the test bindings.

Both the smoke and overworld tests use the same Options checks. They exercise pickers, checkboxes and volume steps, cycle through all 12 languages, verify localized speech and focus restoration, and return to English.

For silent automation use `start -CaptureOnly`. For real speech, build with `./speech/build.ps1` first and omit `-CaptureOnly`. The launcher stages the executable and DLLs. The host starts the helper on the first announcement and keeps it across reloads. Restart the host after rebuilding Rust.

```powershell
python dev/client.py wait language
python dev/client.py speech --since 0
python dev/client.py input ui.activate
python dev/client.py wait intro
python dev/client.py input ui.activate
python dev/client.py wait title
python dev/client.py gui
```

The example selects English and skips the intro. Each menu announces focus automatically. Use `ui.up`, `ui.down`, `ui.left` and `ui.right` for the arrow keys, `ui.first` and `ui.last` for Home and End, `ui.activate` for Enter and `ui.back` for Escape. Left and Right adjust sliders. Use `ui.fineLeft` and `ui.fineRight` for Shift plus Left or Right. The `gui` command includes each item’s role and value. Picker screens use names such as `picker.language`. The inspector also supports linear traversal with `ui.previous` and `ui.next` and repeating the label with `ui.read`. Focus is -1 while no controls are available.

The host captures the latest 500 announcement requests across reloads. Pass the previous response's `next` as `--since` to read only new requests. A positive `dropped` counts overwritten entries. Cursors belong to one host session. The `sent` flag confirms a pipe write, not audible playback. Check `log` for Prism errors. Use the same callback passed into `AccessMod.start` for all future speech so tests observe it.

## Running Rep scripts

For overworld puzzles, run `python -B dev/puzzle.py` on an idle map.
See [PUZZLES.md](../PUZZLES.md) for snapshot comparisons, block search,
Rep simulation and tests.

Add bundled scripts to `factory/macros/<map_id>/` and run `./dev/dev.ps1 reload` to copy them into the development install. Personal scripts go in `.tools/dev/ebf5-access/user/macros/<map_id>/`. Use `python dev/client.py reload` after editing files in the install. Opening the panel rechecks the in-memory scripts for the current map. The Rep header determines which map a script runs on.

Run `python -B dev/macros.py` from an idle English overworld with default bindings. It temporarily installs test files in both directories, reloads, removes the files and checks the in-memory catalog, preflight speech, tab navigation, cancellation and completion. It reloads again on exit. Use `overworld.macros` (M) to open the panel. Its screens are `macro.available`, `macro.all` and `macro.errors`. The picker labels Quiet, Default, Verbose and Debug correspond to `quiet`, `default`, `actions` and `verbose` in the interpreter.

### Developer playback controls

Load a [Rep](../REP.md) file from the client, then start playback on the matching idle overworld. Loading validates the whole script and keeps it in memory until another load or mod reload. A failed load clears the previous script. Only the client reads the file. The JSON request, including the escaped source, must fit in the host's 4096-byte limit.

```powershell
python dev/client.py rep.load example.rep --verbosity actions
python dev/client.py input rep.check
python dev/client.py rep.status
```

Choose `quiet`, `default` (the fallback), `actions` or `verbose` at load time. In Python, use `request("rep.load", source=source, filename="example.rep", verbosity="verbose")`. Check `request("rep.status")` for the state, next or pending statement, and errors. The following actions are rebindable under Overworld → Macros. Use these controls for client-loaded scripts. During panel playback any player input cancels the run.

| Default | Input action | Effect |
| --- | --- | --- |
| Ctrl+F5 | `rep.run` | Start a full run with fresh preflight checks |
| Ctrl+F6 | `rep.debug` | Start paused before the first statement |
| Ctrl+F7 | `rep.advance` | Execute one statement or one reached branch test |
| Ctrl+F8 | `rep.pause` | Pause at the next statement boundary |
| Ctrl+F9 | `rep.resume` | Continue automatically |
| Ctrl+F10 | `rep.cancel` | Cancel, also available through Stop movement (G) |
| Ctrl+F11 | `rep.check` | Run preflight only |
| Ctrl+F12 | `rep.error` | Read the next diagnostic, cycling through the list |

During playback the state is `running`, `paused` or `busy`. Wait for a pending action to finish before advancing again. A successful requirements check returns `ready`. Other outcomes are `completed`, `exited`, `failed` and `cancelled`. A menu, dialogue, combat, manual movement, mouse press, map change or reload cancels playback. The current native step may finish.

For in-mod callers, use the existing `MenuDriver.rep` instance. Call `load(source, filename, verbosity)` then `start(stepping, requirementsOnly)`. The menu calls `tick()` each frame. `step()` advances a paused interpreter and returns whether execution has ended. Asynchronous work continues on subsequent frames. Script failures are reported through speech and `inspect().errors`. Use `RepHandles` to supply a different world adapter.

Run `python -B dev/rep_playback.py` on an idle English overworld with default bindings. The walking case runs on map 177 at 13,4 and returns to that position. Other cases stay on the current tile.

## Control commands

Run `python -B dev/rep.py` against a loaded mod to check the Rep syntax examples, validation and diagnostics. The Python client accepts `request("rep.parse", filename="example.rep", source=source)` within the normal request size limit. This parses text in memory and checks item names against the game's item definitions. It never runs the macro.

The reply contains `errors` and `program`. Any error makes `program` null. A valid program contains the original source, header, preflight and action lists, and the two markers. Node offsets `start` and `end` are zero-based UTF-16 indices with an exclusive end. Lines and columns start at one. Branches contain ordered `tests` with individual header spans and bodies, plus an optional `otherwise` list.

Prefix commands with `python dev/client.py`. Python automation can import `request` from client.py, as in smoke.py.

| Command | Result |
| --- | --- |
| status | Host uptime in ms, load status and mod generation |
| gui | Current mod screen, item labels, zero-based focus and available actions |
| input ui.next | Invoke a named action on the current screen |
| wait title --timeout 10 | Wait for controls on a screen, or use ready to wait for the module |
| speech --since 0 | Read indexed speech requests and the next cursor |
| events --since 0 | Read the last 500 combat and medal events, bridge status and next cursor |
| say "Test" --queue | Probe the speech path. Omit --queue to interrupt |
| screenshot | Save the 1000 by 560 game display to screenshot.png in AIR app storage, replacing the last capture, and return its path |
| state | Game mode, frame, root name, map, battle, focus, game error count and native dialogue state. In map mode, map comes from MapData. Dialogue is null when closed, otherwise it reports the textbox frame, page counter and more flag independently of mod focus. |
| log | Last 100 in-memory events including reloads, errors, game key codes and state changes |
| tree [path] --depth 2 | Visible display objects, text, frame and mouse listeners. Up to 500 rows. Start at depth 1 and narrow to a subtree. |
| click 1/6 | Dispatch mouse down, up and click to a display object while attached |
| key 13 | Dispatch key down and up for a Flash key code to focus or stage. Add `--shift` for fine slider adjustments. To hold a key, use `--phase down` and release it with `--phase up`. |

Paths are zero-based display child indices from the game root (`.`). Inspect them again after screen changes. Synthetic events do not move the OS pointer, simulate timing or enforce hit testing. Some controls require specific event targets. Game mode can say main menu during language selection, so check the tree.

The dev server listens on `127.0.0.1:48551` once the game initializes. Closing the game window, unloading the game SWF or sending `quit` shuts down the host and server together. Any local process can issue commands without authentication. Each connection accepts one newline-terminated UTF-8 JSON request such as `{"cmd":"status"}`, up to 4096 bytes including the newline. No command accepts executable code or a file path. Keep the host out of release builds.
