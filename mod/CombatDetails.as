package {
    import flash.system.ApplicationDomain;
    import flash.utils.getQualifiedClassName;

    public class CombatDetails {
        private var strings:Object;
        private var battle:Object;
        private var foes:Object;
        private var debug:Object;
        private var weather:Object;
        private var stats:Object;
        private var status:Object;
        private var elements:Array;
        private var debuffs:Array;
        private var tactics:Array;
        private var scan:Object;
        private var locale:Localization;
        private var buffers:ItemBuffers;
        private var skills:SkillDetails;
        private var equip:Object;
        private var equips:Object;
        private var options:Object;

        public function CombatDetails(domain:ApplicationDomain, language:Localization, reader:ItemBuffers) {
            strings = domain.getDefinition("text.SetStrings");
            battle = domain.getDefinition("Battle");
            foes = domain.getDefinition("Foes");
            debug = domain.getDefinition("Debug");
            weather = domain.getDefinition("Weather");
            stats = domain.getDefinition("Stats");
            status = domain.getDefinition("Status");
            elements = domain.getDefinition("Element").ELEMENTS;
            debuffs = domain.getDefinition("Buff").BUFFS_SHORT;
            tactics = domain.getDefinition("Spells").ALL_TACTICS;
            scan = domain.getDefinition("Spells").scan;
            locale = language;
            buffers = reader;
            skills = new SkillDetails(domain, locale, buffers.equipment);
            equip = domain.getDefinition("Equip");
            equips = domain.getDefinition("Equips");
            options = domain.getDefinition("Options");
        }

        public function get weatherDescription():String {
            var current:Object = weather.tempWeather == weather.NONE ? weather.currentWeather : weather.tempWeather;
            return current.desc;
        }

        public function weatherBuffer():void {
            buffers.add(strings.getMenusFile().weather, [weatherDescription]);
        }

        public function revealedName(unit:Object):String {
            var slot:int = battle.foes.indexOf(unit);
            var label:String = slot >= 0 && battle.menu && battle.menu.foeBars ?
                battle.menu.foeBars["nameBox" + slot].text : "";
            // Death clears the bar. Chibi Knight briefly resets dead at zero HP
            // before surrendering. An explicit unknown still means hidden.
            if (!label && (unit.dead || unit.realHP <= 0) && !unit.status[status.SHROUD] &&
                (foes.isScanned(unit) || debug.bestiary || options.autoScan))
                return unit.fname;
            return label == strings.getMenusFile().unknown ? "" : label;
        }

        public function name(unit:Object):String {
            if (unit.isPlayer) return strings.getPlayerName(unit.playerNo - 1);
            var label:String = revealedName(unit);
            if (label) return label;
            var type:String = getQualifiedClassName(unit);
            for (var i:int = 0; i < foes.FOES.length; i++) {
                if (getQualifiedClassName(foes.FOES[i]) == type)
                    return locale.format("combat.enemyId", String(i));
            }
            return locale.text("tile.foe");
        }

        public function effect(key:String, stat:Boolean):String {
            return stat ? buffers.equipment.statName(key) : buffers.equipment.statusName(key);
        }

        public function hp(unit:Object):String {
            var index:int = unit.isPlayer ? battle.players.indexOf(unit) : battle.foes.indexOf(unit);
            if (index < 0) return unit.getHp();
            var bars:Object = unit.isPlayer ? battle.menu.playerBars : battle.menu.foeBars;
            var shown:String = bars["hpBox" + index].text;
            if (!shown || unit.status[status.SHROUD]) return strings.getMenusFile().unknown;
            if (unit.isPlayer || !/^\d+$/.test(shown)) return shown;
            return scanned(unit) ? unit.getHp() : shown;
        }

        // The native info bubbles already account for auto-scan, shroud and glitch weather.
        private function scanned(unit:Object):Boolean {
            for each (var bubble:Object in battle.menu.bubbles)
                if (bubble.parent == battle.menu && bubble.data == unit) return true;
            return false;
        }

        public function summary(unit:Object, kind:String):String {
            if (kind == "enemyNegative" || kind == "enemyPositive")
                return resistanceSummary(unit, kind == "enemyPositive");
            var menu:Object = strings.getMenusFile();
            var hidden:Boolean = Boolean(unit.status[status.SHROUD]) || weather.isGlitchy();
            var backup:Boolean = unit.isPlayer && battle.standbyPlayers.indexOf(unit) >= 0;
            var label:String = name(unit);
            if (kind == "enemyHP" || kind == "partyHP") {
                var health:String = backup ? (hidden ? menu.unknown : unit.realHP + "/" + unit.maxHP) : hp(unit);
                label += " " + health + " " + menu.HP;
                if (unit.isPlayer && !hidden) label += ", " + limit(unit);
                return label;
            }
            var lines:Array = [];
            if (!hidden) addModifiers(lines, unit);
            if (backup) {
                // Standby members have no StatusDisplay.
                for each (var key:String in EquipmentDetails.STATUS_ORDER) {
                    if (hidden && key != status.SHROUD) continue;
                    if (unit.status[key] > 0) lines.push(effect(key, false) + " " + unit.status[key]);
                }
            } else addConditions(lines, unit.statusDisplay, false);
            if (!lines.length) lines.push(locale.text(hidden ? "combat.unavailable" : "combat.noConditions"));
            return label + " " + lines.join(", ");
        }

        private function limit(unit:Object):String {
            return strings.getMenusFile().limit + " " + (unit.getLimitPercent() - 1) + "%";
        }

        private function addModifiers(lines:Array, unit:Object):void {
            for each (var stat:String in stats.STATS) {
                var delta:int = unit.buffs[stat] - 100;
                if (delta) lines.push(effect(stat, true) + " " + (delta > 0 ? "+" : "") + delta + "%");
            }
        }

        public function combatant(unit:Object):void {
            var menu:Object = strings.getMenusFile();
            var lines:Array = [menu.HP + " " + hp(unit)];
            var hidden:Boolean = Boolean(unit.status[status.SHROUD]) || weather.isGlitchy();
            if (unit.isPlayer && !hidden) lines.push(limit(unit));
            if (!hidden) addModifiers(lines, unit);
            addConditions(lines, unit.statusDisplay);
            // Ctrl+Up starts at the end, then reads Limit, modifiers and conditions.
            buffers.add(locale.text("combat"), lines.reverse());
            var title:String = locale.pageName("overworld.stats");
            if (hidden || (!unit.isPlayer && !scanned(unit))) {
                buffers.add(title, [locale.text("combat.unavailable")]);
                return;
            }
            buffers.add(title, unitDetails(unit));
        }

        public function bestiary(unit:Object):Array {
            var menu:Object = strings.getMenusFile();
            var groups:Array = [];
            unitDetails(unit, groups);
            var drops:Array = [];
            for each (var drop:Array in unit.dropList)
                drops.push(drop[0].name + " " + drop[1] + "%");
            groups.push({id:"drops", title:menu.bestiary4, lines:drops});
            for each (var group:Object in groups) buffers.add(group.title, group.lines);
            return groups;
        }

        private function unitDetails(unit:Object, groups:Array = null):Array {
            var menu:Object = strings.getMenusFile();
            var lines:Array = [menu.level + " " + unit.level];
            if (groups) lines.push(menu.HP + " " + unit.maxHP);
            if (!unit.isPlayer) lines.push(unit.description);
            for each (var stat:String in (unit.isPlayer ? stats.STATS : stats.STATS_SHORT)) {
                if (stat == "HP") continue;
                var value:Number = unit.getStat(stat);
                lines.push(buffers.equipment.statName(stat) + " " + (unit.isPlayer ? Math.floor(value) : Math.round(value)));
            }
            if (groups) { groups.push({id:"stats", title:menu.bestiary3, lines:lines}); lines = []; }
            for each (var element:String in elements)
                resistance(lines, unit, "elemental", element, strings.getElementString(element));
            if (groups) { groups.push({id:"element", title:menu.elementalResistance, lines:lines}); lines = []; }
            for (var i:int = 0; i < StatsPage.STATUS_KEYS.length; i++)
                resistance(lines, unit, "status", StatsPage.STATUS_KEYS[i], status.resistanceNames[i]);
            if (groups) { groups.push({id:"status", title:menu.statusResistance, lines:lines}); lines = []; }
            if (!unit.isPlayer) for each (stat in debuffs)
                resistance(lines, unit, "buff", stat, buffers.equipment.statName(stat));
            if (groups) groups.push({id:"debuff", title:menu.debuffResistance, lines:lines});
            return lines;
        }

        // StatusIcon.data is the localized tooltip. Use the game's fixed tooltip
        // order even when icons are added in different orders by successive hits.
        private function addConditions(lines:Array, display:Object, describe:Boolean = true):void {
            if (!display || !display.visible) return;
            var ordered:Array = [];
            for (var i:int = 0; i < display.numChildren; i++) {
                var icon:Object = display.getChildAt(i);
                if (!icon.visible || !("data" in icon)) continue;
                var position:int = status.descriptions.indexOf(icon.data);
                if (position < 0) continue; // Stat modifiers have separate tooltips.
                var count:String = icon.box ? icon.box.text : "";
                var label:String = icon.data[0] + (count && count != "0" ? " " + count : "");
                ordered[position] = describe && icon.data[1] ? locale.format("combat.condition", label, icon.data[1]) : label;
            }
            for (i = 0; i < ordered.length; i++) if (ordered[i]) lines.push(ordered[i]);
        }

        private function resistancePercent(unit:Object, type:String, key:String):int {
            return Math.round((unit.getResistance(type, key) - 1) * (type == "buff" ? 100 : -100));
        }

        private function resistance(lines:Array, unit:Object, type:String, key:String, label:String):void {
            var percent:int = resistancePercent(unit, type, key);
            if (percent) lines.push(locale.format("equipResist", label, percent + "%"));
        }

        private function resistanceSummary(unit:Object, positive:Boolean):String {
            if (!scanned(unit)) return locale.format("combat.scanNeeded", scan.name);
            var groups:Array = [];
            for each (var type:String in ["elemental", "status"]) {
                var keys:Array = type == "elemental" ? elements : StatsPage.STATUS_KEYS;
                var rows:Array = [];
                for (var i:int = 0; i < keys.length; i++) {
                    var percent:int = resistancePercent(unit, type, keys[i]);
                    if (positive ? percent <= 0 : percent >= 0) continue;
                    var label:String = type == "elemental" ? strings.getElementString(keys[i]) : status.resistanceNames[i];
                    rows.push({severity:Math.abs(percent), order:i, text:label + " " + percent + "%"});
                }
                if (!rows.length) continue;
                rows.sortOn(["severity", "order"], [Array.NUMERIC | Array.DESCENDING, Array.NUMERIC]);
                var lines:Array = [];
                for each (var row:Object in rows) lines.push(row.text);
                groups.push(lines.join(", "));
            }
            var result:String = groups.length ? groups.join("; ") : locale.text("combat.noMatches");
            return name(unit) + " " + result;
        }

        public function moveLabel(move:Object, disabled:Boolean):String {
            var menu:Object = strings.getMenusFile();
            var parts:Array = ["SP" in move ? skills.summonName(move) : move.name];
            if ("SP" in move) parts.push(menu.SP + " " + move.SP);
            if (move.cooldown) parts.push(menu.cooldown + " " + move.cooldown);
            else if (!disabled && (tactics.indexOf(move) < 0 || move.cooldownTime))
                parts.push(locale.text("combat.available"));
            if (move.description) parts.push(move.description.replace(/\s+/g, " ").replace(/^ | $/g, ""));
            return parts.join(", ");
        }

        public function weaponBuffer():void {
            buffers.add(locale.text("details"), skills.weaponLines(battle.currentPlayer));
        }

        private function attackEffects(lines:Array, player:Object):Array {
            var weapon:Object = player.weapon;
            var spells:Array = [];
            // Player.bonusSpell gets its multiplier from the character's attack animation.
            var rate:Number = weapon.level / 5 * 1.2 * (player.skillsLimit[0].SID == "staffstrike" ? 5 : 2.5);
            if (player.hasFlair(equips.meowmeowbadge)) rate *= 1 + equips.meowmeowbadge.level / 3;
            if (options.extraAttacks) rate *= 1.3;
            if (options.noAutoSpells) rate = 0;
            for (var i:int = 0; i < weapon.level && i < weapon.specials.length; i++) {
                var special:Array = weapon.specials[i];
                if (!special) continue;
                if (special[0] == equip.STEAL || special[0] == equip.DRAIN_HP)
                    lines.push(strings.getSpecialDesc(weapon, i).replace(/^[\s•]+/, ""));
                if (special[0] != equip.CAST) continue;
                var chance:Number = weapon.bonusFlag == i + 1 ? 1 : Math.min(1, special[2] * rate);
                lines.push(strings.getSpecialDesc(weapon, i).replace(/^[\s•]+/, "") + " " +
                           Math.round(chance * 10000) / 100 + "%");
                spells.push(special[1]);
            }
            return spells;
        }

        public function moveBuffer(move:Object):void {
            var lines:Array;
            if ("SP" in move) {
                lines = skills.summonLines(move);
            } else if (tactics.indexOf(move) >= 0) {
                lines = [move.name, move.description];
            } else {
                lines = skills.lines(skills.preview(move, battle.currentPlayer));
            }
            if (move.cooldown) lines.unshift(strings.getMenusFile().cooldown + " " + move.cooldown);
            var player:Object = battle.currentPlayer;
            var spells:Array = move == player.skillsLimit[0] ? attackEffects(lines, player) : [];
            buffers.add(locale.text("details"), lines);
            for each (var spell:Object in spells)
                buffers.add(spell.name, skills.lines(skills.preview(spell, player, false, true)));
        }
    }
}
