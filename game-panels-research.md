I opened and inspected all 12 overworld pages in the live game, including their accessible submenus where available. I also consulted the decompiled game scripts for functionality that requires further game progression.

**The good news is that most pages share a handful of interaction patterns.** We can reuse quite a bit of infrastructure across them.

## 1. Overview

| Shortcut | Page | Primary structure | Complexity |
|---|---|---|---|
| Ctrl+I | Items | 4 categories, inventory, target selection | Medium |
| Ctrl+C | Stats | Character selection, statistics | Low |
| Ctrl+S | Skills | Character selection, 4 skill groups, upgrades | High |
| Ctrl+U | Summons | Filters, sorting, pagination, loadout | High |
| Ctrl+E | Equips | Character selection, equipment slots, presets | High |
| Ctrl+R | Forge | 12 categories, equipment, upgrade details | Medium |
| Ctrl+M | Map | Interactive world map and markers | High |
| Ctrl+N | Info | 5 independent submenus | Medium–High |
| Backspace | Options | Settings and Cheats & Challenges | Implemented |
| Ctrl+V | Save | Save slots, confirmations, backup | Low–Medium |
| Ctrl+P | Party | Character cards, reordering, shortcuts | Medium |
| Ctrl+Q | Quit | Yes/No confirmation | Very low |

## 2. Individual pages

### Items — Ctrl+I

Opens a category selector containing four choices.

- **Food** — Restorative and other consumable items.
- **Steroids** — Permanent character stat improvements.
- **Crafting** — Equipment upgrade materials.
- **Key** — Progression and quest-related items.

Selecting a category opens its inventory while keeping the category selector visible.

Food and Steroids support character targeting. Crafting and Key items are informational.

The game dynamically creates icons for owned items. Some food items cannot be used outside battle.

**Navigation depth**

```text
Items
    Food
        Item
            Target character
    Steroids
        Item
            Target character
    Crafting
        Item information
    Key
        Item information
```

We'll need to expose quantities, descriptions, usability and the result of consuming an item. Steroids deserve particular care because their effects are permanent.

### Stats — Ctrl+C

Opens a character selector shared with Skills and Equips.

Selecting a character displays:

- Name and level
- EXP and AP
- HP
- Attack and Magic Attack
- Defence and Magic Defence
- Accuracy and Evade
- Base statistics and equipment multipliers
- Elemental resistances
- Status resistances

There are ten elemental resistances and twelve status resistance entries.

No additional tabs or actionable controls appeared in the character statistics panel.

This is a good candidate for our first implementation involving character selection and structured, read-only information.

### Skills — Ctrl+S

Opens the shared character selector, followed by four groups.

- Base skills
- Extra skills
- Limit breaks
- Extra limit breaks

The character's available AP is also displayed.

Selecting a skill changes the panel itself. There are different presentations for:

- Unlearned skills
- Learned skills that can be upgraded
- Fully upgraded skills
- Equippable extra skills
- Equippable extra limit breaks

The upgrade screen provides a comparison between the current and next levels, including AP cost, description, power, element, status effects, buffs and targeting.

For example, I opened Matt's **Steal Item** skill. It displayed the level 1 and level 2 versions and their differences.

Extra skills and extra limit breaks have separate selection panels. The game accounts for character compatibility and skills already assigned to another character.

There are also learn, upgrade and forget operations.

#### What the player can inspect before selecting

The following details come from tracing the game scripts and English strings. Skills and limit breaks use the same display code.

- **Grid.** Icons show the level, Max, or a plus for a learnable skill. Unavailable unlearned skills are dimmed. A character has a normal attack, 13 basic skills, two personal limit breaks and slots for eight extra skills and four extra limit breaks.
- **Hover.** A populated icon opens a tooltip immediately on rollover. The extra skill and extra limit break pickers also provide these previews. Empty slots have a separate tooltip. The player can inspect a candidate before equipping it.
- **Select in the main grid.** The panel changes. An unlearned skill previews level 1 and its AP cost. An upgrade compares current and next levels and shows the AP price, highlighting changes. A maxed skill shows its current details. The panel also shows available AP. A skill can change name or gain a targeting option on upgrade.
- **Select in an extra slot picker.** Choosing an eligible candidate equips it and returns to the grid. The picker is a particularly important place to make the tooltip accessible.
- **Battle.** Hovering previews a skill. Selecting it starts targeting with crosshairs. The battle menu accounts for available targets and alternative casts.

#### Tooltip and detail fields

Both show the localized name and description, plus six labeled fields. Several values are icons, so reading only text fields loses information.

| Field | What it tells the player |
|---|---|
| Type | Physical, magical or neither |
| Element | Element and percentage, when applicable |
| Target | Who can be selected, with a second target for alternative casts |
| Power | Level-dependent power, shown as dashes when zero. This is not a prediction of HP lost or restored. |
| Status | Effect, chance and magnitude or duration when shown |
| Buff | Affected stat or effect, signed change and chance when shown |

Weapon-dependent values can reflect the selected character's weapon and flairs. Alternative casts can have separate power, status and buff values. The description adds mechanics such as hit count, retargeting, accuracy, critical hits, backup effects and cooldown. Exact accuracy and critical chance are not standard display fields.

#### Costs and cooldowns

- **AP** pays for learning and upgrading. Ordinary skills, including equipped extras, have no mana cost in normal play. Some spell definitions retain MP values and a separate menu checks MP against `skillsSub`. All five characters initialize that list empty. Equipped extra skills go into `skillsMain`, whose battle menu checks cooldown and Syphon. Summons use SP separately.
- **Cooldown** appears in the localized description when applicable. The standard durations are 1, 2, 3, 5 and 10 turns. The corresponding internal `cooldownTime` values are 2, 3, 4, 6 and 11. In battle the disabled icon shows the live `cooldown` counter. Read that counter directly for remaining turns. Equipment and items can reduce the wait. Haste extra turns do not advance recovery.
- **Limit breaks** require a full personal limit bar and spend it on use. None of the 20 spells marked as limit breaks defines a turn cooldown. All learned and equipped breaks for that character share the bar.

#### Targeting and description examples

Read `Spell.target` and, when present, `Spell.alternative.target` alongside the localized description. The target identifies the main selection. The description can tell us who else is affected.

| Skill | Target and additional information |
|---|---|
| Steal Item | One enemy. Steals a random item, with better loot at higher levels and low accuracy. Level 1 to 2 raises power from 5 to 10 for 100 AP. No cooldown. |
| Slicing Cyclone | All enemies. Multiple physical hits with weapon-dependent effects. 1-turn cooldown. |
| Temper | One ally. Raises attack and grants Brave. 1-turn cooldown. |
| Heal More | All allies or stronger healing for one ally. 1-turn cooldown. |
| Purify | Choose all allies or all enemies. Removes common status problems while leaving neutral statuses. 2-turn cooldown. |
| Cleaver | Limit break. Starts on one enemy. Multiple weapon-based hits can retarget. |
| Ragnarok | Limit break. Targets all enemies and also raises attack and grants Brave to allies, including backups. |
| Genesis | Limit break. Hits all enemies with holy damage and revives allies or grants auto-revive, including backups. |

Other target modes include random enemies and a primary enemy with reduced effects on the others. A choice between two sides is distinct from affecting both sides at once.

**Accessibility implication.** Offer details on focus before activation. Keep the localized description available alongside structured stats. In the comparison panel, read the rendered values or snapshot each level correctly. The game temporarily advances the spell level to draw the preview and then restores it, so reading both live data references afterward can lose the differences.

**Source trail** in the local game scripts

- `MapMenu.as` — `showSkills`, `openSkillEquip1/2`, `equipSkill1/2`, `selectSkill`, `highlightSkillUpgrades`
- `Icon.as` — `onRollOverHandler` and disabled icon counter. `Tooltip.as` — frames 31–32 for Skills and 21 onward for battle. `EpicBattleFantasy5_fla/skilldisplay_3699.as` — selected detail cards
- `text/SetStrings.as` — `setSkillStrings`. `text/english/skills.as` and `text/english/menus.as` — descriptions, cooldown phrases and group help
- `Spell.as`, `Spells.as`, `Target.as` — level stats, alternatives and targeting. `BattleMenu.as` — menu availability, selection and cooldown assignment. `Battle.as` — `fadeCooldowns`. `Skills.as` and `Player.as` — limit consumption

**Navigation depth**

```text
Skills
    Character
        Skill group
            Skill
                Details
                Learn / Upgrade / Forget
            Extra skill slot
                Available skills
```

This is one of the more complicated pages because the same native panel changes its contents and controls depending on the selected skill.

### Summons — Ctrl+U

This is effectively a loadout manager.

It contains two collections:

- Available summons
- Equipped summons, with 18 slots

There are seven filters.

1. Show All
2. Attacks One
3. Attacks All
4. Buffs & Heals
5. Debuffs
6. Other Effects
7. Recently Caught

There are three sorting methods.

- SP Cost
- Name
- Bestiary

Available summons are paginated, with 50 entries per page and up to four page buttons.

The game supports:

- Equipping summons
- Unequipping summons
- Rearranging equipped summons
- Renaming captured monsters

The original interface uses drag-style selection and placement. Renaming opens another dialog with text input.

**Main complication:** We need a keyboard equivalent of picking up and placing an object, with cancellation and meaningful announcements. This behavior could also be reused for Party.

### Equips — Ctrl+E

Opens the shared character selector.

Each character has six equipment slots.

- Weapon
- Hat
- Armor
- Flair 1
- Flair 2
- Flair 3

The character panel also displays current statistics, prospective statistics, elemental resistances and status resistances.

Selecting a slot opens an equipment selection panel. Flairs use a separate selection panel from regular equipment.

The game supports equipment comparisons, removing flairs and identifying equipment already in use.

There is also a quick connection to Forge for eligible equipment.

#### Equipment presets

I found a completely separate submenu here that we need to account for.

- Save Equips
- Load Equips

Each character has six equipment preset slots. Presets can also be deleted.

Loading a preset ignores equipment currently being used by another character.

The native menu identifier changes to `sets` when entering this screen. **Our mod currently reports that we're back in the overworld while the preset menu is open.** This is an existing screen-detection gap.

Preset deletion also happens immediately in the original game, without confirmation.

### Forge — Ctrl+R

Opens a selector with twelve categories.

| # | Category |
|---|---|
| 1 | Swords |
| 2 | Staves |
| 3 | Guns |
| 4 | Bows |
| 5 | Toys |
| 6 | Male Hats |
| 7 | Male Armor |
| 8 | Female Hats |
| 9 | Female Armor |
| 10 | Flair Page 1 |
| 11 | Flair Page 2 |
| 12 | Flair Page 3 |

Selecting a category opens the equipment list. Selecting equipment opens a third panel containing:

- Equipment name and description
- Current level
- Current and upgraded statistics
- Resistances
- Damage effects
- Current and new special effects
- Required materials
- Owned and required material quantities
- Upgrade button

I opened Matt's starting weapon, **Ultra Pro 9000X**, and inspected its upgrade screen.

```text
Forge
    Category
        Equipment
            Upgrade details
                Upgrade
```

The three Flair pages are essentially subdivisions of one equipment category. We could combine them into one accessible Flair list if desired.

### Map — Ctrl+M

This is fundamentally different from the other pages.

It contains:

- World map divided into regions
- Explored and unexplored areas
- Current player location
- Current goal indicators
- Completed quest indicators
- Player-created markers
- Back button

The game tracks 110 map cells. Markers support three different visual states before removal.

Players can click arbitrary positions on the map to place markers.

There are no conventional tabs.

This page deserves a separate accessibility design. We could expose a list of discovered locations and objectives alongside a spatial navigation mode, potentially reusing concepts from our overworld cursor.

### Info — Ctrl+N

Info is actually a collection of five different menus. I opened all five.

#### Quests

- Completed quest count
- Quest-giving NPCs
- Quest information and completion state
- Connection to completed quest markers on the world map

The original interface relies heavily on icon tooltips.

#### Bestiary

- Number of scanned monsters
- Five pages
- Up to 50 monster positions per page
- Detailed monster information
- Previous and next monster navigation

This is a collection browser with a separate detail view.

#### Medals

- Achievement collection
- Total unlocked count
- Achievement information
- Delete functionality with confirmation

Medals persist across new games. Deletion therefore deserves an especially clear warning.

#### Records

A read-only statistics page containing thirteen records.

- Play time
- Steps walked
- Player deaths
- Foes defeated
- Foes spared
- Foes executed
- Chests opened
- Secrets found
- Bestiary entries
- Foes captured
- Equips collected
- Max damage
- Endless battle wave reached

This should be straightforward.

#### Cards

- Owned cards
- Total cards
- Aggregate permanent bonuses
- Individual card details
- Card level, element, description and perk

Cards are another example of a collection with an informational detail panel.

### Options — Backspace

Options now includes **Cheats & Challenges**. The panel reads the game's warning about per-save settings and Epic difficulty medals, then lists the visible checkboxes. Ctrl+Down reads a setting's description. Escape returns focus to the submenu button.

### Save — Ctrl+V

Contains:

- Seven manual save slots
- One automatic save slot
- Create Backup File button

Occupied slots can contain:

- Save location
- Play time
- Character levels
- Various game mode indicators

The automatic save slot cannot be manually overwritten.

The game has separate confirmation dialogs for overwriting and deleting saves. Empty slots can be saved to immediately.

The backup operation invokes a native file dialog, which we'll need to account for when handling keyboard focus.

### Party — Ctrl+P

Displays character cards divided between:

- Active party — up to three characters.
- Backup — up to two characters.

Each card contains character information including name, level, HP and EXP.

Character cards provide shortcuts to:

- Food
- Stats
- Skills
- Equips

The original game allows dragging cards to rearrange the party, including moving characters between active and backup positions.

The shortcuts are particularly interesting because they open other pages with the character already selected.

We need to decide how returning from these shortcuts should behave.

### Quit — Ctrl+Q

A simple confirmation dialog.

> Return to title screen?

- No
- Yes

No additional tabs or submenus. We can default focus to No.

## 3. Shared interaction patterns

After inspecting everything, I think we can cover nearly all the pages with a relatively small number of reusable components.

| Component | Used by |
|---|---|
| Category selector | Items, Forge, Info |
| Character selector | Stats, Skills, Equips |
| Read-only information list | Stats, Records, equipment details |
| Inventory or collection list | Items, Skills, Equips, Forge, Bestiary, Cards, Medals |
| Detail view | Skills, Forge, Bestiary, Cards |
| Comparison view | Skills, Equips, Forge |
| Target selector | Food, Steroids |
| Filter and sort picker | Summons |
| Pickup and placement | Summons, Party |
| Confirmation dialog | Save, Quit, Medals |
| Text input | Summon renaming |
| Slot selector | Saves, equipment presets |
| Spatial navigation | Map |

## 4. Important architectural findings

### Native menus are not consistently hierarchical

The game uses several different techniques to navigate between screens.

- Showing additional MovieClips.
- Changing the current frame of an existing MovieClip.
- Hiding and replacing panels.
- Changing `MapMenu.currentMenu`.
- Dynamically generating icons.
- Opening another top-level menu directly.

For instance, Forge keeps its category selector, equipment list and detail panel visible simultaneously. Skills replaces the contents of its existing panel. Equipment presets change the top-level menu identifier entirely.

We cannot reliably determine the active accessibility screen from `currentMenu` alone.

Our existing [InterfaceSounds.as](C:/home/projects/ebf5-access/mod/InterfaceSounds.as) already handles some of these distinctions for sound effects.

### Escape currently closes the entire page

I confirmed that the mod's `ui.back` action works independently of the original game's keyboard handler.

However, it generally closes the entire page, even from nested panels.

We'll need hierarchical back navigation that remembers focus at each level.

For example:

```text
Forge
    Swords
        Ultra Pro 9000X
            Upgrade details
```

Pressing Escape should progressively return to:

1. Ultra Pro 9000X in the equipment list.
2. Swords in the category list.
3. The overworld.

### Tooltips are essential

A considerable amount of game information exists exclusively in icon tooltips or mouse-hover behavior.

This includes item descriptions, equipment effects, skill information, quest requirements and medal descriptions.

We'll need to access the underlying game objects and their localized data. Reading visible text fields alone will miss substantial information.

### Mouse and keyboard navigation must remain synchronized

Because the original menus remain interactive, our accessibility layer needs to recognize when a mouse action changes a category, opens a detail panel, selects a character or closes a submenu.

This also matters for hot reloading.

## 5. Suggested implementation order

I'd approach these in increasing order of complexity, building reusable functionality along the way.

| Phase | Pages | Main functionality introduced |
|---|---|---|
| 1 | Quit, Records | Confirmation dialogs, informational lists |
| 2 | Stats | Character selection, grouped statistics |
| 3 | Items | Categories, inventory, targeting |
| 4 | Forge | Nested lists, comparisons, action results |
| 5 | Save, Cheats & Challenges | Slots, confirmations, additional settings |
| 6 | Info remaining sections | Collections, pagination, detailed information |
| 7 | Equips | Equipment selection, comparisons, presets |
| 8 | Skills | Conditional actions, upgrades, skill assignment |
| 9 | Party, Summons | Reordering, placement, filtering, renaming |
| 10 | Map | Spatial navigation and markers |

## 6. Relevant game source

The most useful integration points are in:

- [MapMenu.as](C:/home/projects/ebf5-access/decompiled/Epic%20Battle%20Fantasy%205/scripts/MapMenu.as) — Main menu management and most gameplay operations.
- [summonsMenu.as](C:/home/projects/ebf5-access/decompiled/Epic%20Battle%20Fantasy%205/scripts/summonsMenu.as) — Summon filtering, sorting and manipulation.
- [SaveMenu.as](C:/home/projects/ebf5-access/decompiled/Epic%20Battle%20Fantasy%205/scripts/SaveMenu.as) — Save operations and confirmations.
- [statsMenu.as](C:/home/projects/ebf5-access/decompiled/Epic%20Battle%20Fantasy%205/scripts/statsMenu.as) — Character statistics.
- [equipsMenu.as](C:/home/projects/ebf5-access/decompiled/Epic%20Battle%20Fantasy%205/scripts/equipsMenu.as) — Equipment presentation.
- [forgeMenu2.as](C:/home/projects/ebf5-access/decompiled/Epic%20Battle%20Fantasy%205/scripts/forgeMenu2.as) — Upgrade details.
- [KeyBindings.as](C:/home/projects/ebf5-access/mod/KeyBindings.as) — Our existing page shortcuts.

---

**My main recommendation is to design hierarchical menu navigation first.** Almost every remaining page would benefit from it, especially focus restoration, nested panels and contextual back behavior. We can retain our existing vertical-list interaction conventions throughout.

The live game was in Matt's house with only Matt recruited, so populated late-game collections, multi-character rearrangement and certain conditional operations were inspected through the game scripts rather than exercised directly.

I left the game running in the overworld. No code changes were made, no manual saves were written, and the runtime error count remained unchanged.
