package {
    import flash.system.ApplicationDomain;

    public class EquipmentDetails {
        private var locale:Localization;
        private var empty:Object;
        private var strings:Object;
        public var stats:Array;
        private var elements:Array;
        private var status:Object;
        private var equip:Object;

        // StatusIcon indexes STATUS_INFO in a different order from Status.LIST.
        internal static const STATUS_ORDER:Array = [
            "defend","charge","regenerate","autorevive","bless","berserk","morale","brave",
            "doom","stagger","poison","virus","burn","scorched","chill","freeze","wet","dry",
            "light","heavy","shrouded","curse","weak","tired","stun","syphon","dispel","haste",
            "loved","target","goodluck","badluck","confused","hungry","stuffed","invisible","enchanted"
        ];
        private static const RESISTED:Object = {
            burn:["burn","scorched"], stun:["stun"], freeze:["chill","freeze"], poison:["poison","virus"],
            syphon:["syphon"], curse:["curse","badluck"], stagger:["stagger","confused"], wet:["wet","dry"],
            weight:["heavy","light"], weak:["weak","tired"], dispel:["dispel"], death:["doom"]
        };

        public function EquipmentDetails(domain:ApplicationDomain, language:Localization) {
            locale = language;
            empty = domain.getDefinition("Equips").empty;
            strings = domain.getDefinition("text.SetStrings");
            stats = domain.getDefinition("Stats").STATS;
            elements = domain.getDefinition("Element").ELEMENTS;
            equip = domain.getDefinition("Equip");
            status = domain.getDefinition("Status");
        }

        public function level(item:Object):String {
            return strings.getMenusFile().level + " " + item.level;
        }

        public function statName(stat:String):String {
            return stat == "HP" ? strings.getMenusFile().HP : strings.getStatString(stat);
        }

        public function details(item:Object):Array {
            if (item == empty) return [strings.getMenusFile().save8];
            var lines:Array = item.description.split(/\r?\n/);
            lines.unshift(item.name + ", " + strings.getMenusFile()[item.type]);
            lines.push(level(item));
            for each (var attribute:Object in attributes(item, false, true)) lines.push(attribute.label);
            return lines;
        }

        public function statusName(key:String):String {
            // These timed battle effects have icons but no normal status counter.
            if (key == "delete1") return status.descriptions[37][0];
            if (key == "stoned") return status.descriptions[39][0];
            var index:int = STATUS_ORDER.indexOf(key);
            return index < 0 ? locale.text(key) : status.descriptions[index][0];
        }

        private function statusHelp(key:String):String {
            var index:int = STATUS_ORDER.indexOf(key);
            if (index < 0) return "";
            var info:Array = status.descriptions[index];
            return info[0] + ". " + info[1];
        }

        // Forge has no explanatory hover text. Use the game's battle tips and library books.
        public function attributeHelp(attribute:Object):Array {
            if (attribute.effect) return [statusHelp(attribute.effect)];
            if (attribute.stat == "HP") return [strings.getStatString("HP")];
            if (attribute.stat == "accuracy" || attribute.stat == "evade")
                return strings.getBattles("miscSkills", 21)[0].split(/\r?\n/);
            var books:Object = strings.getDialogueFile();
            if (attribute.stat) return [books.library15[0]];
            if (attribute.element || elements.indexOf(attribute.resistance) >= 0) return [books.library14[0]];
            if (attribute.buff || stats.indexOf(attribute.resistance) >= 0) return [books.library20[0]];
            var lines:Array = [];
            for each (var key:String in RESISTED[attribute.resistance]) lines.push(statusHelp(key));
            lines.push(books.library25[0]);
            return lines;
        }

        public function specialHelp(item:Object, first:int, end:int):Array {
            var lines:Array = [];
            for (var i:int = first; i < end; i++) {
                var special:Array = item.specials[i];
                if (!special) continue;
                var type:Number = special[0];
                var target:Object = special[1];
                lines.push(strings.getSpecialDesc(item, i));
                if (type == equip.STATUS || type == equip.DEFEND_STATUS) lines.push(statusHelp(String(target)));
                else if (type == equip.CAST || type == equip.COUNTER || type == equip.SUMMON) {
                    if (target && target.description) lines.push(target.description);
                } else if (type == equip.BOOST) lines.push(strings.getDialogueFile().library27[0]);
                else if (type == equip.BOOST_STATUS || type == equip.IGNORE_BUFFS)
                    lines.push(strings.getDialogueFile().library24[0]);
            }
            return lines;
        }

        private function amount(value:Number, next:Number, unit:String = "%"):String {
            var delta:Number = next - value;
            return next + unit + (delta ? " (" + (delta > 0 ? "+" : "") + delta + unit + ")" : "");
        }

        // Match Equip.getStat's fallback for effects with one value at all levels.
        private function effectValue(item:Object, key:String, compare:Boolean, unit:String = "%"):String {
            var current:Number = item.getStat(key);
            var values:Array = item[key];
            var next:Number = compare && values ? values[values.length > item.level ? item.level : 0] : current;
            return amount(current, next, unit);
        }

        public function attributes(item:Object, compare:Boolean, buffer:Boolean = false):Array {
            var lines:Array = [];
            for each (var stat:String in stats) {
                var value:Number = item.getStat(stat);
                var next:Number = compare ? item["get" + item.cap(stat)](true) : value;
                if (value || next) lines.push({stat:stat, label:statName(stat) + " " +
                    (buffer && value > 0 ? "+" : "") + amount(value, next)});
            }
            if (item.elementDegree && elements.indexOf(item.element) >= 0)
                lines.push({element:item.element, label:strings.getElementString(item.element) + " " + item.elementDegree + "%"});
            var menu:Object = strings.getMenusFile();
            var effect:int = STATUS_ORDER.indexOf(item.statusEffect);
            if (effect >= 0 && item.statusDegree)
                lines.push({effect:item.statusEffect, label:menu.status + " " + status.descriptions[effect][0] + (buffer ? " +" : " ") +
                           effectValue(item, "statusDegree", compare, "") + ", " + effectValue(item, "statusChance", compare)});
            if (stats.indexOf(item.buffEffect) >= 0 && item.buffDegree)
                lines.push({buff:item.buffEffect, label:menu.buff + " " + statName(item.buffEffect) + " " +
                           effectValue(item, "buffDegree", compare) + ", " + effectValue(item, "buffChance", compare)});
            for each (var row:Object in resistanceRows(item.getResistance(), compare ? item.getResistance(1) : null)) {
                lines.push({resistance:row.key, label:resistanceLabel(row.key, amount(row.before, row.after))});
            }
            return lines;
        }

        public function resistanceChanges(current:Object, candidate:Object):Array {
            var lines:Array = [];
            var before:Array = current == empty ? [] : current.getResistance();
            for each (var row:Object in resistanceRows(before, candidate.getResistance())) {
                var delta:int = row.after - row.before;
                if (delta) lines.push(resistanceLabel(row.key, (delta > 0 ? "+" : "") + delta + "%"));
            }
            return lines;
        }

        private function resistanceLabel(key:String, value:String):String {
            var label:String;
            if (elements.indexOf(key) >= 0) label = strings.getElementString(key);
            else if (stats.indexOf(key) >= 0) label = statName(key);
            else label = status.resistanceNames[StatsPage.STATUS_KEYS.indexOf(key)];
            return locale.format("equipResist", label, value);
        }

        // getResistance omits zeroes. Match by key across items and forge levels.
        private function resistanceRows(before:Array, after:Array):Array {
            var current:Object = {};
            var future:Object = {};
            var keys:Array = [];
            for each (var pair:Array in before) {
                keys.push(pair[0]);
                current[pair[0]] = pair[1];
            }
            if (after != null) {
                for each (pair in after) {
                    if (!(pair[0] in current)) keys.push(pair[0]);
                    future[pair[0]] = pair[1];
                }
            }
            var rows:Array = [];
            for each (var key:String in keys)
                rows.push({key:key, before:int(current[key]), after:after == null ? int(current[key]) : int(future[key])});
            return rows;
        }
    }
}
