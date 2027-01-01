# EBF5 Access

EBF5 Access aims to make Epic Battle Fantasy 5 playable by blind players using a keyboard and screen reader. The development build supports language selection, skipping the intro, the title menu, Continue, Custom Game, Options, Medals, Credits, dialogue, Items, Stats, Equips, Forge, Save, basic overworld controls and player turns in combat.

## Installing on Windows

Install Epic Battle Fantasy 5 through Steam and close the game. Run
`EBF5-Access-Setup.exe` from the [GitHub releases](https://github.com/insomnimus/ebf5-access/releases).
Use Up and Down to choose an action and Enter to continue. Tab moves between controls.

- **Install online** lists releases by version and publication date. Choose Latest or a specific version.
- **Install offline** opens a file picker. Choose a trusted `EBF5-Access.zip` without extracting it. The package includes executable code.
- **Uninstall** restores both original SWFs and keeps your settings and macros.

Confirm the game folder, or choose No to browse for a different Steam library.
Launch the game from Steam after setup finishes. Run setup again to update.
Keep the backups in `ebf5-access/originals` until you uninstall. Personal files belong
in `ebf5-access/user`. Updates replace the bundled `factory` directory.

## Starting and reloading the development build

After [development setup](dev/README.md), close the Steam game and run these commands from the project root in PowerShell 7. Speech requires the [speech helper](speech/README.md). Add `-CaptureOnly` to either startup command for silent testing.

| Command | Effect |
| --- | --- |
| `./start.ps1 -Compile` | Build the host and mod, then launch the game. Use this on the first run. |
| `./start.ps1` | Launch the game with the last compiled host and mod. |
| `./start.ps1 -Steam` | Launch through Steam with hot reload and real saves. Requires the installed release. Add `-Compile` to build first. |
| `./reload.ps1 -Compile` | Rebuild the mod and load it into the running game. |
| `./reload.ps1` | Reload the last compiled mod into the running game. |

Both reload commands work in Steam. Close the game normally when finished. See [Steam development](dev/README.md#steam-development) for installation and recovery details.

## Sound cues

Menus and submenus play distinct sounds when they open and close. Moving focus plays a selection sound. Dialogue cues mark the beginning and end of a conversation. Blocked steps sound fully left for west, fully right for east and centered for north or south. These cues use the game's sound effects volume.

To change a sound, replace its file in `extra-sounds/` using the same filename and run `./reload.ps1 -Compile` while the development host is running. Use `./start.ps1 -Compile` for a fresh launch.

## Menu controls

Speech follows the game's language across all 12 supported languages. The mod uses game labels and translates control roles, states and menu positions. Language names appear in their own language. Changing the game language leaves the screen reader's voice settings alone.

Menus use vertical lists. The mod announces focus on opening and movement. Closing a submenu restores focus to its parent control.

| Key | Action |
| --- | --- |
| Alt+F10 | Open or close the mod menu (fixed) |
| Up / Down | Move one item |
| Left / Right | Adjust a slider by five percentage points |
| Shift + Left / Right | Adjust a slider by its smallest step, one percentage point for audio |
| Home / End | Jump to the first or last item in the menu |
| Enter | Activate a control or repeat a read-only item |
| Escape | Cancel a picker or go back where available |

In Options, Enter opens a picker for anti-aliasing, difficulty, GUI skin or language. Browse with Up and Down, then press Enter to confirm or Escape to cancel. Enter toggles checkboxes and mutes or restores audio sliders. Adjustments speak only the new state or value.

### Search

Press **Ctrl+F** in a menu or picker and type part of a label or value. Search ignores case, control roles and position numbers. Each edit previews the first match using its original menu position. Backspace deletes the last character.

**Down** and **Up** cycle through matches in either direction, wrapping at the ends. **Home** and **End** jump to the first and last matches. **Enter** moves focus to the result without activating it. **Escape** or finishing with no matches leaves focus unchanged.

Rebind these controls under **Alt+F10 → Key Bindings → Menus and menu-like screens → Search**. Result controls apply only during a search.

## Dialogues

The mod reads the opening story, map conversations and battle dialogue. It announces the speaker when the game identifies them, then the full page without waiting for the typing animation.

- Press **Enter** to advance one page or close the final page.
- Press **R** to hear the current page again.

Change these shortcuts under **Alt+F10 → Key Bindings → Dialogues**. Illustrations and separate quest reward panels are not described.

## Combat

From any combat lane, move list or target, press **R** for Recent, **A** for Normal Attack, **S** for Skill, **T** for Tactics, **U** for Summon, **E** for Equip or **I** for Item. **A** always starts aiming a basic attack. To use a Limit Break, activate the Attack button in the bottom lane. **P** selects Switch Player and **O** selects Scan Foes from Tactics. Rebind these shortcuts under **Alt+F10 → Key Bindings → Combat → Quick Actions**.

During your turn, use the number row from any lane, move list or target without moving focus.

- **1–5** reads a living enemy’s name and visible HP in middle-lane order.
- **Shift+1–5** reads a party member’s name, HP and Limit percentage. Slots 4 and 5 are backups.
- **Alt+1–5** reads an enemy’s stat changes and conditions with counts, without descriptions.
- **Shift+Alt+1–5** does the same for party members.
- **Ctrl+1–5** reads an enemy’s negative resistances. **Ctrl+Alt+1–5** reads positive resistances. Elements come first, then statuses, with the strongest effects first in each group. Unscanned enemies prompt you to use Scan Foes. Empty ranks stay silent.

Empty slots say “Unavailable”. The full Options menu and Save are available outside battle.

Press **Escape** from any combat lane to open Options. If you’re choosing a target or browsing moves, **Escape** cancels targeting or closes the move list first. Use **Up/Down** to browse anti-aliasing, fullscreen, music volume and sound volume. **Enter** opens the anti-aliasing picker, toggles fullscreen or mutes and restores a volume. Adjust volume with **Left/Right** in 5% steps or hold **Shift** for 1%. **Escape** cancels the picker or returns to your combat selection. Rebind **Cancel / Go back / Open options** under **Combat**. The open menu uses **Menus and menu-like screens** bindings.

Press **L** during your turn to open the read-only combat log from any lane, move list, or target. It records action and result announcements for the current battle, oldest first. Each time you open it, focus starts on the newest entry. Use **Up/Down**, **Home/End**, and **Ctrl+F** to review entries. **Escape** returns to the same combat selection. Rebind **Open combat log** under **Combat**. Navigation and search use your **Menus and menu-like screens** bindings.

Each player turn starts on **Recent** in the bottom lane. **Up** and **Down** change lanes. **Left** and **Right** move within a lane. **Home** and **End** jump to its first and last entries.

Press **W** to hear the current wave or **Shift+W** to hear the weather name and its effects without moving focus. Both shortcuts work from any lane, move list, or target.

- **Top** — Whose turn it is, wave, weather and shared SP. Weather has a description buffer.
- **Middle** — Active party members, then living enemies. Positions count separately on each side. Press **Ctrl+Up** to read the Combat buffer from the bottom, starting with HP, then the party member's Limit gauge, stat changes and conditions with their descriptions. The Stats buffer respects scanning. Unscanned enemies use a type number such as Unknown Enemy #5 and the visible HP number. Scan Foes announces each newly revealed type once, for example “Scanned Water Slime”.
- **Bottom** — Recent, Attack, Skill, Tactics, Summon, Equip and Item.

**Item** lists battle items you own and can select under the current challenge rules. Each entry announces the name, quantity, type, description and list position. Use **Ctrl+Down** to review the tooltip. Press **Enter** to aim, **Left** and **Right** to browse eligible targets, then **Enter** to use the item or **Escape** to return to it without spending it.

**Equip** opens the current character’s [equipment slots](#equips). Use Up and Down to browse, Enter to choose replacements and Delete to remove a flair. **Load Preset**, just above Confirm, replaces pending changes with a saved set. You can review or adjust it before confirming. Comparisons include pending changes. Escape backs out of a list or discards pending changes from the slot list. Press End and then Enter on Confirm to spend one action applying all changes.

Use **Ctrl+Down** and **Ctrl+Up** to read buffer lines and **Ctrl+Right** and **Ctrl+Left** to change buffers. Line navigation wraps in both directions in all buffers. Press **Ctrl+F** to search the bottom lane or an open move list. Rebind combat controls, including search, under **Alt+F10 → Key Bindings → Combat**.

Press **Enter** to choose a command. Attack goes straight to targeting unless a Limit Break is available. In a move list, **Up** and **Down** browse moves. **Escape** returns to the command. **Enter** performs an action like Defend immediately or starts targeting. While targeting, use **Left** and **Right** to choose a valid target or group, **Enter** to commit or **Escape** to return to the move.

For group actions such as Scan Foes, **Left** and **Right** let you inspect each member and their buffers. **Enter** still targets the entire group.

At the start of a wave you hear which enemies joined. Reinforcements are announced when they arrive, even if they replace an identical foe. Duplicate enemies have a slot number.

Under **Alt+F10 → Mod Settings → Combat**, **Announce item pickups during combat** is on by default. Repeated drops of the same item during one action share a single total in speech and the combat log. Stolen items stay separate. Turn the setting off to silence pickups while keeping them in the log.

In **Settings → Combat**, **Announce effects applied by weather** is checked by default. Uncheck it to silence automatic announcements of weather statuses such as Wet and weather buffs or debuffs. They remain in the battle log. **Shift+W** still reads the weather and its effects.

Under **Combat**, **Ally damage announcement verbosity** applies when allies deal damage. **Enemy damage announcement verbosity** applies to all other damage. Each menu has independent **Type**, **Element** and **Hit count** checkboxes. All default to checked. Type and Element inherit any previous shared settings. For example, “Matt, 10 physical water damage” becomes “Matt, 10 water damage” with Type unchecked, or “Matt, 10 damage” with both unchecked. For each target, hits with the same enabled details share one damage total and hit count. With Type and Element off, all hits on that target share one total. Uncheck Hit count to hear “130 damage” instead of “130 damage, 2 hits” and “Miss” instead of “2 misses”. Damage from conditions keeps its condition name.

Under **Settings → Combat**, **Announce player actions** is checked by default. Uncheck it to silence the actions you choose manually. Their effects and automatically triggered actions still follow your other announcement settings. Manual actions remain in the combat log. Enemy attacks are announced as they start, with translated spell names when the game identifies the cast. At the end of the action, combat speech groups hits by target and announces damage, healing, misses, critical hits, effectiveness, status effects, stat changes and defeats. The next turn's focus waits behind the results. Navigate to interrupt speech.

## Overworld

Press **M** to open the [Macros panel](#macros).

Press **Z** to hear the current map’s name.

Press **W** to move north, **S** south, **D** east and **A** west. Press **G** to stop auto-walking after the current step and cancel any pending interaction or exit. Press **Space** to interact with the object in front of you. Press **Ctrl+Enter** to approach an object and interact with it or take an exit. The last cursor or scanner command determines the target. The cursor is the default. Both shortcuts announce “Interacting with” and the object name as soon as the interaction is possible. Footsteps mark each step and a bump indicates a blocked move.

Under **Alt+F10 → Mod Settings → Cheats**, enable **Disable slipping on ice** to walk normally on ice without Spiked Boots. This setting is off by default and applies across saves. It does not add boots to your inventory.

**Force game season** in the same menu defaults to **Off**, which uses the computer’s date. Choose Lunar New Year, Valentine’s Day, Easter, Halloween or Christmas without changing the system clock. The setting applies across saves. Valentine’s Day also activates Lunar New Year, as it does in the game. Re-enter the map to refresh seasonal NPCs.

The overworld cursor announces conveyor belts by travel direction, such as **Track north**. In the same Cheats menu, **Disable forced movement on conveyor belts** lets you walk across them normally. It defaults to off, applies across saves and keeps the direction announcements enabled.

Under **Alt+F10 → Mod Settings → Overworld → Announce what's in front of you**, choose when to hear the tile you face.

- **Off** is the default.
- **When manually walking** reads the tile ahead after each successful manual step.
- **When you stop walking** reads it when you release a movement key or finish auto-walking.
- **When you bump into things** names the obstacle that blocked your move. If the key is already repeating, you hear the bump immediately and the obstacle’s name once when you release the key.

The manual walking and stopping modes use the cursor’s empty ground setting.

### Exploring with the cursor

The cursor starts on your character. Move it independently to hear the terrain or occupant. Two different sets of sounds distinguish open and blocked tiles.

| Key | Action |
|---|---|
| Arrow | Move one tile through any obstacle, including walls. Hold to repeat. |
| Shift+Arrow | Move one tile across any terrain or object. Walls cause a bump unless the cursor is already inside a wall. Hold to repeat. |
| Alt+Arrow | Move to the last clear tile before an obstacle, or from an obstacle to the first clear tile. Hear the distance and direction. |
| Shift+Enter | Walk to the cursor. |
| Home | Move the cursor to the selected scanner item and hear its name. |
| C | Return the cursor to your character and hear their name. |
| Y | Hear column and row, starting at 0, 0 in the top left. |
| Shift+Y | Hear Manhattan distance in tiles and compass direction from your character. |
| Ctrl+Shift+F | Toggle whether the cursor follows your character when they move. |

Follow is off by default. Change it in **Alt+F10 → Mod Settings → Overworld**. The setting persists across sessions.

By default the cursor announces empty ground. Enable **Do not report empty ground tiles while reviewing with the cursor** in **Mod Settings → Overworld** to silence those announcements. Cursor sounds and scan distances still play. You can assign **Toggle cursor reports empty tiles** under **Overworld → Cursor**. It has no default shortcut.

### Exploring with the scanner

By default, **Page Down** starts with the point of interest nearest the cursor. Moving the cursor reorders the list while keeping your selection. Spoken distances and directions are always relative to the player. The scanner starts in All and includes secret pickups. Chests appear in the scanner once revealed. It counts each horizontal or vertical tile as one meter, regardless of obstacles. For example, two tiles north and one east count as three meters.

| Key | Action |
|---|---|
| Page Down / Page Up | Select the next or previous item and hear its name, distance, direction and position in the list. |
| E, Q, R, N, T, O | Find the next exit (E), loot (Q), enemy (R), NPC (N), sign (T) or object (O). Hold Shift for the previous item. |
| Ctrl+Page Down / Ctrl+Page Up | Switch categories and hear the item count and first item. Categories are All, Loot, NPCs, Enemies, Exits, Signs and Objects. Empty categories are skipped. |
| Ctrl+Shift+P | Cycle through distance to the cursor, distance to the player and alphabetical order. You can also choose the order in **Alt+F10 → Mod Settings → Overworld**. |
| Alt+F | Walk to the item or the closest reachable adjacent tile if occupied. Stepping on a door or trigger can activate it. |

When you enter a map, you hear its name if available. The scanner names known exit destinations and groups adjacent tiles that lead to the same place. Separate exits to the same destination and other repeated labels get numbers. These numbers stay with the objects as you move, change the sort order or clear other objects. For example, after opening Chest 1, you might hear “Chest 2” at position 1 of 2. Chests, obstacles, pedestals, puzzle goals and enemies keep their numbers across visits when the game retains their original records. Other labels may be renumbered when you return.

The letter shortcuts announce the item's name, distance, direction and position in the list. When switching categories, they select the first item, or the last with Shift. If the category is empty, you hear its name followed by “empty” and keep your selection.

Items and categories cycle in both directions. The scanner keeps your selection as the list reorders. If the item disappears, select another before walking or interacting. If the category becomes empty, Page Down and Page Up announce its name and “empty” until you switch categories. Category cycling then skips it while it remains empty.

In Mineshaft Maze, columns run from A to I going east and rows run from 1 to 9 going south. The entrance ladder is in E5. The scanner announces the destination of each exit, including paths that wrap around the grid. You can rename each room separately.

### Custom labels

Press **Shift+K** to rename the selected scanner item or **Shift+M** to rename the current map. After you hear the current name, type a replacement. **Backspace** deletes the last character. **Enter** saves and **Escape** cancels. An empty name also cancels.

Press **Ctrl+Shift+K** or **Ctrl+Shift+M** to reset the item or map. Reset removes only your label. Exits to a renamed map use its new name unless the exit has a label of its own.

Under **Overworld → Custom Labels** in the hotkey menu, you can also assign keys to rename and reset the item at the cursor. The cursor and scanner share labels. Renaming or resetting a label affects only the current game language. Names persist across saves.

The `ebf5-access` folder next to the executable contains two folders. Back up `user/` to keep your settings, key bindings (`user/config.json`) and custom names (`user/overworld-name-overrides/en.json`, `es.json`, etc.). Updates can replace `factory/` without touching your files. Both folders use the same label format. For example, `"map:21": "Outside {0}"` inserts the default map name at `{0}`. Resetting a name restores the factory label or, if none exists, the game’s default name.

The mod imports previous settings and names when the corresponding user file is missing. It leaves the originals in place and uses the old `user.json` for English only if there is no English file.

### Macros

Press **M** in the overworld. Use Tab and Shift+Tab to switch tabs or Ctrl+1 through Ctrl+3 to jump to one. Use Up, Down, Home and End to browse, Enter to activate and Escape to close.

- **Available** lists macros for this map. Opening the panel checks their requirements silently. A check that includes a wait can take time. On **Ready**, Enter closes the panel and runs the macro with fresh checks. On **Requirements not met**, Enter reads the messages captured during the check.
- **All** lists valid macros with their map names, including custom labels. You can run a macro here if it’s ready on the current map.
- **Errors** lists files the mod couldn’t read or parse. Press Enter to hear the diagnostics.

Let a macro finish without pressing keys, clicking or scrolling. Interacting cancels playback. A step already in motion may finish. Cancellation leaves previous actions in place.

Choose **Alt+F10 → Mod Settings → Macros → Macro interpreter verbosity**.

- **Quiet** announces the start, outcome and errors.
- **Default** adds messages from `speak`. This is the initial setting.
- **Verbose** also announces commands that can change game state (`move`, `step`, `turn` and `activate`).
- **Debug** reads each executed source line once, including inline comments. It reads `speak` as source only.

To install a [Rep](REP.md) script for map 21, for example, put the UTF-8 file in `ebf5-access/user/macros/21/` with a `.rep` extension and a `map 21` header. Bundled scripts use `ebf5-access/factory/macros/21/`. The mod reads both directories at startup and on [development reload](dev/README.md#running-rep-scripts). Recording is planned.

### Overworld pages

Items, Stats, Skills, Summons, Equips, Forge, Info, Party, Save and Options support keyboard navigation. **Escape** goes back one level or closes the page.

In overworld Options, open **Cheats & Challenges** just below Difficulty. The first entry explains how these settings affect Epic medals and individual saves. Use **Down** to browse the available cheats and challenges and **Enter** to toggle one. **Ctrl+Down** reads the focused setting’s tooltip here and on the main Options screen where available. **Escape** returns to the Cheats & Challenges button.

| Key | Page |
|---|---|
| Ctrl+I | Items |
| Ctrl+C | Stats |
| Ctrl+S | Skills |
| Ctrl+U | Summons |
| Ctrl+E | Equips |
| Ctrl+R | Forge |
| Ctrl+M | Map |
| Ctrl+N | Info |
| Escape | Options |
| Ctrl+V | Save |
| Ctrl+P | Party |
| Ctrl+Q | Quit confirmation |

**Ctrl+V** opens seven manual slots and a read-only autosave. Press **Enter** to save. Empty slots save immediately. Occupied slots ask for confirmation with No selected. Press **Escape** to cancel. A successful save returns you to the overworld.

To load a manual save or the autosave, choose **Continue** on the title screen and press **Enter** on an occupied slot. Both lists announce the saved area, play time in hours and minutes, and level.

**Ctrl+Q** asks whether to return to the title screen. Focus starts on **No**. Use **Up/Down** to choose, **Enter** to activate, or **Escape** to cancel. Save overwrite and delete prompts use the same controls.

Change these shortcuts under **Alt+F10 → Key Bindings → Overworld**. Movement, Cursor, Scanner and Pages each have their own folder. To change Escape, use **Menus and menu-like screens → Cancel / Go back**.

### World Map

**Ctrl+M** opens the 11 by 10 grid at your location. Coordinates start at 1,1 in the northwest corner. Each cell represents one overworld screen. The cursor reads the area, story objective, personal marker, active quest givers, whether you're here, and coordinates. Unvisited areas are announced as unexplored.

| Key | Action |
| --- | --- |
| Arrow keys | Explore one cell north, west, east or south |
| Shift + arrow keys | Follow a shared passage. Gates, equipment and other obstacles may still affect travel. |
| C / G | Focus your location / the main story objective |
| Y | Read cursor coordinates |
| Q / Shift+Q | Select the next / previous quest star ready to turn in |
| M / Shift+M | Select the next / previous user marker |
| Ctrl+Page Up / Down | Switch scanner category |
| Page Up / Down | Select the previous / next item in that category |
| Home | Move the cursor to the selected scanner item |
| Enter / Delete | Place a marker in an unmarked cell / remove a marker at the cursor |
| Escape | Close the map |

Scanning leaves the cursor in place. For example, press **Q**, then **Home** to inspect a quest giver's cell. Change these keys under **Alt+F10 → Key Bindings → World Map**. The arrow commands are in **Navigation**.

### Party

**Ctrl+P** opens one list in formation order. The first three positions are active and the last two are backups. You hear the group on entry and whenever you cross the boundary. The first character leads on the map.

Press **Space** to pick up a character. Use **Up**, **Down**, **Home** or **End** to hear who you would swap with. Press **Space** again to exchange their positions. Everyone else stays in place. **Escape** cancels the swap.

**Enter** opens the character's card. Stats, Skills and Equips open for that character. Food opens the inventory's Food tab so you can choose an item and recipient. **Escape** backs out one level at a time, returning to the same shortcut and then the same character.

On the list or card, **Ctrl+Down** and **Ctrl+Up** read character details including exact HP, EXP and Limit. Use **Ctrl+Right** and **Ctrl+Left** to switch between those details, an equipment overview and individual equipment tooltips.

### Info

**Ctrl+N** opens Quests. **Tab** and **Shift+Tab** cycle through five tabs and remember your place in each list until you close Info. Use **Up**, **Down**, **Home** and **End** to browse, or **Ctrl+F** to search. **Ctrl+Down** and **Ctrl+Up** read buffer lines. **Ctrl+Right** and **Ctrl+Left** switch buffers.

| Shortcut | Tab | What you can do |
|---|---|---|
| Ctrl+1 | Quests | Browse discovered quests by NPC and location. Quests ready to turn in come first, followed by other active quests, then completed quests. Read requirements and owned quantities with Ctrl+Down. Enter plays the NPC's sound. |
| Ctrl+2 | Bestiary | Browse all scanned foes in one list. Enter opens the monster's details. Up and Down read stats, descriptions, resistances and drop chances, also available through buffers. Previous and Next switch monsters. Escape returns to the focused portrait. |
| Ctrl+3 | Medals | Browse locked, unlocked and aced medals. Ctrl+Down reads the unlock condition. Enter on an unlocked medal requests achievement sync. |
| Ctrl+4 | Records | Read 13 statistics, including play time, steps and maximum damage. |
| Ctrl+5 | Cards | Read the total and four collection bonuses on the first row. Browse collected cards and use buffers for their perks, elements and descriptions. Enter displays a card. |

Both Medals lists show unlocked medals first, keeping the game's order within each group. Press **Home** then **Enter** on **Sync All** to request Steam achievement sync for every unlocked medal. The announced count covers requests sent, not confirmations from Steam.

**Delete** at the end of Medals resets medal progress across saves, the endless battle score and some unlockable options. The confirmation opens on **No**. Press **Escape** to cancel.

### Items and buffers

**Ctrl+I** opens the Food tab. **Tab** and **Shift+Tab** cycle through Food, Steroids, Crafting and Key. **Ctrl+1** through **Ctrl+4** focus a tab directly.

Use Up and Down to move one item at a time in each tab. Food, Steroids and Crafting list only items you have. Key lists owned items first, then one entry for each missing item. Home and End jump to the first and last items. Press Enter on a usable item, choose a target with Up or Down, then press Enter again to use it or Escape to cancel.

Use **Ctrl+Down** to start reading the focused item's Details buffer. Continue with **Ctrl+Down** or go back with **Ctrl+Up**. The first line gives the name and type, such as “Right Sock, Key item”. The description includes the item's effects. The sell price follows when available. **Ctrl+Left** and **Ctrl+Right** select buffers. Each remembers its line until focus changes. These shortcuts are under **Key Bindings → Global**.

Treasure popups use the same buffers as Items and Equips. Browse rewards with **Up** and **Down**, then use **Ctrl+Down** to read an item's effects and sell price when available, or equipment descriptions, levels and stats. Use **End** to reach Close. Cancel or Advance dialogue dismisses the popup from any row.

### Skills

Press **Ctrl+S**, choose a character and press **Enter**. Switch between Base skills, Extra skills, Limit breaks and Extra limit breaks with **Ctrl+1** through **Ctrl+4** or cycle with **Tab** and **Shift+Tab**. Each tab remembers its focused slot.

Use **Up/Down** to move one item at a time. Learned skills come first. Within each group, skills follow the original layout from top to bottom and left to right within each row. **Home** and **End** jump to the first and last slots. **Ctrl+Left/Right** selects the current or next level buffer. Read its lines with **Ctrl+Up/Down**. Unlearned skills preview their starting stats. Limit breaks include the character's limit gauge.

Press **Enter** on a skill to inspect it. Use **Up/Down** to review details and **Tab** to compare levels. The next level shows signed changes in parentheses. Unlearned skills only show the next level. Maxed skills only show the current level. The second row offers Learn or Upgrade when available and announces the AP cost and balance. Press **Enter** on that button to spend AP. The skill stays open on its updated current level. Focus moves to the next Upgrade button or the max-level message.

On either level tab, use **Ctrl+Down** on a status or buff to hear its explanation. For example, Temper grants Brave and increases Attack. Each effect has its own help. Type, element and limit gauge rows also offer help where available.

Press **Enter** on an empty extra slot to browse candidates, then **Enter** to equip one. To free a slot, open the equipped skill and choose **Remove** at the end of its details. **Escape** returns from details or the picker to the skill list. From the list, **Escape** returns directly to the overworld.

### Equips

Press **Ctrl+E**, choose a character and press Enter. The character’s name comes first, followed by weapon, hat, armor and three flair slots. Press Enter on a slot to browse available replacements. Use **Ctrl+Left/Right** to switch between the highlighted item, current item and the game’s stat changes. **Ctrl+Up/Down** reads lines in each buffer. The comparison covers the seven character stats. Check each item’s buffer for resistances and effects.

Press Enter to equip or Escape to cancel. From the slot list, Escape closes Equips and returns to the overworld. **Delete** removes the current flair from the slot or while browsing replacements. Weapons, hats and armor are required. You can rebind Remove / unequip item under menu hotkeys.

**Save Preset** opens six slots for the selected character. Press Enter to save the current gear, overwriting that slot immediately. In **Presets**, Enter equips the saved set and Delete clears the slot immediately. Saving, loading or pressing Escape returns focus to the button that opened the list. Deleting a preset keeps the list open.

Occupied slots read the weapon, hat, armor and three flairs in order. Use the buffers to review combined stat bonuses and individual equipment tooltips. In both the overworld and combat, if another character wears any saved piece, you hear every conflicting item and its wearer. Your equipment and any pending changes stay intact.

### Forge

Press **Ctrl+R** to open Categories. Choose one of the 12 categories, including three separate flair pages, and press **Enter** to move to the equipment list. Use **Ctrl+Up/Down** to read the focused item's description and stats in a single buffer.

Press **Enter** on equipment to open its upgrade preview. **Current level** shows the item's stats and effects. **Next level** shows the upgraded values, signed changes in parentheses and any new effects. Use **Tab** or **Shift+Tab** to switch, or **Ctrl+1** and **Ctrl+2** to jump directly. Each tab remembers your position.

Use **Up/Down** to review the details. Both tabs end with the upgrade cost and **Upgrade** button. Each material lists the required amount followed by how many you own in parentheses. **End** jumps to Upgrade. Press **Enter** to spend the materials. The button is disabled if you lack materials. Fully upgraded equipment has only the current level and ends with a completion message.

On an upgrade stat, resistance or effect, use **Ctrl+Down** and **Ctrl+Up** to read the game’s explanations. Accuracy and Evade share a battle tip about hit chance. Paired resistances list available status descriptions separately. Special effects include related skill or status descriptions when available.

**Escape** returns from either preview tab to the selected equipment, then to the selected category, then to the overworld.

### Stats

Press **Ctrl+C**, choose a character with Up or Down and press Enter. Use Up and Down to read level, EXP, AP, HP, stats, equipment multipliers and resistances. On a stat or resistance, use **Ctrl+Down** and **Ctrl+Up** to read its tooltip and related game tips. Enter repeats the current line. Escape closes Stats and returns to the overworld.

## Mod menu

Press Alt+F10 anywhere to open the spoken menu. Choose **Key Bindings** and then **Menus and menu-like screens** to customize menu controls. Menu navigation, Sliders, Tabs and Search each open a group of related actions.

Activate an action and press a key, optionally with Ctrl, Alt or Shift. Enter and Escape can also be assigned. After hearing the proposed binding and any conflicts, press Enter to confirm or Escape to cancel. These two confirmation keys are fixed. Alt+F10 closes the menu and discards a pending change.

Confirming a conflict clears the previous assignment. Different modes can share shortcuts. A global shortcut conflicts with that key in every mode. If Activate, Back, Next or Previous becomes unbound, the mod menu uses the default controls so you can repair the binding or choose **Reset all hotkeys**. Reset takes effect immediately.

**About** offers a link to the project homepage and a read-only version number.

## Repository structure

| Path | Responsibility |
| --- | --- |
| [mod/AccessMod.as](mod/AccessMod.as) | Reloadable ActionScript 3 entry point. Attaches and removes listeners, handles keyboard events and exposes game state and the display tree. |
| [mod/MenuDriver.as](mod/MenuDriver.as) | Builds the menu model shared by keyboard navigation, speech and the development client's `gui` and `input` commands. |
| [mod/ModMenu.as](mod/ModMenu.as) | Alt+F10 menu, binding capture and confirmation, and About. |
| [mod/KeyBindings.as](mod/KeyBindings.as) | Action registry, mode-specific defaults, overrides and conflicts. |
| [mod/ModConfig.as](mod/ModConfig.as) | Reads and writes JSON settings in AIR application storage. |
| [mod/MainMenuItems.as](mod/MainMenuItems.as) | Maps each main menu screen to rows of labels and game controls. |
| [mod/Localization.as](mod/Localization.as) | Mod speech translations and position templates keyed by the game's language constants, with English fallback. |
| [dev/host/Host.as](dev/host/Host.as) | Persistent Adobe AIR host. Loads the game once, swaps mod generations, records diagnostics and captures screenshots. |
| [dev/host/ControlServer.as](dev/host/ControlServer.as) | Loopback TCP server for the running development game. |
| [dev/host/Speech.as](dev/host/Speech.as) | Captures announcement requests and manages the native speech helper across mod reloads. |
| [dev/application.xml](dev/application.xml) | AIR descriptor for the separate development app. |
| [dev/dev.ps1](dev/dev.ps1) | Builds the SWFs, stages the local runtime, launches the host and supports manual or automatic reloads. |
| [dev/client.py](dev/client.py) | Command-line driver and Python API for inspecting and controlling a live session. |
| [dev/smoke.py](dev/smoke.py) | Live integration tests for menu actions, speech, screenshots and reloads. |
| [speech/src/main.rs](speech/src/main.rs) | Windows x64 helper. Reads one-way JSON string commands from stdin and calls Prism. |
| [speech/build.ps1](speech/build.ps1) | Tests and builds the Rust crate defined by [Cargo.toml](speech/Cargo.toml) and [Cargo.lock](speech/Cargo.lock), then stages its DLLs. |
| [AGENTS.md](AGENTS.md) | Project instructions and facts about the installed game. |
| [RESEARCH.md](RESEARCH.md) | Initial investigation, original SWF fingerprints and Steam wrapper integration notes. |

## Development workflow

Follow the [development setup](dev/README.md) for prerequisites and commands. With the Steam game closed, run these from the repository root in PowerShell.

```powershell
./dev/dev.ps1 start -CaptureOnly
python -B dev/smoke.py
python dev/client.py gui
python dev/client.py speech --since 0
python dev/client.py quit
```

The smoke test expects a fresh language picker and returns to the title menu. Capture-only mode records speech requests silently. For screen reader testing, follow the [speech helper setup](speech/README.md), then start without `-CaptureOnly`.

| After editing | How to test |
| --- | --- |
| `mod/*.as` | Run `./dev/dev.ps1 reload` with the host running, or use `./dev/dev.ps1 watch`. The game stays loaded. Mod focus resets. |
| `dev/host/*.as` or `dev/application.xml` | Quit and restart the development host. |
| `speech/` | Run `./speech/build.ps1` and restart the host to stage the new executable and DLLs. |
| Python client or tests | Rerun the script. Start a fresh session if the test depends on initial game state. |

The development host loads the game SWF directly. The release preserves Steam's original launcher and loads the game in an AIR viewport inside the patched wrapper. Verify Steam features and `.meow` saves separately. The development host and control server are development tools only. See [building releases](release/README.md).

## Local files excluded from Git

- `decompiled/` is a Windows junction into the installed game's `decompiled` directory. Edits through it change files outside this repository. Read the game scripts under `Epic Battle Fantasy 5/scripts/` and desktop integration under `wrapper/scripts/`. The development build does not compile these exports.
- `.tools/` contains local FFDec, Flex and Prism dependencies. Its `dev/` subdirectory holds the copied game and AIR runtime, compiled SWFs and staged helper.
- `speech/target/` contains Cargo output, including the release helper and staged DLLs.

Keep original and decompiled game files out of commits and releases. Distribute mod code and patches against the player's own installation.
