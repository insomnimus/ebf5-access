package {
    import flash.display.MovieClip;
    import flash.system.ApplicationDomain;
    import flash.utils.getQualifiedClassName;

    public class InfoPage {
        private static const PANELS:Array = ["", "questsMenu", "bestiaryMenu", "medalsMenu", "gamestatsMenu", "cardMenu"];
        private var hud:MovieClip;
        private var locale:Localization;
        private var speak:Function;
        private var sounds:InterfaceSounds;
        private var buffers:ItemBuffers;
        private var details:CombatDetails;
        private var domain:ApplicationDomain;
        private var strings:Object;
        private var gui:Object;
        private var summons:Object;
        private var summonType:Class;
        private var foes:Object;
        private var positions:Array = [];
        private var tab:int;
        private var rows:Array;
        private var data:Array;
        private var icons:Array;
        private var index:int;
        private var summary:String;
        private var confirm:Boolean;
        private var preview:Boolean;
        private var foeIndex:int;
        private var page:int;
        private var entries:Array;
        private var labels:WorldLabels;

        public function InfoPage(game:ApplicationDomain, language:Localization, announce:Function,
                                 cues:InterfaceSounds, reader:ItemBuffers, registry:WorldLabels) {
            labels = registry;
            domain = game;
            locale = language;
            speak = announce;
            sounds = cues;
            buffers = reader;
            details = new CombatDetails(domain, locale, buffers);
            strings = domain.getDefinition("text.SetStrings");
            gui = domain.getDefinition("GUI");
            summons = domain.getDefinition("Summons");
            summonType = domain.getDefinition("Summon") as Class;
            foes = domain.getDefinition("Foes");
        }

        public function update(state:GameState, restore:Boolean):void {
            if (!state) {
                if (hud) buffers.clear();
                hud = null;
                rows = data = icons = entries = null;
                tab = 0;
                confirm = preview = false;
                positions = [];
                return;
            }
            hud = state.hud;
            var number:int = 1;
            while (number < PANELS.length && !hud[PANELS[number]].visible) number++;
            var showing:Boolean = number == PANELS.length && hud.foestatsMenu.visible;
            if (showing) number = 2;
            else if (number == PANELS.length) {
                hud.selectItem(5);
                number = 1;
            }
            var deleting:Boolean = number == 3 && hud.medalsMenu.deleteMenu.visible;
            var mousePage:Boolean = number == 2 && tab == 2 && !showing && !preview && page != hud.bpage;
            if (!restore && number == tab && deleting == confirm && showing == preview &&
                (!showing || foeIndex == hud.foeIndex) && !mousePage && icons == gui.activeIcons) return;
            var changed:Boolean = number != tab;
            if (restore) entries = null;
            if (preview && !showing) hud.foestatsMenu.visible = false;
            if (changed && tab) sounds.play("tabChange");
            tab = number;
            confirm = deleting;
            preview = showing;
            rows = [];
            data = [];
            summary = "";
            index = int(positions[tab]);
            if (confirm) {
                var dialog:Object = hud.medalsMenu.deleteMenu;
                summary = locale.text("resetMedals");
                add("no", dialog.txt2.text, "", null, "button");
                add("yes", dialog.txt3.text, "", null, "button");
                index = 0;
                positions[3] = int.MAX_VALUE;
            } else if (tab == 1) quests();
            else if (tab == 2) bestiary(mousePage);
            else if (tab == 3) medals();
            else if (tab == 4) records();
            else cards();
            icons = gui.activeIcons;
            index = Math.min(index, rows.length - 1);
            focus(changed || restore || preview || confirm || !rows.length, mousePage);
        }

        private function add(id:String, label:String, value:String = "", object:Object = null, role:String = "text"):void {
            rows.push({id:id, label:label, value:value, role:role});
            data.push(object);
        }

        private function tabName():String {
            return strings.getMenusFile()["collect" + tab];
        }

        private function quests():void {
            var ready:Array = [];
            var active:Array = [];
            var completed:Array = [];
            for each (var npc:Object in domain.getDefinition("NPCs").questListForDisplay) {
                if (!npc.flag2) continue;
                if (!npc.flag) completed.push(npc);
                else if (npc.checkQuest(false)) ready.push(npc);
                else active.push(npc);
            }
            addQuests(ready, locale.text("questReady"));
            addQuests(active);
            addQuests(completed, locale.text("questDone"));
            summary = locale.format("activeQuests", String(ready.length + active.length)) + ", " + hud.questsMenu.txt2.text + " " + hud.questsMenu.txt3.text;
        }

        private function addQuests(group:Array, status:String = ""):void {
            for each (var npc:Object in group) {
                var names:Object = labels.quest(npc);
                var value:String = names.location + (status ? ", " + status : "");
                add(npc.nameID, names.name, value, npc);
            }
        }

        private function requirements(npc:Object):void {
            var lines:Array = [];
            if (npc.flag) for (var i:int = 0; i < npc.quest.length; i += 2) {
                var item:Object = npc.quest[i];
                var owned:int = item is summonType ? int(summons.OWNED_SUMMONS.indexOf(item) >= 0) : item.quantity;
                lines.push(item.name + " " + owned + "/" + npc.quest[i + 1]);
            }
            buffers.add(locale.text("requirements"), lines);
        }

        private function bestiary(mousePage:Boolean):void {
            var list:Array = domain.getDefinition("Main").hasPremium ? foes.FOES : foes.FOES_SANS_PREMIUM;
            var menu:Object = strings.getMenusFile();
            foeIndex = hud.foeIndex;
            page = hud.bpage;
            if (!entries) entries = scannedEntries(list);
            if (preview) {
                foeDetails();
                return;
            }
            for each (var entry:Object in entries) {
                if (mousePage && int(entry.slot / 50) + 1 == page) {
                    index = rows.length;
                    mousePage = false;
                }
                add(entry.id, entry.unit.fname, entry.value, entry);
            }
            summary = menu.bestiary1 + " " + foes.scannedFoes.length;
        }

        private function foeDetails():void {
            buffers.clear();
            index = 0;
            for (var i:int = 0; i < entries.length; i++) {
                var entry:Object = entries[i];
                if (entry.slot != foeIndex) continue;
                positions[2] = i;
                page = int(foeIndex / 50) + 1;
                summary = entry.unit.fname + ", " + entry.value;
                for each (var group:Object in details.bestiary(entry.unit)) {
                    for (var j:int = 0; j < group.lines.length; j++) {
                        var title:String = j == 0 ? group.title + " " : "";
                        add(group.id + "." + j, title + group.lines[j]);
                    }
                }
                break;
            }
            add("previous", strings.getMenusFile().previous, "", null, "button");
            add("next", strings.getMenusFile().next, "", null, "button");
            add("back", strings.getMenusFile().back, "", null, "button");
        }

        // Share the native page's foes and retain the other pages only while Info is open.
        private function scannedEntries(list:Array):Array {
            var result:Array = [];
            var visible:Array = [];
            for each (var icon:Object in gui.activeIcons)
                if (icon && icon.parent == hud.bestiaryMenu) visible[icon.param2] = icon.data;
            var level:int = domain.getDefinition("Players").getAverageLevel();
            var impossible:int = domain.getDefinition("Catching").UNCATCHABLE;
            var all:Boolean = domain.getDefinition("Debug").bestiary;
            for (var i:int = 0; i < list.length; i++) {
                var type:Class = list[i];
                if (!type || !(all || foes.isScanned2(type))) continue;
                var unit:Object = visible[i] || new type(level);
                var value:String = unit.catchRate == impossible ? locale.text("cannotCatch") :
                    foes.isCaught(unit) ? strings.getMenusFile().caught2 : locale.text("notCaught");
                result.push({id:getQualifiedClassName(type), unit:unit, slot:i, value:value});
            }
            return result;
        }

        private function medals():void {
            add("syncAll", locale.text("syncAll"), "", null, "button");
            for each (var icon:Object in MenuDriver.orderedMedals(gui.activeIcons, hud.medalsMenu)) {
                var medal:Object = icon.data;
                var value:String = locale.text(medal.unlocked ? "unlocked" : "locked");
                if (medal.aced) value += ", " + locale.text("aced");
                add(medal.SID, medal.name, value, icon);
            }
            summary = hud.medalsMenu.txt2.text + " " + hud.medalsMenu.txt3.text + "/" + (rows.length - 1);
            add("delete", hud.medalsMenu.txt4.text, "", null, "button");
        }

        private function records():void {
            var panel:Object = hud.gamestatsMenu;
            for each (var n:int in [7,8,9,10,11,12,1,2,3,4,5,6,13]) {
                var value:String = panel["t" + n].text;
                if (n == 7 && /^\d+:\d+$/.test(value)) {
                    var time:Array = value.split(":");
                    value = locale.format("playDuration", String(int(time[0])), String(int(time[1])));
                }
                add("record." + n, panel["txt" + n].text, value);
            }
        }

        private function cards():void {
            var panel:Object = hud.cardMenu;
            add("total", panel.txt2.text, panel.txt3.text + "/50");
            for each (var icon:Object in gui.activeIcons) {
                if (!icon || icon.parent != panel) continue;
                var card:Object = icon.data;
                add(card.SID, card.name, strings.getString("cards", "lvl" + card.power), card);
            }
        }

        private function cardDetails(card:Object):void {
            var panel:Object = hud.cardMenu;
            if (card) {
                buffers.addCard(card, true);
            } else {
                buffers.add(panel.txt2.text, [locale.text("goldDrop") + " " + panel.txt4.text,
                    locale.text("summonDamage") + " " + panel.txt5.text, locale.text("maxSP") + " " + panel.txt6.text,
                    locale.text("captureChance") + " " + panel.txt7.text, panel.txt1.text]);
            }
        }

        private function focus(header:Boolean = false, mousePage:Boolean = false):void {
            if (preview) {
                MenuDriver.announceItem(locale, speak, rows, index, header ? summary + ". " : "");
                return;
            }
            buffers.clear();
            if (!confirm && index >= 0) {
                positions[tab] = index;
                var obj:Object = data[index];
                if (tab == 1) requirements(obj);
                if (tab == 2) {
                    if (!mousePage) page = int(obj.slot / 50) + 1;
                    if (hud.bpage != page) hud.initBestiary(page);
                    icons = gui.activeIcons;
                    details.bestiary(obj.unit);
                }
                if (tab == 3 && obj) buffers.add(locale.text("details"), [obj.data.description || obj.data.desc]);
                if (tab == 5) cardDetails(obj);
            }
            if (!confirm && tab <= 3) buffers.add(tabName(), [hud[PANELS[tab]].txt1.text]);
            var prefix:String = "";
            if (confirm && header) prefix = summary + " ";
            else if (header) prefix = Tabs.label(locale, tabName(), tab, 5) + ". " + (summary ? summary + ". " : "");
            if (index < 0) speak(prefix, true);
            else MenuDriver.announceItem(locale, speak, rows, index, prefix);
        }

        private function showFoe(obj:Object):void {
            obj.unit.temp = obj.slot;
            hud.showFoe(obj.unit);
            foeIndex = obj.slot;
        }

        public function actions():Array {
            var a:Array = ["mod.open","ui.back","ui.read"];
            if (rows.length) a.push("ui.up","ui.down","ui.previous","ui.next","ui.first","ui.last","ui.activate");
            return confirm ? a : a.concat(Tabs.ACTIONS);
        }

        public function inspect():Object {
            return {screen:confirm ? "overworld.info.delete" : preview ? "overworld.info.foe" : "overworld.info",
                tab:tab, tabCount:5, tabName:tabName(), summary:summary, items:rows, focused:index, actions:actions()};
        }

        public function input(action:String, destination:int = -1):void {
            if (action == "ui.back") {
                if (confirm) hud.medalsMenu.deleteData(false);
                else if (preview) {
                    hud.foestatsMenu.visible = false;
                    hud.initBestiary(page);
                } else hud.closeMenus();
            } else if (!confirm && Tabs.ACTIONS.indexOf(action) >= 0) {
                var nextTab:int = Tabs.destination(action, tab, 5);
                if (preview) hud.foestatsMenu.visible = false;
                if (nextTab != tab || preview) hud.selectItem(nextTab + 4);
                else focus(true);
            } else if (!rows.length) focus(true);
            else if (action == "ui.activate") {
                var obj:Object = data[index];
                if (confirm) hud.medalsMenu.deleteData(index == 1);
                else if (tab == 1) hud.npcSound(obj);
                else if (preview) {
                    if (rows[index].id == "previous") hud.prevFoe();
                    else if (rows[index].id == "next") hud.nextFoe();
                    else if (rows[index].id == "back") input("ui.back");
                    else focus();
                } else if (tab == 2) showFoe(obj);
                else if (tab == 3 && rows[index].id == "syncAll") MenuDriver.syncMedals(data, locale, speak);
                else if (tab == 3 && rows[index].id == "delete") hud.medalsMenu.selectDelete();
                else if (tab == 3 && obj.data.unlocked && obj.onClick) obj.onClick(obj.data);
                else if (tab == 5 && obj) {
                    hud.showCard(obj);
                    speak(strings.getString("cards", obj.effect + obj.power), true);
                } else focus();
            } else {
                var next:int = MenuDriver.move(action, index, rows.length, destination);
                if (next != index) {
                    index = next;
                    sounds.play("selection");
                    focus();
                } else if (MenuDriver.shouldRead(action, rows.length)) focus(confirm);
            }
        }
    }
}
