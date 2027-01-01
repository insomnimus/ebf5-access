package {
    import flash.display.*;
    import flash.events.MouseEvent;
    import flash.text.TextField;
    import flash.system.ApplicationDomain;

    public class MenuDriver {
        private var game:MovieClip;
        private var domain:ApplicationDomain;
        private var announceSpeech:Function;
        private var cancelledThisFrame:Boolean;

        private function speak(text:String, interrupt:Boolean = true):void {
            announceSpeech(text, interrupt && !cancelledThisFrame);
        }

        // Let the response to the same input follow the cancellation announcement.
        public function cancelPlayback():void {
            if (!rep.active) return;
            rep.cancel();
            cancelledThisFrame = true;
        }
        private var options:Object;
        private var pendingMedals:Array = [];
        private var locale:Localization;
        private var bindings:KeyBindings;
        private var overlay:ModMenu;
        private var search:MenuSearch;
        private var editor:TextEditor;
        private var labelTarget:Object;
        public var sounds:InterfaceSounds;
        private var dialogue:Dialogue;
        public var cursor:MapCursor;
        public var scanner:MapScanner;
        public var rep:RepInterpreter;
        private var settings:ModConfig;

        public function puzzle():Object {
            return new RepWorld(game, domain, locale, settings).snapshot();
        }
        public var macros:MacroPanel;
        private var world:Overworld;
        public var combat:Combat;
        private var buffers:ItemBuffers;
        private var panel:MovieClip;
        private var page:String;

        public function nativeState():Object {
            var state:GameState = new GameState(game);
            return {screen:state.screen, mapPath:state.mapPath, allowsMovement:state.allowsMovement,
                    shopType:state.shop ? state.shop.type : null};
        }
        private var loadingSave:Boolean;
        private var picker:String;
        private var parentFocus:String;
        private var list:MainMenuItems;
        private var index:int = -1;
        private static const TITLE_BUTTONS:Object = {
            "continue":"b2", custom:"b7", options:"b3", medals:"b4", credits:"b5"
        };

        public function MenuDriver(root:MovieClip, gameDomain:ApplicationDomain, announce:Function, config:ModConfig, footsteps:Footsteps) {
            game = root;
            settings = config;
            domain = gameDomain;
            announceSpeech = announce;
            options = domain.getDefinition("Options");
            sounds = new InterfaceSounds(options);
            locale = new Localization(options, domain.getDefinition("text.SetStrings"));
            rep = new RepInterpreter(new RepWorld(game, domain, locale, config), locale, speak);
            bindings = new KeyBindings(config);
            overlay = new ModMenu(locale, bindings, speak, config);
            dialogue = new Dialogue(domain, locale, automaticSpeech);
            cursor = new MapCursor(domain, locale, speak, config, footsteps);
            scanner = new MapScanner(domain, locale, speak, config, cursor);
            macros = new MacroPanel(game, domain, locale, speak, config, scanner, rep, sounds);
            buffers = new ItemBuffers(domain, locale, speak);
            combat = new Combat(domain, locale, automaticSpeech, sounds, buffers, config);
            world = new Overworld(locale, speak, footsteps, cursor, scanner, domain, sounds, buffers);
        }

        // Automatic focus and dialogue must not cut off the last hit of a turn.
        private function automaticSpeech(text:String, interrupt:Boolean = true):void {
            speak(text, interrupt && !combat.events.queued);
        }

        // Check the topmost panel each frame. Build potentially large lists only
        // on transitions and on demand, including after a mouse interaction.
        public function update(refresh:Boolean = false, restore:Boolean = false):void {
            var languageChanged:Boolean = locale.selectLanguage(options.language);
            if (languageChanged) search = null;
            if (macros.active) {
                if (macros.valid) {
                    if (languageChanged) macros.refresh();
                    return;
                }
                macros.close();
                search = null;
            }
            if (overlay.active) {
                world.release();
                if (languageChanged) overlay.refresh();
                return;
            }
            var state:GameState = new GameState(game);
            // Cancel before announcing the newly opened dialogue or panel.
            if (!state.allowsMovement) cancelPlayback();
            var current:MovieClip = state.current;
            var textbox:MovieClip = state.textbox;
            var hud:MovieClip = state.hud;
            var battle:MovieClip = state.battle;
            var prompt:MovieClip = state.prompt;
            var screen:String = state.screen;
            // Returning from a map can leave keyboard focus on its detached player.
            if (screen == "title" && game.stage.focus && !game.stage.focus.stage)
                game.stage.focus = null;
            // Disable Continue during the native fade and wait for a playable map.
            var loaded:Boolean = loadingSave && hud && hud.maps && hud.maps.player;
            if (loaded) {
                loadingSave = false;
                speak(locale.text("loaded"), true);
            } else if (loadingSave && screen == "continue") {
                current = null;
                screen = "loading";
            }
            // Baseline the first frame silently when reloading an existing screen.
            if (list && dialogue.active != Boolean(textbox))
                sounds.play(textbox ? "dialogueBegin" : "dialogueEnd");
            if (battle && textbox && !dialogue.active) combat.events.flush(false);
            if (!battle) combat.events.clear();
            dialogue.update(textbox, restore || languageChanged, battle != null);
            if (hud && !world.active && list && index >= 0 && list.help[list.items[index].id])
                buffers.clear();
            world.update(state, restore || languageChanged, loaded);
            combat.update(state, restore || languageChanged);
            var mapMenu:Boolean = screen.indexOf("overworld.") == 0;
            // Info tabs play their own cue. Only the preview and dialog open a child.
            var path:String = state.mapPath;
            if (state.mapRoot == "goals" && path != "goals/foestatsMenu" && path != "goals/medalsMenu/delete")
                path = "goals";
            sounds.updateMap(path);
            var changed:Boolean = current != panel || screen != page;
            if (changed || (labelTarget && (dialogue.active || !state.allowsMovement))) {
                editor = null;
                labelTarget = null;
            }
            // A mouse interaction can replace the active panel or its rows.
            if (search && (changed || dialogue.active || currentView().items != search.items))
                search = null;
            var returning:Boolean = page == "overworld.options.cheats" && screen == "overworld.options";
            var openingOptions:Boolean = changed && screen == "overworld.options" && !returning;
            if (!languageChanged && !changed && !refresh && (index >= 0 || !current) &&
                (!list.dialog || list.dialog.visible == (list.screen == "delete"))) return;
            var oldId:String = index < 0 ? null : list.items[index].id;
            var next:MainMenuItems = new MainMenuItems(locale);
            if (screen == "combat.naming") next.naming(current);
            else if (screen == "combat.victory") {
                var flags:Object = domain.getDefinition("Flags");
                next.victory(current, domain.getDefinition("Battle"), domain.getDefinition("Players"),
                             domain.getDefinition("text.SetStrings"), flags.expStyle == flags.NO_EXP && !options.alwaysScaleFoes);
            } else if (prompt) next.confirmation(prompt, screen);
            else next.build(current, screen);
            if (changed || !next.pickers[picker]) picker = null;
            if (picker) next = next.pickers[picker];
            // Only keep the parent's focus while its picker or confirmation is open.
            var wanted:String = oldId;
            if (changed) {
                parentFocus = null;
                wanted = screen == "title" ? TITLE_BUTTONS[current.previousMenu] : null;
                if (returning) wanted = "cheats";
            } else if (next.screen != list.screen) {
                changed = true;
                if (next.screen == screen) {
                    wanted = parentFocus;
                    parentFocus = null;
                } else {
                    parentFocus = oldId;
                    wanted = next.selected;
                }
            }
            if (list) {
                if (screen == page && next.screen != list.screen) {
                    sounds.play(next.screen == screen ? "menuClose" : "menuOpen");
                } else if (screen != page && current && screen != "intro" && !mapMenu) {
                    sounds.play(screen == "title" && panel == current ? "menuClose" : "menuOpen");
                }
            }
            if (changed) search = null;
            panel = current;
            page = screen;
            list = next;
            index = list.items.length ? 0 : -1;
            for (var i:int = 0; i < list.items.length; i++) {
                if (list.items[i].id == wanted) index = i;
            }
            if (index >= 0 && (restore || languageChanged || changed || oldId != list.items[index].id)) {
                updateHelp();
                if (screen == "combat.victory") announceItem(locale, automaticSpeech, list.items, index, list.question + " ");
                else if (list.question) announceItem(locale, speak, list.items, index, list.question + " ");
                else if (openingOptions) announceItem(locale, speak, list.items, index, locale.pageName(screen) + ", ");
                else announce();
            }
        }

        private function updateHelp():void {
            buffers.clear();
            if (index < 0) return;
            var item:Object = list.items[index];
            var tip:String = list.help[item.id];
            if (tip) buffers.add(locale.text("details"), [tip]);
        }

        private function announce():void {
            announceItem(locale, speak, list.items, index);
        }

        private static function hasRole(item:Object):Boolean {
            return item.role != "text" && item.role != "choice" && item.role != "binding";
        }

        public static function itemText(locale:Localization, item:Object, includeRole:Boolean = false):String {
            if (item.role == "binding") return locale.format("binding", item.label, item.value);
            var text:String = item.label;
            if (includeRole && hasRole(item)) text += " " + locale.text(item.role);
            if (item.disabled) text += " " + locale.text("disabled");
            if (item.value) text += " " + item.value;
            return item.usable ? locale.format("usableItem", text) : text;
        }

        public static function announceItem(locale:Localization, speak:Function, items:Array, index:int, prefix:String = "", interrupt:Boolean = true):void {
            var item:Object = items[index];
            var separator:String = hasRole(item) && !item.value ? " " : ", ";
            speak(prefix + itemText(locale, item, true) + separator + locale.position(index, items.length), interrupt);
        }

        private function actions():Array {
            if (world.active) return world.actions();
            if (dialogue.active) return ["mod.open", "dialogue.advance", "dialogue.repeat"];
            if (combat.active) return combat.actions();
            if (index < 0) return ["mod.open"];
            var result:Array = ["mod.open", "ui.next", "ui.previous", "ui.first", "ui.last", "ui.read"];
            if (page == "combat.victory") result.push("dialogue.advance");
            if (page != "combat.victory" || list.items[index].role == "button") result.push("ui.activate");
            if (list.back) result.push("ui.back");
            result.push("ui.up", "ui.down");
            if (list.items[index].role == "slider")
                result.push("ui.left", "ui.right", "ui.fineLeft", "ui.fineRight");
            return result;
        }

        public function inspect():Object {
            update(!search);
            var view:Object = currentView();
            if (editor) {
                view.editing = true;
                view.actions = [];
                return view;
            }
            if (search) {
                view.actions = combatControls ? Combat.SEARCH_ACTIONS : MenuSearch.ACTIONS;
                view.search = search.inspect();
                return view;
            }
            if (searchable(view)) view.actions = view.actions.concat("search.start");
            if (view.screen != "mod.capture" && view.screen != "mod.confirm")
                view.actions = view.actions.concat(Buffers.ACTIONS);
            return view;
        }

        private function get combatControls():Boolean {
            return combat.active && !combat.menuOpen && !overlay.active;
        }

        private function searchable(view:Object):Boolean {
            return !view.dragging && view.actions.indexOf("ui.first") >= 0;
        }

        private function currentView():Object {
            if (macros.active) return macros.inspect();
            if (overlay.active) return overlay.inspect();
            if (world.active) return world.inspect();
            if (dialogue.active) return {screen:"dialogue", focused:0, actions:actions(),
                items:[{id:"dialogue", role:"text", label:dialogue.line, value:""}]};
            if (combat.active) return combat.inspect();
            return {screen:list.screen, items:list.items, focused:index, actions:actions()};
        }

        public static const VOLUME_DELTAS:Object = {"ui.left":-5, "ui.right":5, "ui.fineLeft":-1, "ui.fineRight":1, "ui.activate":0};

        private function volume(id:String, delta:int):void {
            // The original slider samples mouseX even for synthetic events.
            if (delta) options[id] = Math.max(0, Math.min(100, options[id] + delta));
            else if (id == "music") options.toggleMusic();
            else options.toggleSound();
            domain.getDefinition("MapMenu").optionsUpdate();
            options.save();
            update(true);
            speak(list.items[index].value, true);
        }

        public static function shouldRead(action:String, count:int):Boolean {
            if (action == "ui.read") return true;
            if (action == "ui.up" || action == "ui.down") return count <= 1;
            return count == 1 && (action == "ui.first" || action == "ui.last" ||
                                  action == "ui.previous" || action == "ui.next");
        }

        public static function move(action:String, index:int, count:int, destination:int = -1):int {
            if (destination >= 0 && destination < count) return destination;
            if (action == "ui.first") return 0;
            if (action == "ui.last") return count - 1;
            if ((action == "ui.next" || action == "ui.down") && index < count - 1) return index + 1;
            if ((action == "ui.previous" || action == "ui.up") && index > 0) return index - 1;
            return index;
        }

        public function release(code:uint = 0):void { world.release(code); }
        public function keyRepeated(code:uint):void { world.keyRepeated(code); }
        public static function orderedMedals(icons:Array, parent:MovieClip = null):Array {
            var unlocked:Array = [];
            var locked:Array = [];
            for each (var icon:Object in icons) {
                if (!icon || (parent && icon.parent != parent)) continue;
                if (icon.data.unlocked) unlocked.push(icon);
                else locked.push(icon);
            }
            return unlocked.concat(locked);
        }

        public static function syncMedals(icons:Array, locale:Localization, speak:Function):void {
            var count:int = 0;
            for each (var icon:Object in icons) {
                if (!icon || !icon.data.unlocked || !icon.onClick) continue;
                icon.onClick(icon.data);
                count++;
            }
            speak(locale.format("medalSyncRequested", String(count)), true);
        }

        public function medalUnlocked(name:String):void {
            pendingMedals.push(name);
        }

        public function tick():void {
            if (macros.active) macros.tick(!search);
            rep.tick();
            world.tick(options.sound);
            // Speak after automatic focus changes, in the order the game awarded them.
            for (var i:int = 0; i < pendingMedals.length; i++)
                automaticSpeech(locale.format("medalUnlocked", pendingMedals[i]), i == 0);
            pendingMedals.length = 0;
            cancelledThisFrame = false;
        }

        public function get enteringText():Boolean { return editor != null || search != null; }
        public var textKey:Boolean;

        public function insertText(value:String):void {
            value = value.replace(/[\x00-\x1f\x7f-\x9f]/g, "");
            if (!value.length) return;
            if (editor) editor.insert(value);
            else if (search) search.edit(value);
        }

        // Return true to suppress repeats until release.
        public function handleKey(key:String, code:uint):Boolean {
            textKey = false;
            update();
            if (editor) {
                if (code == 8) editor.erase();
                else if (code == 13 || code == 27) {
                    if (code == 27) editor.cancel();
                    var value:String = editor.text.replace(/^\s+|\s+$/g, "");
                    editor = null;
                    if (labelTarget) {
                        var target:Object = labelTarget;
                        labelTarget = null;
                        if (code == 13 && value) scanner.saveLabel(target, value);
                        else speak(locale.text("labelCanceled") + ". " + target.base, true);
                        return true;
                    }
                    update(true);
                    announce();
                } else textKey = true;
                return true;
            }
            if (search) {
                var command:String = bindings.lookup(combatControls ? "combat.search" : "search", key, overlay.recovery);
                if (command) input(command, true, code);
                else if (code == 8) search.edit("");
                else textKey = true;
                return true;
            }
            var modal:Boolean = overlay.active || macros.active;
            var mode:String = dialogue.active && !world.treasureOpen ? "dialogues" : combat.menuOpen ? "menus" : combat.active ? "combat" :
                              world.active ? world.mode : index >= 0 ? "menus" : "global";
            var action:String = modal ? overlay.keyAction(key) : bindings.lookup(mode, key);
            if (!action && (key || rep.playingInstalled)) cancelPlayback();
            if (!modal && dialogue.active && world.treasureOpen && !action)
                action = bindings.lookup("dialogues", key);
            // Advance can share the default Activate key even on read-only rewards.
            if (!modal && (world.treasureOpen || page == "combat.victory") && key && bindings.binding("dialogue.advance") == key &&
                (!action || action == "ui.activate" || (action != "search.start" && actions().indexOf(action) < 0)))
                action = "dialogue.advance";
            if (action == "search.start") {
                input(action, true, code);
                return true;
            }
            if (action && (!modal || Buffers.ACTIONS.indexOf(action) >= 0 ||
                           (macros.active ? macros.actions() : overlay.actions()).indexOf(action) >= 0))
                input(action, true, code);
            return (action && action.indexOf("rep.") == 0) || editor != null || modal || mode == "dialogues" || combat.active || page == "combat.victory" || world.handlesRepeat(action) || action == KeyBindings.OPEN ||
                   action == "overworld.macros" || action == "overworld.mapName" || action == "overworld.interact" ||
                   (world.active && world.mode != "overworld");
        }

        public function input(action:String, keyboard:Boolean = false, code:uint = 0):Object {
            update(!search);
            var playbackControl:Boolean = action.indexOf("rep.") == 0;
            if (rep.playingInstalled || !playbackControl) {
                cancelPlayback();
                if (playbackControl) return keyboard ? null : inspect();
            }
            if (editor) throw new Error("Use keyboard input while editing text");
            combat.events.queued = false;
            var destination:int = -1;
            var inCombat:Boolean = combatControls;
            if (search && action != KeyBindings.OPEN) {
                var commands:Array = inCombat ? Combat.SEARCH_ACTIONS : MenuSearch.ACTIONS;
                if (commands.indexOf(action) < 0)
                    throw new Error("Available actions: " + commands.join(", "));
                if (inCombat) action = action.substr(7);
                if (action != "search.finish" && action != "search.cancel") {
                    search.navigate(action);
                    return keyboard ? null : inspect();
                }
                if (action == "search.finish") destination = search.selected;
                search = null;
                if (inCombat) {
                    combat.focus(destination);
                    return keyboard ? null : inspect();
                }
                // Read the original focus on cancellation or when nothing matched.
                action = "ui.read";
            } else if (action == (inCombat ? "combat.search.start" : "search.start")) {
                var view:Object = currentView();
                if (inCombat ? view.actions.indexOf(action) >= 0 : searchable(view)) {
                    search = new MenuSearch(view.items, locale, speak);
                    speak(locale.text("search.prompt"), true);
                } else if (!keyboard) throw new Error("Search unavailable");
                return keyboard ? null : inspect();
            } else if (action == KeyBindings.OPEN) search = null;
            if (Buffers.ACTIONS.indexOf(action) >= 0) {
                buffers.input(action);
                return keyboard ? null : inspect();
            }
            if (macros.active) {
                if (action != KeyBindings.OPEN) {
                    macros.input(action, destination);
                    return keyboard ? null : inspect();
                }
                macros.close();
            }
            if (overlay.active || action == KeyBindings.OPEN) {
                buffers.clear();
                var depth:int = overlay.depth;
                var focus:int = overlay.focus;
                overlay.input(action, destination);
                if (depth != overlay.depth) sounds.play(overlay.depth > depth ? "menuOpen" : "menuClose");
                else if (focus != overlay.focus) sounds.play("selection");
                if (!overlay.active) update(true, true);
                return keyboard ? null : inspect();
            }
            var available:Array = actions();
            if (available.indexOf(action) < 0) {
                if (keyboard) return null;
                throw new Error("Available actions: " + available.join(", "));
            }
            if (dialogue.active && (action == "dialogue.repeat" || action == "dialogue.advance" ||
                                    action == "ui.back" || action == "ui.activate")) {
                if (action == "dialogue.repeat") speak(dialogue.line, true);
                else dialogue.advance();
                update();
                return keyboard ? null : inspect();
            }
            if (world.active) {
                if (playbackControl) {
                    world.release();
                    rep.input(action);
                    return keyboard ? null : inspect();
                }
                if (action == "overworld.macros") {
                    world.release();
                    buffers.clear();
                    macros.open();
                    return keyboard ? null : inspect();
                }
                if (action.indexOf("labels.") == 0) {
                    world.release();
                    var target:Object = scanner.labelTarget(action);
                    if (target) {
                        if (action.indexOf("labels.reset") == 0) scanner.saveLabel(target, null);
                        else {
                            labelTarget = target;
                            editor = new TextEditor(new TextField(), locale, speak);
                            editor.start(target.base + ". ");
                        }
                    }
                } else world.input(action, options.sound, code, destination);
                update();
                return keyboard ? null : inspect();
            }
            if (combat.active) {
                combat.input(action, destination);
                update();
                return keyboard ? null : inspect();
            }
            if (action == "dialogue.advance") action = "ui.back";
            var n:int = list.items.length;
            var old:int = index;
            var id:String = action == "ui.back" ? list.back : list.items[index].id;
            var previous:String = list.screen;
            var item:Object = list.items[index];
            if (item.role == "slider" && action in VOLUME_DELTAS) {
                volume(id, VOLUME_DELTAS[action]);
            } else if (action == "ui.activate" || action == "ui.back") {
                if (previous == "medals" && id == "syncAll") {
                    syncMedals(panel.icons, locale, speak);
                    return {activated:id, screen:previous};
                } else if (action == "ui.activate" && item.role == "editable") {
                    editor = new TextEditor(list.targets[id], locale, speak);
                    editor.start();
                    return keyboard ? null : inspect();
                } else if (picker) {
                    if (action == "ui.activate" && id != list.selected) click(list.targets[id]);
                    picker = null;
                } else if (list.pickers[id]) {
                    picker = id;
                } else if (list.targets[id]) {
                    if (previous == "continue" && id.indexOf("slot.") == 0) {
                        loadingSave = true;
                        speak(locale.text("loadingSave"), true);
                    }
                    click(list.targets[id]);
                    // The native Cheats button replaces Options. Back closes both.
                    if (previous == "overworld.options.cheats" && id == list.back)
                        panel.openOptionsMenu();
                }
                update(true);
                if (action == "ui.activate" && index >= 0 && previous == list.screen && list.items[index].id == id) {
                    if (item.role == "checkbox") speak(list.items[index].value, true);
                    else if (!list.targets[id]) announce();
                }
                return {activated:id, screen:previous};
            } else {
                index = move(action, index, n, destination);
                if (old != index) updateHelp();
                if (old != index) sounds.play("selection");
                if (old != index || shouldRead(action, n)) announce();
            }
            return keyboard ? null : inspect();
        }

        public static function click(target:DisplayObject):void {
            target.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_DOWN, true, false, 0, 0, null, false, false, false, true));
            if (target.stage) target.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_UP, true));
            if (target.stage) target.dispatchEvent(new MouseEvent(MouseEvent.CLICK, true));
        }
    }
}
