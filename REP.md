# Rep language specification

Rep (RepLang, from *replay* or *repeat*) describes keyboard-accessible overworld macros for EBF5 Access. This is the v1 design for implementers and macro authors. The reloadable mod implements parsing and playback. The recorder is planned. See [running Rep scripts](dev/README.md#running-rep-scripts) for controls.

A Rep file describes one macro on one map. It can inspect the world, walk, interact and speak. It cannot change game data directly. There are no variables, loops, functions, jumps or embedded ActionScript.

## A first macro

This example assumes a single-cell block and a clear approach from the west. The layout is illustrative. It is not a walkthrough for map 214.

```rep
name "Push the first block east"
description "Moves the block from 13,7 to 14,7."
map 214

# Check before walking.
if !exists push0 {
    fatal "The first block is missing."
} else if push0.coords == 14,7 {
    speak "The block is already in place."
    exit
}

assert-on push0 13,7 "The first block needs to start at 13,7."
assert (walkable 12,7) "I can't reach the west side of the block."

start
move 12,7
turn east
activate

if push0.coords != 14,7 {
    fatal "The block did not reach 14,7."
}
speak -q "The block is in place."
end
```

Use `move` when only the destination matters. Use `step` to preserve a route through a glow puzzle. Use `move`, `turn`, then bare `activate` when the side of a push matters. Targeted activation chooses its own approach.

## File and execution phases

Store one UTF-8 script per `.rep` file. Accept an optional leading UTF-8 BOM, LF and CRLF. A final newline is optional.

1. **Header.** Require exactly one each of `name "text"`, `description "text"` and `map id` in any order before executable statements. Name must contain non-whitespace text. Description may be empty. Map takes a nonnegative decimal integer, the native map number. Read the header for listing without running any code.
2. **Preflight.** Between the header and `start`, every executable command must be safe, including those in nested branches. An empty preflight is valid. Check the map before evaluating preflight. A mismatch fails without running script statements.
3. **Actions.** Exactly one top-level `start` line and one subsequent top-level `end` line delimit the recorded actions. The body may contain any executable statements, including further checks. An empty body succeeds. Only comments and whitespace may follow `end`.

Validate the **whole file** before preflight, including unreachable branches. A requirements-only run executes preflight with normal speech and stops at `start`, reporting ready. Distinguish an early successful `exit` from reaching `start`. A full run always checks again. Neither mode simulates future moves. The markers never toggle recording during playback.

## Command reference

Each command has a Boolean `safe` attribute. A safe command can read game state, speak, pause the macro or control its execution without changing game state. New commands default to unsafe. Safety applies to the command as a whole, so even `step west 0` and `activate player` require `start`.

| `safe` | Commands |
| --- | --- |
| `true` | `if` and `else if` tests, `assert`, `assert-has`, `assert-on`, `speak`, `wait`, `exit`, `fatal` |
| `false` | `move`, `step`, `turn`, `activate` |

Square brackets here indicate optional arguments. Each command occupies one logical line.

| Command | Required behavior |
| --- | --- |
| `move x,y` | Walk to that exact tile using normal pathfinding. Already there succeeds. An occupied or unreachable destination fails unless already there. Never substitute a nearby tile. |
| `step direction [amount]` | Walk one tile at a time in the given direction. Default 1. Zero succeeds without turning. Negative amounts are invalid. Verify each step before issuing another. Stop on obstruction or unexpected displacement. |
| `turn direction` | Face the direction in place. Already facing it succeeds. Never take a step. |
| `activate` | Use the normal interaction directly ahead once, without walking or turning. |
| `activate x,y` | Approach and interact with the target at this exact cell, including a particular occupied part of a large block. |
| `activate object` | Resolve a named object, approach any valid interaction point and interact once. Track identity, not the contents of its old cell. |
| `activate player` | Succeed immediately without walking, turning or interacting. This is a no-op that still counts as one command when stepping. |
| `speak "text"` | Send one interrupting speech request through the mod speech callback. |
| `speak -q "text"` or `speak --queue "text"` | Send one queued request. Only one flag is permitted, before the string. Speech does not delay execution. |
| `wait milliseconds` | Accept 0 through 60,000 milliseconds inclusive. Reject values outside the range during validation. Zero completes immediately. Otherwise yield until at least the requested time has elapsed on a monotonic clock. Cancellation takes priority. |
| `assert (condition) [message]` | Require a true Boolean expression. On failure stop with a diagnostic or the supplied quoted message. |
| `assert-has id [amount] [message]` | Require at least the specified quantity of an inventory item. Defaults to one. |
| `assert-on object x,y [message]` | Require the object to exist and its anchor coordinates to equal the given pair. |
| `exit` | Finish successfully now, skipping all remaining statements, even inside a nested branch. |
| `fatal "message"` | Stop with failure and announce the supplied message once, interrupting speech. Preserve source location in diagnostics. |

Directions are `north`, `east`, `south` and `west`. All counts and durations are integers. Reject blank speech and error messages. The verbosity rules below govern which requests reach the speech callback.

### Interaction rules

Use the same game behavior as the mod's interact and approach-and-interact actions. For targeted activation choose the shortest legal walking path to an interaction point. Prefer the current position when valid. For equal paths use the cursor's tie-breaking rule. Visit occupied cells in row order from top left and try standing east, west, south, then north of each cell. Replace an equally good candidate unless the new approach faces south. Recheck the target before committing. Never interact with a replacement object.

The reserved target `player` bypasses target resolution and succeeds as a no-op. For other targets, missing, ambiguous, unreachable or non-interactive targets fail. For a walk-on target such as a glow tile, targeted activation means entering the tile through ordinary movement. Already standing on it cannot cause another entry and fails. Bare activation never simulates stepping onto a tile.

An activation completes when the game has handled the interaction and settled. A handled interaction can leave the puzzle unchanged, for example when a key is missing or a push is obstructed. Check the result explicitly if it matters. Never retry a push or switch automatically.

## World references and values

Coordinates are the local overworld cursor's zero-based **column,row**. The northwest corner is `0,0`. East increases x and south increases y. The current game grid is 20 by 12, so x ranges from 0 to 19 and y from 0 to 11. For example, `13,15` parses as a coordinate but fails bounds validation. These are neither pixel positions nor world map coordinates.

| Reference | Meaning |
| --- | --- |
| `player` | Reserved identifier for the controlled overworld actor, independent of party leader. |
| `push0`, `key0`, `switch0` | Exact game instance names in this map. Use the actual slot number, including zero. A named block keeps its identity after a push. |
| `tiles[13,7]` | The fixed grid cell at 13,7, even on empty ground or underneath the player. Use this for unnamed glow tiles. |

An object name resolves only to a currently present overworld entity. Never resolve localized text, player labels, scanner ordinals, generated Flash names such as `instance123`, or scanner IDs containing a tile suffix. A declared but unused map slot is absent. A removed key block is absent even if its display object remains. A push block fixed in place after solving remains present while it occupies the grid. Ambiguous names are errors.

Use the same reference spelling in predicates, property paths and targeted activation. `activate tiles[13,7]` is equivalent to `activate 13,7`. A tile always exists within bounds. Test its contents with properties.

Spaces and tabs around either number are allowed. `tiles[ 13 , 7 ]` and `tiles[13,7]` refer to the same cell. The brackets are literal and enclose a single coordinate. For example, `player.coords == 13,7` and `player.coords == tiles[ 13 , 7 ].coords` test the same position.

### Removable obstacles and torches

Use the native slot name when identity matters. For a fixed location, test the current grid ID with `tiles[x,y].id`. The table lists example slots, grid IDs and the item IDs accepted by `has-item`. These come from the interaction checks in `MapPlayer.as` and the grid mapping in [MapScanner](mod/MapScanner.as).

| Target | Example name | Grid ID | Required item |
| --- | --- | --- | --- |
| Tree | `tree0` | 22 | `axe` |
| Dirt | `dirt0` | 56 | `shovel` |
| Snow | `snow0` | 55 | `shovel` |
| Rock | `rock0` | 21 | `hammer` |
| Crystal | `crystal0` | 54 | `bighammer` |
| Unlit torch | `torch0` | 15 | `candle` |

After the interaction settles, a slot whose cell no longer has the listed grid ID is absent, even if its object record remains. The cell itself still exists. For example, clearing dirt makes `exists dirt0` false while `exists tiles[8,4]` stays true. Lighting a torch is a state change. Apply the same grid check to determine whether it remains an interaction target.

This action fragment skips an already cleared path and checks that the obstacle actually disappeared.

```rep
if exists dirt0 && dirt0.coords == 8,4 {
    if !has-item shovel {
        fatal "You need a shovel to clear the dirt."
    }
    activate dirt0
    if exists dirt0 {
        fatal "The dirt is still blocking the path."
    }
}
```

### Read-only properties

A dot selects a property of the preceding value. Parse any number of segments, including `a.b.c.d`. Resolve each against the following public schema. No arbitrary Flash field access, method calls or assignment is allowed.

| Receiver | Property | Result |
| --- | --- | --- |
| Player, named entity or tile | `.coords` | Coordinate of the actor, entity anchor or fixed cell. |
| Coordinate | `.x`, `.y` | Integer column or row. For example, `push0.coords.x`. |
| Tile | `.id` | Integer game grid value for the current cell. |
| Ordinary switch | `.flipped` | Boolean, true when its lever state is 1. Music switches do not expose this field. |
| Glow tile | `.lit` | Boolean, true when lit or solved. |
| Glow tile | `.solved` | Boolean, true when the game records the glow puzzle as complete. |

Evaluate against live, settled state each time. Reading a property of a missing entity or an inapplicable property is an error, even with `!=`. Use short-circuit guards. Unknown property names fail validation. If the receiver type is only known at runtime, check applicability when the expression runs.

## Conditions

```rep
if !has-item shovel || !has-item axe {
    fatal "Bring both the shovel and the axe."
}

if exists switch0 && !switch0.flipped {
    activate switch0
}

if tiles[8,4].id == 44 && tiles[8,4].lit {
    speak "This tile is already lit."
}
```

| Predicate | True when |
| --- | --- |
| `has-item id [amount]` | The inventory quantity of the given game item is at least the positive amount, default 1. Use the exact internal item name, e.g. `shovel`. Unknown item IDs are errors. |
| `exists object` | The reference resolves to a present object. An absent name returns false. |
| `walkable x,y` | The player can currently walk from their position to the exact cell and stand there. |

### Reachability

Use the same movement rules and route planner as `move`, including current obstacles, inventory, terrain and forced movement settings. The current settled player position is reachable by a zero-length route. Return false for a wall, an occupied destination that blocks entry, an isolated patch of floor or a cell that forces the player off it. A route to an adjacent tile never suffices. Out-of-bounds literals remain validation errors.

The query must not start travel, interact, change facing, trigger a tile, move the cursor or announce a pathfinding failure. Isolate the native pathfinder's mutable state, including `nodes`, `path` and `isPath`, and restore it even on failure. Recompute on each evaluation. The result does not reserve a route.

### Assertions

The built-in statement `assert` requires parentheses around a Boolean expression. After the opening parenthesis, parse the same expression grammar as `if`. The matching closing parenthesis ends the expression. Only an optional quoted message may follow it. Commands cannot be invoked inside expressions. The convenience commands `assert-on` and `assert-has` use shell-style arguments without parentheses.

All three forms work in preflight and during playback. A successful assertion continues without changing the world. The first failed assertion terminates the entire run. An optional nonblank quoted message comes last. Use the same error speech as `fatal`, retaining the underlying cause in diagnostics.

```rep
assert-on push1 13,7
assert-has shovel "You need a shovel."
assert (exists switch0 && !switch0.flipped) "Reset the lever first."
assert (walkable 12,7)
```

`assert-on push1 13,7` is shorthand for `assert (exists push1 && push1.coords == 13,7)`. For a shaped block only the anchor counts. A missing object fails this assertion cleanly. Direct property access on a missing object still raises an evaluation error. Custom messages apply to false results, never to evaluation errors. Without a message, report the failed condition. For `assert-on` include the name, expected coordinates and actual coordinates or absence.

`assert-has shovel` is shorthand for `assert (has-item shovel)`. An optional positive quantity sets the minimum required. For example, `assert-has apple 3 "Bring three apples."` succeeds with three or more apples. Use the same item lookup and validation as `has-item`. On failure include the item ID, required quantity and actual quantity in diagnostics. The check never consumes items.

### Expression evaluation

Conditions choose the first true branch. Evaluate only its body. If none match, run the optional final `else`. Nesting is permitted. Every condition must yield a Boolean. There is no implicit truthiness.

From strongest binding to weakest, use property selection, prefix `!`, equality `==` and inequality `!=`, logical AND `&&`, logical OR `||`. Negation requires a Boolean. For example, `!switch0.flipped == true` means `(!switch0.flipped) == true`. Either comparison operand may be negated. To negate an entire comparison, enclose it in parentheses, as in `!(push0.coords == 14,7)`. Comparisons cannot chain. AND and OR evaluate left to right and skip an unnecessary right operand.

Compare only like types. Coordinates are equal when both components match. Integers and Booleans compare by value. String equality is exact and case-sensitive, without normalization. Objects themselves cannot be compared. A type mismatch is an error, never a conversion.

## Lexical rules and grammar

- Keywords, command names, predicates, directions, Boolean literals and flags are ASCII case-insensitive. Preserve case for game IDs, property names and string contents. The built-ins `player` and `tiles` are case-sensitive and reserved in object position. Always supply a coordinate index after `tiles`. Other bare object names refer to game entities.
- Separate adjacent command words and arguments with spaces or tabs. Always separate successive arguments, even when the first ends in punctuation. For example, `assert (true) "message"` is valid and `assert(true)"message"` is invalid. Horizontal whitespace around punctuation and operators within an argument is optional. A coordinate is one argument even with spaces around the comma. Recognize multi-character operators and `--queue` as single tokens. A hyphen inside `has-item`, `assert-on` or `assert-has` belongs to the word.
- Outside strings, `#` starts a comment through the end of the line. Ignore blank and comment-only lines. No line continuations or semicolons.
- Use double quotes for text. Decode only `\"`, `\\`, `\n`, `\r` and `\t`. Reject unknown escapes, physical newlines inside strings and unclosed strings. No interpolation or shell expansion.
- Integers use ASCII decimal digits with optional leading minus. Leading zeroes are decimal. Reject values outside signed 32-bit range before conversion. Apply stricter command and coordinate ranges afterward.
- Braces are mandatory for branches. The opening brace may follow the condition or appear on the next nonblank line. Allow `} else if` and `} else` on one line or split after the closing brace. Empty braces and a single command inside braces on one line are valid.

In this EBNF, quoted terminals are literal, brackets mean optional, braces mean repetition, and `|` separates alternatives. NL represents a nonempty run of line endings after comment removal. Supply a final NL if needed. A simple command or assertion can end immediately before a closing brace. Consume a newline before `else` only if the next token is `else`.

```ebnf
file       = [NL] header header header {statement NL}
             "start" NL {statement NL} "end" NL EOF ;
header     = ( "name" string | "description" string | "map" int ) NL ;
statement  = simple | assertion | branch ;
assertion  = "assert" "(" expr ")" [string] ;
branch     = "if" expr body { [NL] "else" "if" expr body }
             [ [NL] "else" body ] ;
body       = [NL] "{" [NL] [statement {NL statement} [NL]] "}" ;
simple     = "move" coord | "step" direction [int] | "turn" direction
           | "activate" [coord | object] | "wait" int | "exit"
           | "assert-on" object coord [string] | "assert-has" id [int] [string]
           | "speak" ["-q" | "--queue"] string | "fatal" string ;
direction  = "north" | "east" | "south" | "west" ;
expr       = andExpr {"||" andExpr} ;
andExpr    = equality {"&&" equality} ;
equality   = negation [("==" | "!=") negation] ;
negation   = "!" negation | atom ;
atom       = "(" expr ")" | predicate | property | coord | int
           | string | "true" | "false" ;
predicate  = "exists" object | "walkable" coord | "has-item" id [int] ;
property   = object "." id {"." id} ;
object     = "player" | "tiles" "[" coord "]" | id ;
coord      = int "," int ;
id         = letter {letter | digit} ;
letter     = "A" … "Z" | "a" … "z" | "_" ;
digit      = "0" … "9" ;
int        = ["-"] digit {digit} ;
```

The string token is defined above. Prefer a coordinate over a lone integer when a comma follows. Match reserved forms before generic identifiers. Conditions in branches and general assertions accept expressions. For example, `move push0.coords` is invalid. The grammar describes structure. Apply the phase restrictions, unique header fields, argument ranges and type rules separately.

## Runtime contract

Run one macro at a time in the reloadable mod. Require an interactive, idle overworld with the specified map loaded. Bind the run to that map instance. Refuse concurrent starts. Stop on map replacement even if the numeric ID is unchanged.

- Execute statements in source order. A movement or interaction starts once and yields while the game advances. Wait for path completion, actor movement, forced movement and relevant object animations to settle before the next statement. Test the final coordinates for movement. A rejected action or stalled operation must fail with a diagnostic. Use a finite progress timeout for pending game actions, independent of explicit waits.
- On the bound stop-walking action (default G), manual movement takeover, unexpected dialogue, menu, combat, map change or mod disposal, cancel pending travel and interaction and issue no further commands. Let an already committed game step finish. No automatic resume or rollback. Release timers, listeners and references on disposal.
- Route all speech through the mod callback. Put interpreter-authored player messages in `mod/Localization.as` in all supported languages. Changing language or user labels must never alter identifier resolution.

### Playback controls

Expose continuous run, single-step, pause, resume and cancel through shared keyboard and dev-server actions. These are interpreter controls, separate from the Rep movement command `step`. Show the run state, next source location when paused, pending operation when busy and final outcome in diagnostics.

- Starting in single-step mode validates the script and checks the map, then pauses before the first executable statement, including preflight. Advance executes exactly one simple command, one assertion or one reached `if` or `else if` test. Evaluate the entire condition with short-circuiting. Stop before the next executable statement on the chosen path. Skip comments, headers, delimiters, `else` and internal jumps. Finish immediately if there is no next statement.
- An asynchronous command counts as one unit. For example, advancing over `step east 3` waits for all three steps or a failure. Ignore extra advance requests while busy. Pause during continuous playback takes effect at the next statement boundary. Resume continues from that boundary without repeating work.
- Accept cancellation while running, paused, awaiting a game action or waiting on a timer. Invalidate pending callbacks and prevent further dispatch immediately. Check cancellation between commands and yield regularly even during long sequences of synchronous statements. Cancellation is a terminal outcome. A new run begins with fresh preflight checks.

### Speech verbosity

Choose a level outside the script. It affects Rep speech only. Keep ordinary game accessibility announcements and diagnostics independent. On starting execution, announce the macro name once before preflight. Announce one terminal outcome for completion, early exit, cancellation or failure. A requirements-only run that reaches `start` reports ready. An error replaces the normal completion announcement. Never speak a second generic failure after a custom message.

| Level | Speech during execution |
| --- | --- |
| `quiet` | Only start, terminal outcome and errors. Suppress intermediate speech, including scripted `speak`. |
| `actions` | Also announce each executed command once in localized terms with its arguments, including assertions. Skip branch tests, predicates and property reads. For `speak` and `fatal`, the message itself serves as the command announcement. |
| `verbose` | Replace action summaries with the line number and source text of each executed command and evaluated branch header, including the condition. Omit comments, skipped bodies and internal jumps. Preserve the effects of `speak` and `fatal`. |

Use one trace per executed unit, even across many frames. For inline blocks read the header and reached command separately. Announce a command before dispatch. Queue automatic traces and normal completion behind earlier speech. Scripted speech keeps its explicit interruption flag and decoded text. Errors and cancellation interrupt. Stop producing traces as soon as the run ends.

### Diagnostics

Every syntax error must identify at least the one-based line number. For source errors include filename, one-based line and column, offending token or end of file, what was expected, and a concise correction when known. Count UTF-16 code units, with one column per tab. Keep the source excerpt and highlight span available for review. Explain the problem in words so a visual caret is unnecessary. For unclosed strings or delimiters identify the opening location. For duplicate headers identify both declarations.

Collect independent syntax and validation errors when recovery is reliable. Synchronize at a statement boundary or matching brace, suppress cascading errors and present results in source order. Speak the first error and make the full list keyboard-reviewable. Never run a partially valid file. At runtime report the failing command, location and reason. Preserve author-supplied error speech and expose details separately.

For example, diagnostics for separate faulty lines might read as follows.

```text
forest.rep, line 6, column 9. Expected a row number after the comma in move 12,
forest.rep, line 9, column 6. Wait duration 60001 exceeds the maximum of 60000 milliseconds.
forest.rep, line 12, column 1. Expected } before end. The block opened on line 10.
```

## EBF5 implementation notes

These bindings describe the current game build. Consult the local FFDec export under `decompiled/Epic Battle Fantasy 5/scripts/`. Access game classes through the game application domain. Do not copy game scripts into the mod.

- **Map and grid.** Read `MapData.mapNo`, the active map's `player.X` and `player.Y`, and `map.grid[y * Constants.gridWidth + x]`. See `Maps.outOfGrid` and [MapCursor](mod/MapCursor.as). Use tile coordinates, never display pixels. The same map number can represent different rooms, so check expected objects in preflight.
- **Identity.** Follow [MapScanner](mod/MapScanner.as) when inspecting `map.objectData`. Resolve entries through `entry.ref` or the child named by `entry.mc`. Match the native instance name and confirm current grid presence. Ignore scenes and stale records for removed obstacles. [WorldLabels](mod/WorldLabels.as) shows the distinction between named entities and coordinate fallbacks. For example, scanner label key `map:21:push2` corresponds to `map 21` and object `push2`. Inspect `state.scanner` with `python dev/client.py state` when authoring. The scanner is a discovery aid, not a complete entity database.
- **Blocks.** See `Pushblock.as`, `Maps.as` and `MapPlayer.as`. Use live `X,Y` for the anchor and occupied offsets from `shape[dy][dx]` for large blocks. Grid IDs include 8 for push blocks, 25 for ice blocks and 9 for key blocks. The game uses numbered slots such as `push0` and `key0`. Saved block data alone does not describe every live position. A cleared key block can retain an object record after tile 9 is gone.
- **Switches.** Grid 13 includes ordinary and music switches. Use the named slot (e.g. `switch0`) for identity and the live reference's `state` for ordinary levers. See `WorldLabels.isMusicSwitch` before exposing lever state. A switch's internal puzzle ID is distinct from its instance name.
- **Glow tiles.** For grid 44, find the `Maps.GLOW_TILE` entry at the cell and read its Boolean `state`. Check `Maps.puzzleData[MapData.mapNo]` first. A solved map can skip registration on re-entry. In that case both `.solved` and `.lit` are true. If unsolved and the reference is unavailable after initialization, report unavailable state. See `GlowTile.as` and the scanner's glow handling.
- **Inventory.** Resolve item IDs against actual item definitions in `Items.as` and read `.quantity`. For example, `has-item axe` tests `Items.axe.quantity >= 1`. Never invoke a game member named by script text.
- **Execution.** A hand-written lexer and recursive descent parser can build a syntax tree with source spans. Validate signatures and phases, then lower branches to conditional jumps. Keep a program counter and one pending operation across frames. Reuse [Overworld](mod/Overworld.as) and cursor behavior. The native pathfinder writes `map.isPath` and `map.path`. Its return value is unreliable.

## Conformance examples

Use actions verbosity unless specified. Place each fragment in the action section of a valid file. Check outcomes through the same input and speech paths as keyboard playback. Use capture-only testing and disposable game state.

| Fragment or setup | Expected result |
| --- | --- |
| `step east` from 3,4 on clear ground | Ends at 4,4. |
| `step west 0` | No movement or change in facing. |
| `step east -1` after a valid move | Validation fails before the move. |
| `if true { wait 5 }` before `start` | Preflight waits at least 5 milliseconds, including in a requirements-only run. |
| `if false { turn east }` before `start` | Validation fails even though the branch cannot run. |
| `if !exists push0 \|\| push0.coords != 13,7 { exit }` with no block | Successful early exit without a missing-property error. |
| `if push0.coords != 13,7 {}` with no block | Runtime error at the property read. |
| `if true \|\| false && false { speak "yes" }` | One interrupting request for “yes”. |
| `if player.coords == tiles[ 13 , 7 ].coords {}` with the player at 13,7 | True. Spaces inside the index are ignored. |
| `if exists tiles[13,15] {}` | Valid syntax, out-of-bounds validation error. |
| `if exists tree0 {}` after chopping down the tree | False even if the old object record remains. |
| `if player.coords == 3 {}` | Type error. |
| `assert (has-item shovel) "You need a shovel."` without the item | Stop and speak the supplied message once. |
| `assert has-item shovel` | Syntax error at `has-item`. Expected `(` after `assert`. |
| `assert (move 12,7)` | Syntax error. A movement command cannot be a predicate. |
| `assert-has shovel` with one shovel | Succeeds without consuming it. |
| `assert-has apple 3 "Bring three apples."` with two apples | Stop and speak the custom message once. |
| `assert-on push0 4,3` with anchor 3,3 and occupied offset 1,0 | Fails with actual anchor 3,3. |
| `speak --queue "A # B" # note` | One request for “A # B” with interrupt false. |
| `activate key0` after the key block disappeared | Fail without interacting with another object. |
| `activate player` | Succeed without movement, facing changes or interaction. |
| `if !push0.coords == 14,7 {}` | Type error. The operand of `!` is a coordinate. |
| `if !(push0.coords == 14,7) {}` with anchor 14,7 | False. Moving the anchor to 13,7 makes it true. |
| `walkable 4,3` as a condition with open but isolated floor at 4,3 | False. No movement or change to path state. |
| `assert-on push1 13,7` with no push1 | One failure identifying the absent block. |
| `wait 0` and `wait 60000` | Both valid. Reject `wait -1` and `wait 60001` before execution. |
| Advance twice over `if walkable 4,3 { move 4,3 }` when reachable | First advance tests only. Second walks to completion. |
| `if true { turn east }` | Quiet gives no intermediate speech. Actions reports the turn. Verbose reads the test and turn separately. |
| Cancel during `wait 500` followed by `activate` | No activation, including after the timer would have expired. |
