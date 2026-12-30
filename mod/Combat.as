package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;
    import flash.utils.getQualifiedClassName;

    public class Combat {
        public static const SEARCH_ACTIONS:Array = ["combat.search.finish", "combat.search.cancel",
            "combat.search.next", "combat.search.previous", "combat.search.first", "combat.search.last"];
        private static const COMMANDS:Array = ["recent","attack","skill","tactics","summon","equip","item"];
        private const quickActions:Array = [];
        private static const LANES:Array = ["top","middle","bottom"];
        private var battle:Object;
        private var strings:Object;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var details:CombatDetails;
        public var events:CombatEvents;
        private var hud:MovieClip;
        private var actor:Object;
        private var lane:int;
        private var positions:Array;
        private var picker:String;
        private var aiming:Boolean;
        private var index:int;
        private var saved:int;
        private var rows:Array;
        // Never expose game objects through the dev server's JSON view.
        private var objects:Array;
        private var nativeMenu:String;
        private var cursor:Object;
        private var settings:Object;
        private var quick:CombatOptions;
        private var equips:EquipsPage;
        private var equipping:Boolean;
        private var logIndex:int = -1;
        private var emptyLog:Array;

        public function Combat(domain:ApplicationDomain, language:Localization, announce:Function,
                               cues:InterfaceSounds, reader:ItemBuffers, config:ModConfig) {
            for each (var action:Object in KeyBindings.actions)
                if (action.group == "combat.quick") quickActions.push(action.id);
            settings = domain.getDefinition("Options");
            battle = domain.getDefinition("Battle");
            strings = domain.getDefinition("text.SetStrings");
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            details = new CombatDetails(domain, language, reader);
            equips = new EquipsPage(domain, language, announce, cues, reader, true);
            events = new CombatEvents(domain, details, locale, speak, config);
        }

        public function get active():Boolean { return actor != null; }
        public function get menuOpen():Boolean { return equipping || logOpen || quick != null; }
        private function get logOpen():Boolean { return logIndex >= 0; }

        public function update(state:GameState, restore:Boolean):void {
            var next:MovieClip = state.battle;
            if (next != hud) {
                hud = next;
                reset();
            }
            if (!hud) return;
            var gear:Boolean = hud.currentMenu == "equip" || hud.currentMenu == "equip2";
            if (!state.commandsVisible || hud.setsMenu.visible ||
                (!gear && COMMANDS.indexOf(hud.currentMenu) < 0)) {
                if (active) reset();
                return;
            }
            var opening:Boolean = actor != battle.currentPlayer;
            if (opening) {
                reset();
                actor = battle.currentPlayer;
                if (!actor) return;
            }
            if (gear) {
                quick = null;
                logIndex = -1;
                equipping = true;
                equips.update(state, restore);
                return;
            }
            // Also follow mouse selection, cancellation and reloads during targeting.
            if (opening || equipping || nativeMenu != hud.currentMenu || cursor != hud.cursor) {
                var returnToEquip:Boolean = equipping && hud.currentMenu == "recent";
                if (equipping) closeEquips();
                quick = null;
                logIndex = -1;
                lane = 2;
                positions[2] = COMMANDS.indexOf(returnToEquip ? "equip" : hud.currentMenu);
                aiming = Boolean(hud.cursor);
                picker = hud.currentMenu == "recent" && !aiming ? null : hud.currentMenu;
                rebuild(0, opening ? details.name(actor) + ", " : "");
            } else if (restore) {
                if (quick) quick.read();
                else if (logOpen) readLog();
                else rebuild(index);
            }
        }

        private function closeEquips():void {
            equipping = false;
            equips.update(null, false);
        }

        private function reset():void {
            if (equipping) closeEquips();
            if (active) buffers.clear();
            quick = null;
            actor = cursor = null;
            logIndex = -1;
            nativeMenu = picker = null;
            rows = objects = null;
            positions = [0,0,0];
            saved = 0;
            aiming = false;
            lane = 2;
        }

        public function actions():Array {
            if (equipping) return equips.actions();
            if (quick) return quick.actions();
            if (logOpen) return ["mod.open","ui.back","ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.read"];
            var result:Array = ["mod.open","combat.log","combat.back","combat.wave","combat.weather"]
                .concat(KeyBindings.combatReads, quickActions);
            result.push("combat.first","combat.last");
            if (aiming) return result.concat("combat.left","combat.right","combat.activate");
            result.push("combat.up","combat.down");
            if (!picker) result.push("combat.left","combat.right");
            if (lane == 2) result.push("combat.activate","combat.search.start");
            return result;
        }

        public function inspect():Object {
            if (equipping) return equips.inspect();
            if (quick) return quick.inspect();
            if (logOpen) return {screen:"combat.log", items:logRows, focused:logIndex, actions:actions()};
            var screen:String = aiming ? "target" : picker ? "picker." + picker : LANES[lane];
            return {screen:"combat." + screen, items:rows, focused:index, actions:actions(),
                    actor:details.name(actor), wave:hud.foeBars.waveBox.text};
        }

        private function add(id:String, label:String, object:Object = null, role:String = "text", disabled:Boolean = false):void {
            rows.push({id:id, label:label, role:role, value:"", disabled:disabled});
            objects.push(object);
        }

        private function roster(group:Array):Array {
            var members:Array = [];
            for each (var member:Object in group)
                if (member && (member.isPlayer || !member.dead)) members.push(member);
            return members;
        }

        private function unitRow(unit:Object, mark:Object = null, scope:String = ""):void {
            var group:Array = unit.isPlayer ? battle.players : battle.foes;
            var members:Array = roster(group);
            var position:int = members.indexOf(unit);
            var label:String = details.name(unit) + ", " + details.hp(unit);
            // The bomb's countdown bubble is visible independently of Scan Foe.
            if (!unit.isPlayer && unit.graphic && "countdown" in unit.graphic)
                label += ", " + locale.format("combat.countdown", String(unit.graphic.countdown));
            if (position >= 0) label += ", " + locale.position(position, members.length);
            var id:String = unit.isPlayer ? "player." + unit.playerNo : "foe." + group.indexOf(unit);
            if (scope) {
                id = "group." + mark.type + "." + id;
                label = scope + ", " + label;
            }
            add(id, label, mark ? {mark:mark, unit:unit} : unit);
        }

        private function get waveLabel():String {
            return strings.getMenusFile().wave + " " + hud.foeBars.waveBox.text;
        }

        private function get weatherLabel():String {
            return strings.getMenusFile().weather + " " + hud.foeBars.weatherBox.text;
        }

        private function buildLane():void {
            var menu:Object = strings.getMenusFile();
            if (lane == 0) {
                add("turn", locale.format("combat.turn", details.name(actor)));
                add("wave", waveLabel);
                add("weather", weatherLabel);
                add("sp", menu.SP + " " + hud.playerBars.spBox.text);
            } else if (lane == 1) {
                for each (var unit:Object in battle.players.concat(battle.foes))
                    if (unit && (unit.isPlayer || !unit.dead)) unitRow(unit);
            } else {
                for each (var id:String in COMMANDS) {
                    add(id, locale.combatCommand(id), null, "button",
                        id == "summon" && !hud.commandMenu.summon.visible);
                }
            }
        }

        private function buildMoves():void {
            var panels:Array = picker == "item" ? [hud.skillMenuHuge] : [hud.skillMenuSmall, hud.skillMenuBig];
            for each (var panel:MovieClip in panels) {
                if (!panel.visible) continue;
                for (var i:int = 0; i < panel.numChildren; i++) {
                    var icon:Object = panel.getChildAt(i);
                    if (getQualifiedClassName(icon) != "Icon" || !icon.data || !icon.onClick) continue;
                    if (picker == "item") {
                        var item:Object = icon.data;
                        if (icon.disabled || item.quantity <= 0) continue;
                        add("item." + item.SID, buffers.itemLabel(item), icon, "choice");
                    } else {
                        add("move." + rows.length, details.moveLabel(icon.data, icon.disabled), icon, "choice", icon.disabled);
                    }
                }
            }
            if (!rows.length) add("empty", locale.text("empty"));
        }

        private function buildTargets():void {
            var menu:Object = strings.getMenusFile();
            var groups:Array = [];
            // The game retains detached crosshairs, including party switches.
            for each (var mark:Object in hud.crosshairs) {
                if (mark.parent != hud || !mark.visible || getQualifiedClassName(mark) == "Crosshair3") continue;
                if (mark.target) unitRow(mark.target, mark);
                else groups.push(mark);
            }
            // The game creates foes first, but allies are on the left.
            if (groups.length == 2 && groups[0].type == 1 && groups[1].type == 2)
                groups.reverse();
            // Some spells create the alternative group before the single targets.
            for each (mark in groups) {
                var label:String = [null,menu.targetAllFoes,menu.targetAllPlayers,menu.targetAll][mark.type];
                // Each member is inspectable, but all commit the same native group action.
                var members:Array = mark.type == 1 ? battle.foes : mark.type == 2 ? battle.players :
                                    battle.players.concat(battle.foes);
                var start:int = rows.length;
                for each (var unit:Object in members) {
                    if (!unit || (!unit.isPlayer && unit.dead)) continue;
                    // Player.passItem skips these recipients even when a group crosshair exists.
                    if (picker == "item" && (unit.dead || unit.status.stuffed)) continue;
                    unitRow(unit, mark, label);
                }
                if (rows.length == start && picker != "item") add("group." + mark.type, label, {mark:mark, unit:null});
            }
        }

        private function rebuild(at:int, prefix:String = "", previousMove:Object = null):void {
            nativeMenu = hud.currentMenu;
            cursor = hud.cursor;
            rows = [];
            objects = [];
            if (aiming) {
                buildTargets();
                if (!rows.length) {
                    cancelTarget(locale.text("combat.noTargets") + ". ");
                    return;
                }
            } else if (picker) {
                buildMoves();
                if (previousMove) {
                    for (var i:int = 0; i < objects.length; i++)
                        if (objects[i] && objects[i].data == previousMove) at = i;
                }
            }
            else {
                buildLane();
                at = positions[lane];
            }
            index = Math.min(at, rows.length - 1);
            focus(index, prefix);
        }

        public function focus(at:int, prefix:String = ""):void {
            if (at >= 0 && at < rows.length) index = at;
            if (!aiming && !picker) positions[lane] = index;
            buffers.clear();
            var object:Object = objects[index];
            if (aiming) {
                if (object.unit) details.combatant(object.unit);
            } else if (picker) {
                if (object && picker == "item") buffers.addItem(object.data);
                else if (object) details.moveBuffer(object.data);
            } else if (lane == 1) details.combatant(object);
            else if (rows[index].id == "weather") details.weatherBuffer();
            else if (rows[index].id == "attack" && !hasAttackMenu) details.moveBuffer(actor.skillsLimit[0]);
            else if (rows[index].id == "skill") details.weaponBuffer();
            readRow(prefix);
        }

        private function get hasAttackMenu():Boolean {
            return actor.limit == 100 && actor.hasLimitSkill() && hud.commandMenu.limit.visible;
        }

        private function readRow(prefix:String = ""):void {
            if (!aiming && lane == 2 && rows[index].id != "empty")
                MenuDriver.announceItem(locale, speak, rows, index, prefix);
            else speak(prefix + rows[index].label, true);
        }

        private function open(id:String):void {
            if (id == "attack") hud.openAttackMenu();
            else if (id == "skill") hud.openSkillMenu();
            else if (id == "tactics") hud.openTacticsMenu();
            else if (id == "summon") hud.openSummonMenu();
            else if (id == "item") hud.openItemMenu();
        }

        private function cancelTarget(prefix:String = ""):void {
            var previousMove:Object = hud.selectedSkill;
            hud.cancelSelection(); // Native cancellation always opens Recent.
            aiming = false;
            if (picker == "attack" && !hasAttackMenu) picker = null;
            if (picker) open(picker);
            rebuild(saved, prefix, previousMove);
        }

        private function quickAction(id:String):void {
            if (id == "swap" && battle.players.length == 1) {
                speak(locale.text("combat.unavailable"), true);
                return;
            }
            // Native menu buttons toggle closed when invoked twice.
            if (aiming) hud.cancelSelection();
            else if (hud.currentMenu != "recent") hud.openRecentMenu();
            aiming = false;
            picker = null;
            lane = 2;
            rows = [];
            objects = [];
            // Set focus silently so only the resulting menu or target speaks.
            if (id == "swap" || id == "scan") {
                positions[2] = COMMANDS.indexOf("tactics");
                picker = "tactics";
                open(picker);
                buildMoves();
                for (var i:int = 0; i < objects.length; i++) {
                    if (objects[i] && objects[i].data.SID == id && !objects[i].disabled) {
                        index = i;
                        activate();
                        return;
                    }
                }
                rebuild(0, locale.text("combat.unavailable") + ". ");
                return;
            }
            index = positions[2] = COMMANDS.indexOf(id);
            buildLane();
            if (rows[index].disabled) rebuild(index, locale.text("combat.unavailable") + ". ");
            else activate(id == "attack");
        }

        private function activate(normalAttack:Boolean = false):void {
            var row:Object = rows[index];
            var object:Object = objects[index];
            if (row.disabled || row.id == "empty") {
                speak(locale.text("combat.unavailable"), true);
                return;
            }
            if (aiming) {
                if (object.mark.parent != hud || !object.mark.visible) return;
                MenuDriver.click(MovieClip(object.mark));
                if (!hud.commandMenu.visible) reset();
                return;
            }
            if (!picker) {
                if (row.id == "equip") {
                    sounds.play("menuOpen");
                    hud.openEquipMenu();
                    return;
                }
                if (normalAttack) {
                    hud.currentMenu = "attack";
                    hud.selectSkill(actor.skillsLimit[0]);
                } else open(row.id);
                if (!hud.cursor) picker = row.id;
                saved = 0;
            } else {
                if (!object.stage || object.disabled) {
                    speak(locale.text("combat.unavailable"), true);
                    return;
                }
                saved = index;
                var message:String = locale.format("combat.uses", details.name(actor), object.data.name);
                MenuDriver.click(MovieClip(object));
                if (!hud.commandMenu.visible) {
                    reset();
                    if (!events.hasSelection) events.announce(message);
                    return;
                }
            }
            aiming = Boolean(hud.cursor);
            sounds.play("menuOpen");
            rebuild(0, aiming ? hud.selectedSkill.name + ", " : "");
        }

        private function get logRows():Array {
            return events.entries.length ? events.entries : emptyLog;
        }

        private function readLog():void {
            if (!events.entries.length) {
                emptyLog = [{id:"empty", role:"text", label:locale.text("combat.logEmpty"), value:""}];
                speak(emptyLog[0].label, true);
            } else MenuDriver.announceItem(locale, speak, events.entries, logIndex);
        }

        private function openOptions():void {
            quick = new CombatOptions(hud, battle, settings, strings, locale, speak, sounds, buffers);
            if (!quick.available) {
                quick = null;
                speak(locale.text("combat.unavailable"), true);
                return;
            }
            sounds.play("menuOpen");
            quick.read(strings.getMenusFile().hud9 + ", ");
        }

        public function input(action:String, destination:int = -1):void {
            if (equipping) {
                if (action == "ui.back") sounds.play("menuClose");
                equips.input(action, destination);
                return;
            }
            if (quick) {
                if (!quick.input(action, destination)) {
                    quick = null;
                    sounds.play("menuClose");
                    focus(index);
                }
                return;
            }
            if (action == "combat.wave" || action == "combat.weather") {
                speak(action == "combat.wave" ? waveLabel : weatherLabel + ". " + details.weatherDescription, true);
                return;
            }
            var read:Object = KeyBindings.readById[action];
            if (read) {
                var units:Array = read.party ? battle.players.concat(battle.standbyPlayers) : roster(battle.foes);
                var unit:Object = units[read.number - 1];
                if (unit) speak(details.summary(unit, read.kind), true);
                return;
            }
            if (action == "combat.log") {
                buffers.clear();
                sounds.play("menuOpen");
                logIndex = Math.max(0, events.entries.length - 1);
                readLog();
                return;
            }
            if (logOpen) {
                if (action == "ui.back") {
                    logIndex = -1;
                    sounds.play("menuClose");
                    focus(index);
                    return;
                }
                var at:int = MenuDriver.move(action, logIndex, logRows.length, destination);
                if (at != logIndex) sounds.play("selection");
                else if (!MenuDriver.shouldRead(action, logRows.length)) return;
                logIndex = at;
                readLog();
                return;
            }
            if (quickActions.indexOf(action) >= 0) {
                quickAction(action.substr("combat.quick.".length));
                return;
            }
            if (action == "combat.activate") {
                activate();
                return;
            }
            if (action == "combat.back") {
                if (!aiming && !picker) {
                    openOptions();
                    return;
                }
                sounds.play("menuClose");
                if (aiming) cancelTarget();
                else {
                    if (hud.currentMenu != "recent") hud.openRecentMenu();
                    picker = null;
                    rebuild(positions[2]);
                }
                return;
            }
            var up:Boolean = action == "combat.up";
            if (!picker && !aiming && (up || action == "combat.down")) {
                var nextLane:int = lane + (up ? -1 : 1);
                if (nextLane < 0 || nextLane > 2) {
                    if (rows.length == 1) readRow();
                    return;
                }
                lane = nextLane;
                sounds.play("selection");
                rebuild(positions[lane]);
                return;
            }
            if (rows.length == 1) {
                readRow();
                return;
            }
            var next:int = index;
            if (action == "combat.first") next = 0;
            else if (action == "combat.last") next = rows.length - 1;
            else next += up || action == "combat.left" ? -1 : 1;
            if (next != index && next >= 0 && next < rows.length) {
                sounds.play("selection");
                focus(next);
            }
        }
    }
}
