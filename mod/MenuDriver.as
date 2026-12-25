package {
    import flash.display.*;
    import flash.events.MouseEvent;
    import flash.system.ApplicationDomain;
    import flash.utils.getQualifiedClassName;

    public class MenuDriver {
        private var game:MovieClip;
        private var domain:ApplicationDomain;
        private var speak:Function;
        private var options:Object;
        private var locale:Localization;
        private var bindings:KeyBindings;
        private var overlay:ModMenu;
        public var sounds:InterfaceSounds;
        private var dialogue:Dialogue;
        public var cursor:MapCursor;
        public var scanner:MapScanner;
        private var world:Overworld;
        private var buffers:Buffers;
        private var panel:MovieClip;
        private var page:String;
        private var picker:String;
        private var parentFocus:String;
        private var list:MainMenuItems;
        private var index:int = -1;
        private static const TITLE_BUTTONS:Object = {
            "continue":"b2", custom:"b7", options:"b3", medals:"b4", credits:"b5"
        };

        public function MenuDriver(root:MovieClip, gameDomain:ApplicationDomain, announce:Function, config:ModConfig, footsteps:Footsteps) {
            game = root;
            domain = gameDomain;
            speak = announce;
            options = domain.getDefinition("Options");
            sounds = new InterfaceSounds(options);
            locale = new Localization(options, domain.getDefinition("text.SetStrings"));
            bindings = new KeyBindings(config);
            overlay = new ModMenu(locale, bindings, speak, config);
            dialogue = new Dialogue(domain, locale, speak);
            cursor = new MapCursor(domain, locale, speak, config, footsteps);
            scanner = new MapScanner(domain, locale, speak, config, cursor);
            buffers = new Buffers(locale, speak);
            world = new Overworld(locale, speak, footsteps, cursor, scanner, domain, sounds, buffers);
        }

        // Check the topmost panel each frame. Build potentially large lists only
        // on transitions and on demand, including after a mouse interaction.
        public function update(refresh:Boolean = false, restore:Boolean = false):void {
            var languageChanged:Boolean = locale.selectLanguage(options.language);
            if (overlay.active) {
                world.release();
                if (languageChanged) overlay.refresh();
                return;
            }
            var current:MovieClip;
            var textbox:MovieClip;
            var hud:MovieClip;
            var screen:String = "other";
            for (var i:int = game.numChildren - 1; i >= 0; i--) {
                var clip:MovieClip = game.getChildAt(i) as MovieClip;
                if (!clip || !clip.visible || !clip.alpha) continue;
                var type:String = getQualifiedClassName(clip);
                if (clip.name == "preloader") screen = "language";
                else if (type == "IntroMovie") screen = "intro";
                else if (type == "MainMenu") screen = clip.currentMenu;
                else if (type == "MapMenu") {
                    if (clip.textbox && clip.textbox.visible) textbox = clip.textbox;
                    else if (clip.optionsMenu && clip.optionsMenu.visible) {
                        current = clip;
                        screen = "overworld.options";
                    }
                    else hud = clip;
                    break;
                } else continue;
                current = clip;
                break;
            }
            // Baseline the first frame silently when reloading an existing screen.
            if (list && dialogue.active != Boolean(textbox))
                sounds.play(textbox ? "dialogueBegin" : "dialogueEnd");
            dialogue.update(textbox, restore || languageChanged);
            world.update(hud, restore || languageChanged);
            sounds.updateMap(screen == "overworld.options" ? current : hud);
            var changed:Boolean = current != panel || screen != page;
            var openingOptions:Boolean = changed && screen == "overworld.options";
            if (!languageChanged && !changed && !refresh && (index >= 0 || !current) &&
                (!list.dialog || list.dialog.visible == (list.screen == "delete"))) return;
            var oldId:String = index < 0 ? null : list.items[index].id;
            var next:MainMenuItems = new MainMenuItems(locale);
            next.build(current, screen);
            if (changed || !next.pickers[picker]) picker = null;
            if (picker) next = next.pickers[picker];
            // Only keep the parent's focus while its picker or confirmation is open.
            var wanted:String = oldId;
            if (changed) {
                parentFocus = null;
                wanted = screen == "title" ? TITLE_BUTTONS[current.previousMenu] : null;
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
                } else if (screen != page && current && screen != "intro" && screen != "overworld.options") {
                    sounds.play(screen == "title" && panel == current ? "menuClose" : "menuOpen");
                }
            }
            panel = current;
            page = screen;
            list = next;
            index = list.items.length ? 0 : -1;
            for (i = 0; i < list.items.length; i++) {
                if (list.items[i].id == wanted) index = i;
            }
            if (index >= 0 && (restore || languageChanged || changed || oldId != list.items[index].id)) {
                if (openingOptions) announceItem(locale, speak, list.items, index, locale.pageName(screen) + ", ");
                else announce();
            }
        }

        private function announce():void {
            announceItem(locale, speak, list.items, index);
        }

        public static function announceItem(locale:Localization, speak:Function, items:Array, index:int, prefix:String = ""):void {
            var item:Object = items[index];
            if (item.role == "binding") {
                speak(prefix + locale.format("binding", item.label, item.value) + ", " + locale.position(index, items.length), true);
                return;
            }
            var text:String = item.label;
            var hasRole:Boolean = item.role != "text" && item.role != "choice";
            if (hasRole) text += " " + locale.text(item.role);
            if (item.disabled) text += " " + locale.text("disabled");
            if (item.value) text += " " + item.value;
            var separator:String = hasRole && !item.value ? " " : ", ";
            speak(prefix + text + separator + locale.position(index, items.length), true);
        }

        private function actions():Array {
            if (dialogue.active) return ["mod.open", "dialogue.advance", "dialogue.repeat"];
            if (world.active) return world.actions();
            if (index < 0) return ["mod.open"];
            var result:Array = ["mod.open", "ui.next", "ui.previous", "ui.first", "ui.last", "ui.read", "ui.activate"];
            if (list.back) result.push("ui.back");
            result.push("ui.up", "ui.down");
            if (list.items[index].role == "slider")
                result.push("ui.left", "ui.right", "ui.fineLeft", "ui.fineRight");
            return result;
        }

        public function inspect():Object {
            var view:Object = currentView();
            if (view.screen != "mod.capture" && view.screen != "mod.confirm")
                view.actions = view.actions.concat(Buffers.ACTIONS);
            return view;
        }

        private function currentView():Object {
            update(true);
            if (overlay.active) return overlay.inspect();
            if (world.active) return world.inspect();
            if (dialogue.active) return {screen:"dialogue", focused:0, actions:actions(),
                items:[{id:"dialogue", role:"text", label:dialogue.line, value:""}]};
            return {screen:list.screen, items:list.items, focused:index, actions:actions()};
        }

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
            return action == "ui.read" || (count <= 1 && (action == "ui.up" || action == "ui.down"));
        }

        public static function move(action:String, index:int, count:int):int {
            if (action == "ui.first") return 0;
            if (action == "ui.last") return count - 1;
            if ((action == "ui.next" || action == "ui.down") && index < count - 1) return index + 1;
            if ((action == "ui.previous" || action == "ui.up") && index > 0) return index - 1;
            return index;
        }

        public function release(code:uint = 0):void { world.release(code); }
        public function tick():void { world.tick(options.sound); }

        // Return true to suppress repeats until release.
        public function handleKey(key:String, code:uint):Boolean {
            update();
            var modal:Boolean = overlay.active;
            var mode:String = dialogue.active ? "dialogues" : world.active ? world.mode : index >= 0 ? "menus" : "global";
            var action:String = modal ? overlay.keyAction(key) : bindings.lookup(mode, key);
            if (action && (!modal || Buffers.ACTIONS.indexOf(action) >= 0 || overlay.actions().indexOf(action) >= 0)) input(action, true, code);
            return modal || mode == "dialogues" || world.handlesRepeat(action) || action == KeyBindings.OPEN ||
                   action == "overworld.mapName" || action == "overworld.interact" ||
                   (world.active && world.mode == "menus");
        }

        public function input(action:String, keyboard:Boolean = false, code:uint = 0):Object {
            update(true);
            if (Buffers.ACTIONS.indexOf(action) >= 0) {
                buffers.input(action);
                return keyboard ? null : inspect();
            }
            if (overlay.active || action == KeyBindings.OPEN) {
                buffers.clear();
                var depth:int = overlay.depth;
                var focus:int = overlay.focus;
                overlay.input(action);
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
            if (world.active) {
                world.input(action, options.sound, code);
                update();
                return keyboard ? null : inspect();
            }
            if (dialogue.active) {
                if (action == "dialogue.repeat") speak(dialogue.line, true);
                else dialogue.advance();
                update();
                return keyboard ? null : inspect();
            }
            var n:int = list.items.length;
            var old:int = index;
            var id:String = action == "ui.back" ? list.back : list.items[index].id;
            var previous:String = list.screen;
            var item:Object = list.items[index];
            if (item.role == "slider" && action != "ui.back" &&
                (action == "ui.activate" || action == "ui.left" || action == "ui.right" ||
                 action == "ui.fineLeft" || action == "ui.fineRight")) {
                var deltas:Object = {"ui.left":-5, "ui.right":5, "ui.fineLeft":-1, "ui.fineRight":1, "ui.activate":0};
                volume(id, deltas[action]);
            } else if (action == "ui.activate" || action == "ui.back") {
                if (picker) {
                    if (action == "ui.activate" && id != list.selected) click(list.targets[id]);
                    picker = null;
                } else if (list.pickers[id]) {
                    picker = id;
                } else if (list.targets[id]) {
                    click(list.targets[id]);
                }
                update(true);
                if (action == "ui.activate" && index >= 0 && previous == list.screen && list.items[index].id == id) {
                    if (item.role == "checkbox") speak(list.items[index].value, true);
                    else if (!list.targets[id]) announce();
                }
                return {activated:id, screen:previous};
            } else {
                index = move(action, index, n);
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
