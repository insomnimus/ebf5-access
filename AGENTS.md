# EBF5 Access
EBF5 Access is an accessibility mod for [Epic Battle Fantasy 5](https://store.steampowered.com/app/432350/Epic_Battle_Fantasy_5/), making the game suitable for 100% blind, keyboard-only play.

The goal is complete keyboard-only accessibility, including menus,
dialogue, combat, inventory, exploration and overworld navigation.

Read [readme-dev.md](readme-dev.md) for current capabilities, keyboard
controls and repository structure. The root README.md is for players.

# Game Facts
- Install dir: `C:\Program Files (x86)\Steam\steamapps\common\Epic Battle Fantasy 5`
- Game stack
	* `Epic Battle Fantasy 5.exe`: 32-bit AIR launcher
	* `Adobe AIR.dll`: Adobe AIR 21.0.0.215 runtime
	* `wrapper.swf`: Desktop integration
	* `wrapper.html`: Embeds the actual game
	* `Epic Battle Fantasy 5.swf`: Game logic and assets, approximately 288 MiB
	* `FRESteamWorks.dll`: Native Steam integration

# Repository Structure
- `mod/`: Reloadable ActionScript 3 accessibility mod.
- `instrumentation/`: Build-time SWF patcher and persistent event bridge.
- `dev/`: Development tooling, automation client and integration tests.
- `dev/host/`: Persistent AIR host, dev server and speech bridge.
- `speech/`: Native Rust speech helper using Prism.
- `decompiled/`: Local decompiled game source, gitignored.
- `.tools/`: Local dependencies and development runtime, gitignored.
- `readme-dev.md`: Feature reference, repository structure and development workflow.
- `RESEARCH.md`: Initial technical research.

# Architecture
- The game is written in ActionScript 3 (AS3).
- The original game communicates with its AIR wrapper via LocalConnection.
    * Game to wrapper: `app#EpicBattleFantasy5:EBF5toWrapper`
    * Wrapper to game: `localhost:EBF5toGame`
- Development uses a separate AIR host that loads an instrumented copy of the game SWF.
- The development host bypasses the original Steam wrapper.
- The persistent host owns the game, speech helper and dev server.
- Accessibility functionality belongs in the reloadable mod.
- Access game classes through `domain.getDefinition()`.
- Keep the persistent host small and independent of game-specific logic.

# Combat instrumentation
- On start, `instrumentation/prepare.py` verifies the installed SWF hash,
  compiles AccessBridge and uses FFDec via CombatHooks.java to insert
  AVM2 calls. Only the cached `.tools/dev/Game.swf` is patched.
- Restart the dev host after changes under `instrumentation/`. For speech,
  grouping and event interpretation, edit `mod/CombatEvents.as` and reload.
- AccessBridge dispatches synchronously. Its session retains event history
  and unfinished actions across generations. Never store mod objects or
  callbacks in the session. Only the active listener may detach itself.
- Announce committed moves before hits. Selection, skill use, animation,
  casting and individual hits may describe one action. Group results by
  target until the game advances. Announce entrants after the wave or
  reinforcement has refreshed the foe bars. Respect scan visibility.
- Compare `events --since <cursor>` with `speech --since <cursor>` using
  separate cursors. See dev/README.md for the capture-only combat tests.
- Steam releases must preserve the original launcher and wrapper integration.
  The isolated dev host and server are development tools only.
- After editing instrumentation or the patch generator, run
  `./release/build.ps1 -RebuildPatches` against pristine Steam files and
  include the regenerated `release/patches/` files with the changes.
  See `release/README.md`. Keep one whole-file xdelta3 patch per original
  SWF in manifest order. Recompress with zlib level 6 on install.

# Development Workflow
- Run commands from the repository root using PowerShell 7.
- Read `dev/README.md` for detailed development instructions.
- Use the development server proactively to investigate, reproduce,
  implement and verify accessibility features and bug fixes.
- Prefer independently reproducing issues over asking the user to
  describe game state or manually test routine changes.
- Keep the installed Steam game closed during development.
- Use capture-only mode by default when performing automated testing.

## Development Commands
- Start silently: `./dev/dev.ps1 start -CaptureOnly`
- Start with speech: `./dev/dev.ps1 start`
- Build: `./dev/dev.ps1 build`
- Hot-reload: `./dev/dev.ps1 reload`
- Watch for changes: `./dev/dev.ps1 watch`
- Integration tests: `python -B dev/smoke.py`
- Stop: `python dev/client.py quit`

## Dev Server
Prefix the following commands with `python dev/client.py`.

- `status`: Host health and loaded mod generation.
- `state`: Current game state.
- `gui`: Accessible interface, focus and available actions.
- `input <action>`: Invoke a named accessibility action.
- `speech --since <cursor>`: Retrieve announcement history.
- `events --since <cursor>`: Retrieve combat events and listener failures.
- `wait <screen>`: Wait for an interactive screen.
- `tree`: Inspect the underlying Flash display tree.
- `click <path>`: Activate a display object.
- `key <code>`: Dispatch a keyboard event.
- `screenshot`: Capture the game display.
- `log`: Retrieve runtime diagnostics.
- `reload`: Reload the last compiled mod.

Python automation can import `request` and `wait` from `dev/client.py`.

## Testing
- Verify accessibility features through the same navigation and
  announcement paths used by players.
- Prefer named input actions over synthetic mouse clicks when testing
  accessible navigation.
- Use raw display tree inspection and clicks to investigate unsupported
  interfaces and establish reproduction conditions.
- Use screen waits instead of arbitrary sleeps whenever possible.
- Use speech history to verify announcements, ordering, interruption
  flags and duplicate speech.
- Capture-only testing verifies speech requests. Actual screen reader
  behavior requires testing with the native helper.
- Add regression tests for reproducible bugs where practical.
- Check runtime diagnostics after changes.
- Do not modify the user's actual saves during automated testing.

# Overworld Puzzle Macros
- Start with `python -B dev/puzzle.py` on an idle map. Use `--diff` after
  interactions. See PUZZLES.md for solving, simulation and engine notes.
- Read REP.md for syntax and dev/README.md under Running Rep scripts for
  playback. Bundle UTF-8 scripts in `factory/macros/<map_id>/`. Use
  `factory/macros/67/block-puzzle.rep` as a fresh-start example.
- Use native instance names and anchor coordinates. Check every occupied
  cell for shaped blocks. Use move for destinations, step for exact routes
  and move, turn, bare activate for directional pushes.
- Require the fresh puzzle layout before `start`. Use a short `assert-on`
  per block. If a block has moved, ask the player to leave and re-enter
  the map. Skip intermediate position checks for resuming unless requested.
  Verify each consequential interaction before continuing.
- Leave rewards, chests and combat to the player unless requested.
- Dry-run drafts with `--simulate FILE`. Verify with rep.load, rep.check,
  rep.run, rep.status, speech and the actual puzzle state on a test save.
  Prefer existing Rep features over interpreter changes.

# Hot Reloading
- Changes under `mod/` support hot-reloading.
- Changes to `dev/host/` require restarting the development host.
- Changes to the Rust helper require rebuilding and restarting the host.
- Keep constructors free of side effects.
- Initialize resources in `start`.
- Release listeners, timers and references in `dispose`.
- Disposal must tolerate partially initialized modules.
- Never leave callbacks from previous generations attached to game objects.
- Ensure repeated reloads do not accumulate listeners or duplicate speech.

# Speech
- Speech is provided through Prism using a standalone x64 Rust helper.
- The AIR runtime is 32-bit.
- Build the helper with `./speech/build.ps1`.
- Read `speech/README.md` for native build and protocol details.
- Route all mod announcements through the provided speech callback.
- This ensures announcements are observable through the dev server.
- Default to interrupting speech. Queue only when explicitly requested.

# Localization
- Support all 12 game languages. Follow Options.language at runtime,
  including changes made with the mouse and after hot reloads.
- Reuse localized game labels and content. Put all mod-authored player
  text in mod/Localization.as and supply every translation with each new key.
- Use complete templates for phrases whose word order varies by language.
  Keep action IDs, role IDs and diagnostic output stable across languages.
- Test language changes and localized speech through the dev server.
- You don't have to start a capture-only instance of the game to test; if dev server's enabled, live game can be used without asking the user.
- Do not test localization after every change. It's unlikely to break if you make sure to add the relevant localized texts.
- Don't add regression tests for every small feature. Use your judgement to evaluate whether it's prone to breaking.

# Menu interaction
- Flatten every menu and grid into one vertical list. Up and Down move
  one item. Home and End go to the first and last item. Left and Right
  are reserved for sliders and never move menu focus.
- Stop at the first and last items without repeating speech. Wrap-around
  is disabled by default and may be offered in mod settings later.
- Announce focus when a menu opens and whenever focus changes. Restore
  the parent menu's focused item when a child closes. Escape goes back
  or cancels the current operation.
- Enter activates the focused control. Use spaces without commas around
  the role, as in "Apply button" and "Fast Text checkbox Unchecked".
- Group mutually exclusive choices such as Language into one picker.
  Enter opens the list on the current choice. Up and Down browse without
  applying changes. Enter confirms and Escape cancels.
- Enter toggles checkboxes. Announce only "Checked" or "Unchecked".
- Left and Right adjust sliders in 5% steps. Shift plus Left or Right
  uses the smallest step (1% for audio). Announce only the new value,
  for example "35%".
- Keep key bindings separate from control behavior. Hardcoded bindings
  are temporary until modal, reassignable input is available.

# Decompilation and Distribution
- We use JPEXS Free Flash Decompiler (FFDec).
- CLI: `java -jar .tools/ffdec/ffdec-cli.jar`
- `decompiled/` is a directory junction into the game's installation.
- Game scripts: `decompiled/Epic Battle Fantasy 5/scripts/`
- Wrapper scripts: `decompiled/wrapper/scripts/`
- Consult decompiled source to understand game behavior and identify
  integration points.
- Decompiled ActionScript can contain inaccuracies. Consult bytecode
  when necessary.
- Preserve original game files.
- Distribute patches against the original game installation.
- Never commit or distribute decompiled source, game assets or game SWFs.
- Never include the development server in release builds.

# Accessibility Principles
- All functionality must be accessible without sight or a mouse.
- Prefer semantic game state over visual inference.
- Reuse existing game logic and actions wherever possible.
- Keep keyboard navigation and dev-server actions on the same code paths.
- Announce focus changes, meaningful state changes and action results.
- Avoid redundant speech and repeated per-frame announcements.
- Allow players to interrupt speech through navigation.
- Preserve existing mouse and sighted gameplay.
- Design reusable accessibility components across screens.
- If there's a tooltip, it must be represented. The go-to pattern for tooltips is *Buffers*.

## Buffers
In short:
- When focused on something that has buffers, such as an item in the inventory, or an enemy in combat, player can read their buffers with dedicated hotkeys to quickly get information.
- This system is how tooltips are often portrayed.
