package {
    import flash.system.ApplicationDomain;

    // Shared by grid previews, buffers and the native skill comparison panel.
    public class SkillDetails {
        private var strings:Object;
        private var locale:Localization;
        private var equipment:EquipmentDetails;
        private var buffInfo:Object;
        private var summons:Object;
        private var options:Object;
        private static const BUFFS:Object = {
            temper:["attack"], bless2:["magicAttack"], lockon:["accuracy"], reflex:["evade"],
            barrier:["magicDefence"], protect:["defence"], guardian:["defence","magicDefence"],
            kyun:["attack","magicAttack","defence","magicDefence"], art:["HP","evade","accuracy"]
        };

        public function SkillDetails(domain:ApplicationDomain, language:Localization, items:EquipmentDetails) {
            strings = domain.getDefinition("text.SetStrings");
            locale = language;
            equipment = items;
            buffInfo = domain.getDefinition("Buff");
            summons = domain.getDefinition("Summons");
            options = domain.getDefinition("Options");
        }

        public function nextSpell(skill:Object):Object {
            return skill.level < skill.AP.length ? skill : skill.upgradesInto;
        }

        private function cast(skill:Object, level:int, player:Object):Object {
            var stats:Object = skill.getStats(100, Math.max(1, level));
            stats.target = locale.text("target." + (skill.target == "any ally" ? "one ally" : skill.target));
            if (!player) return stats;
            var source:Object = player.weapon;
            if (stats.element == "weapon") {
                stats.element = source.element;
                stats.elementDegree = Math.floor(stats.elementDegree * source.elementDegree / 100);
            }
            if (stats.buffEffect == "weapon") {
                stats.buffEffect = source.buffEffect;
                stats.buffDegree = Math.floor(stats.buffDegree * source.getStat("buffDegree") / 100);
                stats.buffChance = Math.floor(stats.buffChance * source.getStat("buffChance") / 100);
            }
            if (stats.statusEffect == "weapon") {
                for each (var flair:Object in [player.flair1, player.flair2, player.flair3]) {
                    if (flair.statusEffect != "none") {
                        source = flair;
                        break;
                    }
                }
                stats.statusEffect = source.statusEffect;
                stats.statusDegree = Math.floor(stats.statusDegree * source.getStat("statusDegree") / 100);
                stats.statusChance = Math.floor(stats.statusChance * source.getStat("statusChance") / 100);
            }
            return stats;
        }

        // getStats accepts a local level. The spoken level includes earlier forms.
        public function preview(skill:Object, player:Object, next:Boolean = false, bonus:Boolean = false):Object {
            var spell:Object = next ? nextSpell(skill) : skill;
            if (!spell) return null;
            // Spell.getStats forces the first rank during a bonus cast.
            var level:int = bonus ? 1 : spell.level + int(next);
            var display:int = bonus ? 1 : skill.getDisplayableLevel() + int(next);
            var menu:Object = strings.getMenusFile();
            var main:Object = cast(spell, level, player);
            var casts:Array = [main];
            if (!bonus && spell.alternative) {
                var alt:Object = spell.alternative;
                var altLevel:int = alt.upgradesInto == spell ? alt.level + level : alt.level;
                casts.push(cast(alt, altLevel, player));
            }
            var type:String = locale.text(spell.type == "attack" ? "physical" : spell.type == "magicAttack" ? "magical" : "support");
            // These attacks use the higher offensive stat when cast.
            if (["geometry","bubblering","tsunami","rapture"].indexOf(spell.SID) >= 0)
                type = locale.text("physical") + " / " + locale.text("magical");
            if (spell.limit) type = menu.limitBreak.replace(/\s+/g, " ") + ", " + type;
            var element:String = main.element == "none" ? "" : strings.getElementString(main.element);
            return {spell:spell, casts:casts, type:type, element:element, gauge:player ? Math.floor(player.limit) : null,
                    level:display ? menu.level + " " + display : locale.text("unlearned")};
        }

        public function summary(info:Object):String {
            var text:String = info.spell.name + ", " + info.level + ", " + info.type;
            if (info.element) text += " - " + info.element;
            for each (var mode:Object in info.casts) {
                text += "; " + mode.target;
                if (mode.damage) text += ", " + strings.getMenusFile().power + " " + mode.damage;
            }
            return text;
        }

        private function amount(stats:Object, old:Object, key:String, unit:String = "", signed:Boolean = false):String {
            var n:Number = stats[key];
            var value:String = (signed && n > 0 ? "+" : "") + n + unit;
            if (old && old[key] != n) {
                var change:Number = n - old[key];
                value += " (" + (change > 0 ? "+" : "") + change + unit + ")";
            }
            return value;
        }

        private function effects(lines:Array, stats:Object, old:Object, help:Array):void {
            var menu:Object = strings.getMenusFile();
            var effect:String = stats.statusEffect;
            var prev:Object;
            if (effect && effect != "none") {
                prev = old && old.statusEffect == effect ? old : null;
                var status:String = menu.status + " " + equipment.statusName(effect);
                if (stats.statusChance) status += ", " + amount(stats, prev, "statusChance", "%");
                if (stats.statusDegree && ["defend","haste","death","random","dispel"].indexOf(effect) < 0)
                    status += ", " + amount(stats, prev, "statusDegree", "", true);
                if (help) help[lines.length] = equipment.attributeHelp({effect:effect});
                lines.push(status);
            }
            effect = stats.buffEffect;
            if (!effect || effect == "none") return;
            prev = old && old.buffEffect == effect ? old : null;
            var negative:Boolean = stats.buffDegree < 0;
            var label:String = negative ? locale.text("debuff") : menu.buff;
            for each (var stat:String in (BUFFS[effect] || [effect])) {
                var buff:String = label + " " + equipment.statName(stat) + " " + amount(stats, prev, "buffDegree", "%", true);
                if (stats.buffChance) buff += ", " + amount(stats, prev, "buffChance", "%");
                if (help) {
                    // StatusIcon uses seven positive entries followed by seven negative ones.
                    var slot:int = buffInfo.BUFFS.indexOf(stat);
                    if (slot >= 0 && slot < 7) {
                        var tip:Array = buffInfo.descriptions[slot + (negative ? 7 : 0)];
                        help[lines.length] = [tip[0] + ". " + tip[1]].concat(equipment.attributeHelp({buff:stat}));
                    }
                }
                lines.push(buff);
            }
        }

        public function weaponLines(player:Object):Array {
            // All normal attacks inherit 100% of weapon effects, including flair overrides.
            var info:Object = preview(player.skillsLimit[0], player);
            var stats:Object = info.casts[0];
            var result:Array = [player.weapon.name, strings.getSkillsFile().WEP_EFFECTS.replace(/^[\s•]+/, "")];
            if (info.element) result.push(strings.getMenusFile().element + " " + info.element + " " + stats.elementDegree + "%");
            effects(result, stats, null, null);
            return result;
        }

        public function lines(info:Object, previous:Object = null, help:Array = null):Array {
            var menu:Object = strings.getMenusFile();
            var spell:Object = info.spell;
            var result:Array = [spell.name + ", " + info.type + ", " + info.level];
            if (help && spell.type != "none") help[0] = [strings.getDialogueFile().library15[0]];
            if (info.element) {
                var prior:Object = previous && previous.element == info.element ? previous.casts[0] : null;
                if (help) help[result.length] = equipment.attributeHelp({element:info.element});
                result.push(menu.element + " " + info.element + " " + amount(info.casts[0], prior, "elementDegree", "%"));
            }
            // Move the game's localized cooldown sentence to its own buffer line.
            var words:Object = strings.getSkillsFile();
            var cooldown:String = spell.cooldownTime ? words["COOLDOWN_" + spell.cooldownTime] : "";
            // Some weapon bonus spells, including Space Distortion, have only a localized name.
            var description:String = spell.description || "";
            if (cooldown) description = description.replace(cooldown, "");
            if (spell.limit) description = description.replace(words.LIMIT_BREAK, "");
            description = description.replace(/\s+/g, " ").replace(/^ | $/g, "");
            if (description) result.push(description);
            for (var i:int = 0; i < info.casts.length; i++) {
                var stats:Object = info.casts[i];
                var old:Object = previous ? previous.casts[i] : null;
                // A new area cast can move the original single-target cast to row two.
                if (previous && previous.casts.length == 1 && info.casts.length == 2)
                    old = stats.target == previous.casts[0].target ? previous.casts[0] : null;
                result.push(menu.target + " " + stats.target);
                if (stats.damage || (old && old.damage)) result.push(menu.power + " " + amount(stats, old, "damage"));
                effects(result, stats, old, help);
            }
            if (cooldown) result.push(cooldown.replace(/^[\s•]+|\s+$/g, ""));
            if (spell.limit && info.gauge != null) {
                if (help) help[result.length] = [menu.skilltip3];
                result.push(menu.limit + " " + info.gauge + "% / 100%");
            }
            return result;
        }

        public function summonName(skill:Object):String {
            var info:Object = summons.info[skill.fname];
            return info && info.nickname && !options.isCJK() ? info.nickname : skill.name;
        }

        public function summonLines(skill:Object):Array {
            var title:String = summonName(skill) + ", " + skill.SP + "SP";
            var menu:Object = strings.getMenusFile();
            var type:String = skill.type == "attack" ? "physical" : skill.type == "magicAttack" ? "magical" : "support";
            var result:Array = [title, skill.description, menu.type + " " + locale.text(type)];
            for each (var spell:Object in [skill, skill.alternative]) {
                if (!spell) continue;
                var stats:Object = spell.getStats();
                if (stats.element && stats.element != "none")
                    result.push(menu.element + " " + strings.getElementString(stats.element) + " " + stats.elementDegree + "%");
                result.push(menu.target + " " + locale.text("target." + (spell.target == "any ally" ? "one ally" : spell.target)));
                if (stats.damage) result.push(menu.power + " " + stats.damage);
                effects(result, stats, null, null);
            }
            return result;
        }

        public function addBuffers(buffers:Buffers, skill:Object, player:Object):void {
            var next:Object = preview(skill, player, true);
            buffers.add(locale.text("currentLevel"), lines(preview(skill, player)));
            buffers.add(locale.text("nextLevel"), next ? lines(next) : [locale.text("skillMax")]);
        }
    }
}
