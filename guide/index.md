# EBF5 Access Guide
This guide will help you get used to the mod and the game.

## External Links
- [Neoseeker - Epic Battle Fantasy 5 Walkthrough and Guide](https://www.neoseeker.com/epic-battle-fantasy-5/walkthrough): This is a good full walkthrough of the game. You can follow it if you like walkthroughs or are stuck.

## Opening the game
Every time you launch the game, you're confronted with a language picker. This is how the game works. Choose the language you like and press enter.
This will land you on an intro scene. Press enter to skip it. You're now in the title screen.

### Title Screen
The game uses weirdly organized grids for many menus. For consistency, user comfort and implementation ease, I chose to convey all menus as vertical lists.

Use up and down arrow keys to navigate the menu. You can start a new game, load an existing save, change game settings and a few other things here.

Let's change some settings.

Navigate down and open the options menu.
- Find "Toggle fullscreen mode" and enable it by pressing enter. This will make hotkeys that use "alt" as a modifier work predictably.
- If the music's too loud or quiet for your liking, locate it in this menu and use left and right arrows to adjust it (shift+left/right adjusts in smaller increments).
- You can change game difficulty here. I recommend the default "normal" difficulty if this is your first time. You can always change the difficulty in the middle of a playthrough, so don't worry about it.

Once you're done, press "esc" to return to the title screen.

## Starting a new game
Choose "New Game" from the title screen. This will directly start a game.

#### Matt's House
The first thing you'll see is a dialogue (more like a monologue in this instance), of our protagonist, Matt, playing a videogame and thinking out loud about it.
There are 11 scenes in this dialogue. Press enter to advance it. You can re-announce the current scene by pressing "r".

A power outage causes Matt's videogame to end, so he wants to resolve this disturbance.

The game drops us to the overworld. Press "z" to read which map we're in.

#### The Cursor
You can look around using the cursor. Moving the cursor does not move your character or take any action; it's a mod invention.

Press "c" to center the cursor on our player, then use arrow keys to look around.
Pay attention to the sounds that play when you move the cursor on a ground tile versus an obstacle such as a wall. They play different sound cues.

This is a good time to introduce the mod menu.

#### The Mod Menu
We won't go into detail here, for now I want to show you one setting.

Press `Alt-F10` to open the mod menu. You can change key bindings and tweak mod's behaviour here.

Go into Mod Settings, then Overworld, and check this checkbox:
- Do not report empty ground tiles while reviewing with the cursor

Close the mod menu by pressing "esc" a couple of times, you'll be back in the overworld. Look around using the cursor now. This change makes it so that tiles you can walk on don't get announced with speech, but the sound cues remain. If you like this better, keep it; otherwise you can restore the setting from the mod menu.

#### Back in the overworld
Every map in this game is a small grid, so you can easily navigate it without relying on the scanner. There are 6 items you can loot in this map. Try finding them all using the cursor. If you can't find it all, let me introduce the scanner.

#### The Scanner
The scanner passively scans and categorizes the things in the overworld. You don't need to do anything for it to scan, it does it automatically, continuously.

There are these categories:
- Loot: When you interact with these, you obtain items. These include chests, hidden pickups and pedestals (if there's something on them).
- NPCs: Friendly NPCs.
- Enemies: Enemies don't walk around or attack you if you don't interact with them. In the overworld, enemies are represented with small sprites, but when combat begins, there may be more than 1 enemy, and indeed more than 1 wave. You initiate combat yourself, which is unlike most games. Enemies that don't block important paths respawn eventually.
- Exits: These are area transitions such as doors and edges of the map that lead to other areas. In a map, there can be more than 1 exit that leads to the same zone, and often they lead to different isolated sections of the same zone.
- Signs: Signs are interactable things that don't do anything other than give you a bit of world building flavour.
- Objects: Everything else of note is categorized here; these include removable obstacles, puzzle blocks, switches and levers.

Use the `ctrl+page up` and `ctrl+page down` keys to change scanner categories, and `page up` / `page down` to enumerate items within that category.

#### Interacting with things
The mod has 2 ways of interacting with objects:
- Interact with object in front of you: `spacebar`
- Interact with the item at cursor or scanner: `ctrl+enter`
	If you last used the scanner, this action interacts with that item from the scanner. If you last used cursor keys to look around, the action will interact with the object aimed at by the cursor.
	Interacting with empty tiles attempts to walk there.

There are also convenience hotkeys for specific categories:
- `q` and `shift+q`: Loot
- `e`  / `shift+e`: Exits
- `r` / `shift+r`: Enemies
- `n` / `shift+n`: NPCs
- `o` / `shift+o`: Objects

#### Back in the game
Use the scanner to look around Matt's house.
Use the `q` key to locate any loot you missed, then use `ctrl+enter` to pick it up.
You can also move the cursor to the item selected in the scanner by pressing the "home" key.

Once you collect all the loot, use the `e` key to locate the door. Time to get some sunlight on us!

#### Outside Matt's House
There's one loot here, called "secret pickup". Visually these are sort of "hidden in plain sight", so the mod just lets you know. They're almost always basic loot anyway.
Take that loot, and locate your neighbour, Jeff. Have a chat by interacting with him. (use the "n" key if you can't find him).

Our next destination is "Outside Jerry's House", but notice that there are 2 exits called "Outside Jerry's house" here. In this instance, the reason is because they enter the map from different places. Think of a house having both a front door and a back door for example.

Let's enter it from the exit numbered 1 (Outside Jerry's House 1).

#### Outside Jerry's House
It looks like there's no one here, but there is loot! Let's pick them up. Oh. There's no path to the loot? Hmm.

This area has the first overworld puzzle you'll encounter. It's a rather easy one, so let me explain how block puzzles work.

You can push objects called "Block" 1 tile at a time, except that blocks can only be moved into tiles called "Block target" (there is more, but you'll figure it out when you see them, don't worry).
Here, we are supposed to move the blocks out of the way so we can reach two chests.

Move to the cell right of "Block 2", focus your cursor on the player by pressing "c" and look around. Try to take in the layout of the puzzle: the tiles you're interested in are called "Block", "Block Target" and chests.

To solve this puzzle, first push block 2 all the way to the left by interacting with it.

When you're adjacent to a push block, and facing towards it, pressing spacebar (to interact) pushes that block if it can be moved that way. Pushing does not move the player, so you need to take a step in that direction after pushing the block.

After pushing Block 2 all the way to the left, you'll have a clear path to "Secret Pickup". It's 1 step down and 1 step left of your location. Pick it up; it contains 1 Cactus.

To solve the second part of the puzzle, you need to push "Block 1" all the way to the bottom. Locate Block 1 and position your character 1 tile north of it, then push it down the same way we did with Block 2.

Your reward for solving the second part of this puzzle is the contents of Chest 2: A Lucky Clover and 2 Earth Balls.

If you made a mistake, and pushed the blocks to a place you can't recover from, don't worry. Exiting and re-entering the area will reset block positions.

Pick up every loot you can reach here (you can't get all yet) and let's leave back to "Outside Matt's House".

#### Outside Matt's House again
We're taking off to fight some foes. Better equip ourselves. If you've been following this guide so far, you should have 2 flairs to equip.

Open the equips panel by pressing `ctrl-e`.
This opens up a character chooser. For now, we only have Matt, so press enter.

Use up and down arrow keys to look at the various equipment slots. We don't have any other weapon, armor or hat, so we can't swap those. But we can equip our new flairs.
Press enter on Flair 1. This opens up a list where we can choose from available options. We only have 2 options here, and we have 3 slots, so equip both.

Many things in this game convey information with tooltips. The accessible version of tooltips is what's colloquially called "buffers". When you're looking at something that has a tooltip, use buffer hotkeys to read extra information:
- `ctrl+left` and `ctrl+right`: Switch between buffers (if the item has more than 1).
- `ctrl+up` and `ctrl+down`: Read lines from the selected buffer.

Investigate what your gear has to say about itself, then let's take off. Exit the map from "Hope Harbor Beach 1".

###
When you enter, Matt will let you know that there are foes around here. He will often break the fourth wall and give you information about the game.

Locate the enemy (group) called "Water Slime" and interact with it.

##### Battle Against Water Slimes
Enemy names and stats are unknown until you scan them, so the game will announce that some unknown enemies joined the battle. This is a game mechanic. We'll scan them in a bit, but let me first describe the layout of the battle screen.

Battles have 3 lanes.
- Top lane: This lane's informational. You can see whose turn it is, which wave you're on, weather and weather effects.
- Middle lane: Combatants are shown here. Your party is always to the left, and enemies are always to the right. You can have at most 3 active combatants, and there can be at most 5 enemies facing you at one time.
- Bottom lane: This is where you make combat choices like attacking, using items, using a skill, fleeing and so on.

During battle, characters sometimes speak. You need to press enter to dismiss those dialogues. Right now, Matt's probably talking about how he hates slimes!

Make it a habit to learn about your enemies; enemies have resistances and weaknesses that you must know in order to succeed in beating the game. Think about Pokémon, but instead of types determining resistances and weaknesses, each enemy has their own stats.
Let's scan them. In the bottom lane, open Tactics and choose "Scan Foes". (Don't forget: you can learn about skills, attacks and so on by reading their buffers).
When you press a skill that has a target, this will begin aiming. "Scan Foes" targets all enemies, so press enter, and it'll fire. This will consume your turn, and you'll learn that you're indeed fighting water slimes.

> Because you'll be using "Scan Foes" often, it's got its own hotkey: "o".

Now that we identified the enemies, let's look at their weaknesses. Arrow up to the middle lane, then go right and focus on a water slime.

Combatants have 2 buffers: Combat and Stats.
- Combat: This stores HP and combat effects like buffs, debuffs, status effects such as burn, poison and more.
- Stats: Here you can read a description of the enemy, its level, its defensive stats, elemental resistances / weaknesses, status resistances / weaknesses.

Because reading enemy stats to determine weaknesses is also a super common thing to do, there's a hotkey for it:
- `ctrl+1` to `ctrl+5`: Announces enemy weaknesses (`ctrl+1` for the first enemy, `ctrl+2` for the second and so on).
- `ctrl+alt+1` to `ctrl+alt+5`: Announces enemy resistances.

There are also hotkeys for reading enemy and ally combat effects:
- `alt+1` to `alt+5`: Announces enemy 1-5 combat effects, without descriptions.
- `shift+alt+1` to `shift+alt+5`: Same, but for allies.

You can find more hotkeys in the mod menu.


Back to fighting. It seems that we don't have any skill that would exploit water slimes' weaknesses, so let's just use normal attacks, which aren't elemental (note that they can be, depending on the weapon).

In the bottom lane, select "attack". This is a single-target attack, so you'll have to choose an enemy. Press enter to fire it.

> Note: The "attack" option in the bottom lane opens up a chooser when your limit break gauge is full. That's how the game does it, and I didn't want to change it.

Keep attacking. When you defeat the two slimes, a new wave of slimes will take their place (this is a 2-wave battle).
Normal attacks are also common, so there's a hotkey for them too: "a" will always start aiming a normal attack.

Defeat the new wave of slimes, and see what rewards you earned. You automatically receive any loot, so you can simply close this window. You'll be back in the overworld.

> Note that you rapidly heal outside combat.

#### Boss Battle?
Notice that there's one enemy simply named "Enemy 2" in this map. There's a surprise there, so the mod doesn't name the enemy. Go interact with it. When you get close, Matt says something about an ambush. Keep going and interact.

As always, Matt's teaching us how to play the game with dialogue. In this case, he's suggesting we scan this new enemy to learn about it. Do so by using "Scan Foes" (there's no resource limit to it; use as many times as you need).
Turns out this is NoLegs, a cat with no limbs. Investigate its stats. Hmm, it's weak to water, do we have any water moves?

While basic attacks are fine, you would quickly be bored if they were the only ways to attack.
Each playable character has a unique set of skills they can learn and upgrade.
In Matt's case, he comes with some skills already learned, and one of them is a water attack!

Locate and press the "skills" button in the bottom lane, or use its hotkey: "s". Here Matt has a skill called Geyser. Use ctrl+up/down to learn about it, then cast it on NoLegs.
Assuming it didn't miss, you'll have annoyed the cat to surrender, and earn a reward. This is a special interaction. I'll explain why in a bit.

After combat, NoLegs will join your party.

These special interactions are reserved for battles against playable characters. You'll always recruit the character, but there's a unique way to go about it for each. For NoLegs, it was wetting it (because cats hate water, right). Doing it the special way unlocks the relevant medal (medals are achievements).

#### Saving Progress
Use the `ctrl+v` hotkey to open the save menu. The game only lets you save games here. Loading is done in the title screen.
Choose a slot, and perss enter to save.

The game also has a dedicated autosave slot. It's updated when you enter a map, or exit combat, but it's best not to rely on it.

### Next Steps
The guide ends here, but if I've done my job right, you'll figure out the rest without much challenge.
Don't forget to give a thorough look to mod settings, and in particular key bindings.

Good luck and have fun!
