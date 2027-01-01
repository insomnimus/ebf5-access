package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;

    public class SkillsPage {
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var selector:CharacterSelector;
        private var details:SkillDetails;
        private var gui:Object;
        private var strings:Object;
        private var spells:Object;
        private var empty:Object;
        private var player:Object;
        private var icons:Array;
        private var groups:Array;
        private var slots:Array;
        private var group:int;
        private var selected:Object;
        private var picker:Object;
        private var entries:Array;
        private var rows:Array;
        private var index:int;
        private var character:int;
        private var tab:int;
        private var names:Array;
        private var detailPositions:Array;
        private var purchased:Object;
        private var help:Object;

        public function SkillsPage(domain:ApplicationDomain, language:Localization, announce:Function,
                                   cues:InterfaceSounds, reader:ItemBuffers) {
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            selector = new CharacterSelector(domain);
            details = new SkillDetails(domain, language, reader.equipment);
            gui = domain.getDefinition("GUI");
            strings = domain.getDefinition("text.SetStrings");
            spells = domain.getDefinition("Spells");
            empty = domain.getDefinition("Equips").empty;
        }

        public function update(state:GameState, restore:Boolean):void {
            var next:MovieClip = state ? state.hud : null;
            if (!next) {
                if (hud) buffers.clear();
                hud = null;
                player = selected = picker = purchased = null;
                icons = groups = rows = entries = null;
                help = null;
                character = 0;
                return;
            }
            var who:Object = state.mapPath != "skills" ? next.prevPlayer : null;
            var skill:Object = who && state.skillDetail ? next.skillsMenu.display1.data : null;
            var list:Object = state.skillPicker;
            var upgraded:Boolean = purchased != null && skill == purchased && who == player;
            purchased = null;
            var changed:Boolean = upgraded || next != hud || who != player || skill != selected || list != picker || icons != gui.activeIcons;
            if (!changed && !restore) return;
            var opening:Boolean = !hud;
            hud = next;
            icons = gui.activeIcons;
            if (who != player || opening) {
                slots = [];
                group = 1;
            }
            player = who;
            picker = list;
            selected = skill;
            entries = names = null;
            var previousTab:int = tab;
            tab = 0;
            if (!player) {
                rows = selector.choices();
                index = Math.min(character, rows.length - 1);
                focus(opening ? locale.pageName("overworld.skills") + ", " : "");
                return;
            }
            var menu:Object = strings.getMenusFile();
            if (selected) {
                // display1 retains the current form even when selectedSkill is the upgrade.
                group = (selected.limit ? 3 : 1) + int(selected.animation.length > 1);
                slots[group] = hud.skillPosition;
                names = [];
                if (selected.level) names.push(locale.text("currentLevel"));
                if (details.nextSpell(selected)) names.push(locale.text("nextLevel"));
                if (changed) detailPositions = [0, upgraded ? 1 : 0, 0];
                show(changed ? 1 : previousTab, upgraded);
            } else if (picker) {
                group = picker == hud.skillEquip1 ? 2 : 4;
                slots[group] = hud.skillPosition;
                entries = [];
                for each (var candidate:Object in icons)
                    if (candidate && candidate.parent == picker) entries.push(candidate);
                if (changed) index = 0;
                skillRows();
                focus();
            } else {
                groups = [];
                names = [];
                // Native slot numbers restart at zero for each createIconMatrix call.
                for each (var icon:Object in icons) {
                    if (!icon || icon.parent != hud.skillsMenu) continue;
                    if (icon.param2 == 0) {
                        groups.push([]);
                        names.push(menu["skills" + (groups.length + 1)].replace(/[\s:ï¼š]+$/g, ""));
                    }
                    groups[groups.length - 1].push(icon);
                }
                show(group);
            }
        }

        private function show(number:int, upgraded:Boolean = false):void {
            if (number < 1 || number > names.length) return;
            if (tab && tab != number) sounds.play("tabChange");
            tab = number;
            if (selected) {
                detailRows();
                index = Math.min(detailPositions[tab], rows.length - 1);
            } else {
                group = tab;
                entries = groups[group - 1];
                skillRows();
                // Keep focus on the native slot even when learning changes its sorted position.
                index = 0;
                for (var i:int = 0; i < entries.length; i++)
                    if (entries[i].param2 === slots[group]) index = i;
            }
            var prefix:String = Tabs.label(locale, names[tab - 1], tab, names.length) + ", ";
            if (upgraded) prefix += rows[0].label + ", ";
            focus(prefix);
        }

        private function skillOrder(a:Object, b:Object):Number {
            var learnedA:Boolean = a.data != empty && a.data.level > 0;
            var learnedB:Boolean = b.data != empty && b.data.level > 0;
            if (learnedA != learnedB) return learnedA ? -1 : 1;
            return a.y == b.y ? a.x - b.x : a.y - b.y;
        }

        private function skillRows():void {
            entries.sort(skillOrder);
            rows = [];
            for each (var icon:Object in entries) {
                var skill:Object = icon.data;
                var label:String = skill == empty ? strings.getMenusFile().save8 : details.summary(details.preview(skill, player));
                var owner:int = picker ? spells.inUseBy(skill) : 8;
                if (owner != 8) label += ", " + strings.getPlayerName(owner - 2);
                rows.push({id:skill == empty ? "slot" + icon.param2 : skill.SID, label:label,
                           role:"choice", value:"", disabled:Boolean(picker && icon.disabled)});
            }
        }

        private function detailRows():void {
            var menu:Object = strings.getMenusFile();
            var current:Object = details.preview(selected, player);
            var next:Object = details.nextSpell(selected);
            var upcoming:Boolean = !selected.level || tab == 2;
            var info:Object = upcoming ? details.preview(selected, player, true) : current;
            var tips:Array = [];
            var lines:Array = details.lines(info, upcoming && selected.level ? current : null, tips);
            rows = [{id:"name", role:"text", label:lines[0], value:""}];
            help = {name:tips[0]};
            var ap:String = gui.formatNumber(player.AP) + " " + menu.AP;
            if (next) {
                var cost:int = next.AP[next.level];
                var allowed:Boolean = spells.canLearnSkill(player, next, false);
                var label:String = locale.format(selected.level ? "upgradeAP" : "learnAP", gui.formatNumber(cost) + " " + menu.AP, ap);
                rows.push({id:selected.level ? "upgrade" : "learn", role:"button", label:label, value:"",
                           disabled:!allowed || cost > player.AP});
                if (!allowed) rows.push({id:"locked", role:"text", label:selected.level ? menu.skills14 : menu.skills9, value:""});
            } else rows.push({id:"max", role:"text", label:locale.text("skillMax"), value:ap});
            for (var i:int = 1; i < lines.length; i++) {
                var id:String = "detail" + (i - 1);
                rows.push({id:id, role:"text", label:lines[i], value:""});
                if (tips[i]) help[id] = tips[i];
            }
            if (selected.animation.length > 1)
                rows.push({id:"remove", role:"button", label:menu.remove, value:""});
        }

        private function focus(prefix:String = ""):void {
            buffers.clear();
            if (!rows.length) {
                speak(prefix + strings.getMenusFile().save8, true);
                return;
            }
            if (entries && entries[index].data != empty) details.addBuffers(buffers, entries[index].data, player);
            if (selected && help[rows[index].id]) buffers.add(locale.text("details"), help[rows[index].id]);
            MenuDriver.announceItem(locale, speak, rows, index, prefix);
        }

        public function actions():Array {
            var result:Array = ["mod.open","ui.back","ui.read"];
            if (rows.length) result.push("ui.up","ui.down","ui.first","ui.last","ui.previous","ui.next","ui.activate");
            if (names) result = result.concat(Tabs.ACTIONS.slice(0, names.length + 2));
            return result;
        }

        public function inspect():Object {
            var suffix:String = selected ? ".details" : picker ? ".choices" : player ? ".list" : "";
            return {screen:"overworld.skills" + suffix, tab:tab, tabName:names ? names[tab - 1] : "",
                    items:rows, focused:rows.length ? index : -1, actions:actions()};
        }

        private function activate():void {
            var row:Object = rows[index];
            if (row.disabled) MenuDriver.announceItem(locale, speak, rows, index);
            else if (!player) hud.selectPlayer(row.number);
            else if (entries) MenuDriver.click(entries[index]);
            else if (row.id == "learn" || row.id == "upgrade") {
                // The native purchase returns to the list and may promote the skill to a new spell.
                var spell:Object = hud.selectedSkill;
                var level:int = spell.level;
                hud.learnSkill();
                if (spell.level > level) {
                    // selectSkill reads the slot from temp, normally set by the icon click.
                    spell.temp = slots[group];
                    hud.selectSkill(spell);
                    purchased = spell;
                }
            }
            else if (row.id == "remove") hud.forgetSkill();
            else MenuDriver.announceItem(locale, speak, rows, index);
        }

        public function input(action:String, destination:int = -1):void {
            if (action == "ui.back") {
                if (picker) hud.cancelSkillEquipSelection();
                else if (selected) hud.showSkills();
                else hud.closeMenus();
            } else if (action == "ui.activate") activate();
            else if (Tabs.ACTIONS.indexOf(action) >= 0) {
                var to:int = Tabs.destination(action, tab, names.length);
                if (to != tab) show(to);
            } else if (!rows.length) focus();
            else {
                var old:int = index;
                index = MenuDriver.move(action, index, rows.length, destination);
                if (old != index) {
                    if (!player) character = index;
                    else if (selected) detailPositions[tab] = index;
                    else if (!picker) slots[group] = entries[index].param2;
                    sounds.play("selection");
                    focus();
                } else if (MenuDriver.shouldRead(action, rows.length)) MenuDriver.announceItem(locale, speak, rows, index);
            }
        }
    }
}
