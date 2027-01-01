package {
    import flash.system.ApplicationDomain;
    import flash.utils.getQualifiedClassName;
    import flash.utils.getTimer;

    public class CombatEvents {
        private var battle:Object;
        private var game:Object;
        private var skills:Object;
        private var weather:Object;
        private var spells:Object;
        private var statusDamage:String;
        private var status:Object;
        private var damageNumber:Object;
        private var elements:Array;
        private var details:CombatDetails;
        private var locale:Localization;
        private var config:ModConfig;
        private var speak:Function;
        private var log:Function;
        private var append:Function;
        private var session:Object = {};
        public var entries:Array = [];
        private var idle:Boolean;
        private var results:Array = [];
        private var actor:String;
        private var move:String;
        private var globals:Object;
        private var strings:Object;
        public function get queued():Boolean { return Boolean(session.queued); }
        public function set queued(value:Boolean):void { session.queued = value; }
        public function selectionFallback(message:String):void {
            if (!move) announce(message, config.announcePlayerActions);
        }

        public function CombatEvents(domain:ApplicationDomain, reader:CombatDetails, language:Localization,
                                     announce:Function, config:ModConfig) {
            this.config = config;
            battle = domain.getDefinition("Battle");
            game = domain.getDefinition("Game");
            skills = domain.getDefinition("Skills");
            weather = domain.getDefinition("Weather");
            spells = domain.getDefinition("Spells");
            statusDamage = domain.getDefinition("Spell").STATUS_DAMAGE;
            status = domain.getDefinition("Status");
            damageNumber = domain.getDefinition("DamageNumber");
            elements = domain.getDefinition("Element").ELEMENTS;
            globals = domain.getDefinition("Global");
            strings = domain.getDefinition("text.SetStrings");
            details = reader;
            locale = language;
            speak = announce;
        }

        public function start(record:Function, shared:Object, appendEvent:Function):void {
            log = record;
            session = shared;
            append = appendEvent;
            entries = session.entries || [];
            session.entries = entries;
            if (session.pending) {
                results = session.pending.results;
                actor = session.pending.actor;
                move = session.pending.move;
            }
        }

        private function unitId(unit:Object):String {
            if (!unit) return "";
            return getQualifiedClassName(unit) + "#" + (unit.isPlayer ? unit.playerNo : battle.foes.indexOf(unit));
        }

        public function receive(kind:String, source:Object, args:Array):void {
            if (game.mode != "battle") return;
            // BattleStage calls runBattle on every idle frame.
            if (kind == "advance" && idle) return;
            idle = kind == "advance";
            try {
                var unit:Object;
                var row:Object = {kind:kind, ms:getTimer(), actor:unitId(skills.user)};
                switch (kind) {
                    case "animation":
                    case "magic":
                        unit = source.self;
                        row.move = kind == "magic" ? getQualifiedClassName(args[0]) : args[0];
                        break;
                    case "cast": unit = source; row.move = args[0]; break;
                    case "reinforcement":
                        unit = battle.foes[args[0]];
                        break;
                    case "waveResolved":
                        if (battle.end) return; // nextWave also calls winBattle.
                        row.wave = battle.menu.foeBars.waveBox.text;
                        row.foes = [];
                        for each (var foe:Object in battle.foes) if (foe) row.foes.push(unitId(foe));
                        break;
                    case "gearCast":
                        unit = source;
                        row.actor = unitId(source);
                        // bonusSpell passes null. autoSpell supplies the item, which can also be a weapon.
                        row.attackTriggered = args[0] == null;
                        row.gear = (row.attackTriggered ? source.weapon : args[0]).name;
                        row.move = battle.selectedSkill.name;
                        break;
                    case "skill":
                    case "item":
                        unit = source;
                        row.actor = unitId(source);
                        row.move = args[0].name;
                        break;
                    case "select":
                        unit = args[0];
                        row.actor = unitId(battle.currentPlayer);
                        var selected:Object = source.selectedSkill;
                        // All-target moves can have a null target, just like a forced Skip.
                        row.manual = !(source.timesUp && selected == spells.skip);
                        if (args[1] && selected && "alternative" in selected && selected.alternative)
                            selected = selected.alternative;
                        // Battle.selectedSkill can still be Capture during the next enemy attack.
                        session.captureTarget = selected == spells.capture && unit && !unit.isPlayer ? unitId(unit) : null;
                        row.move = selected ? selected.name : "";
                        if (!selected && source.currentMenu == "equip")
                            row.move = strings.getMenusFile().commands5.replace(/^\s+|\s+$/g, "");
                        break;
                    case "sendHit":
                        unit = source;
                        row.actor = unitId(source);
                        row.counter = args[0].isCounter;
                        break;
                    case "hit":
                        var sender:Object = args[0].sender;
                        row.actor = unitId(sender);
                        row.ally = sender != null && sender.isPlayer && !(sender == weather.weatherPlayer && isWeather());
                        row.element = args[0].element;
                        row.damageType = args[0].type;
                        row.counter = args[0].isCounter;
                        if (args[0].statusOnly && !source.dead &&
                            (args[0].statusEffect != status.NONE || args[0].buffEffect != status.NONE))
                            row.effectAttempt = !isWeather();
                        unit = source;
                        if (args[0].bonus == statusDamage && !unit.dead)
                            row.tick = tickSource(unit, args[0]);
                        break;
                    case "heal": row.amount = args[0]; unit = source; break;
                    case "hitResolved":
                    case "healResolved": unit = source; break;
                    case "display":
                        unit = args[2];
                        row.style = args[0];
                        row.amount = args[1];
                        break;
                    case "status":
                    case "buff":
                        unit = args[1];
                        row.effect = args[0];
                        // Skills.initWeather replaces doWeather's plain selection before
                        // applying conditions. Summons share the casters but use their own skill.
                        row.weather = isWeather();
                        if (kind == "buff") {
                            row.positive = args[2];
                            row.value = unit.buffs[args[0]] - 100;
                        } else row.value = int(unit.status[args[0]]);
                        break;
                }
                if (unit) {
                    row.unit = unitId(unit);
                    row.hp = unit.realHP;
                    row.dead = unit.dead;
                }
                append(row);
                process(row, unit);
                if (actor || results.length)
                    session.pending = {actor:actor, move:move, results:results};
            } catch (error:Error) {
                log("Combat " + kind + ": " + error);
                throw error;
            }
        }

        private function isWeather():Boolean {
            return skills.user != null &&
                (skills.user == weather.weatherPlayer || skills.user == weather.weatherFoe) &&
                (battle.selectedSkill == spells.weatherPlaceholder ||
                 getQualifiedClassName(battle.selectedSkill) == "Object");
        }

        private function label(unit:Object):String {
            var name:String = details.name(unit);
            if (!unit.isPlayer && battle.foes.indexOf(unit) >= 0) {
                for each (var other:Object in battle.foes) {
                    if (other && other != unit && getQualifiedClassName(other) == getQualifiedClassName(unit))
                        return name + " " + (battle.foes.indexOf(unit) + 1);
                }
            }
            return name;
        }

        private function result(unit:Object):Object {
            for each (var item:Object in results) if (item.unit === unit) return item;
            item = {unit:unit, name:label(unit), damageHits:[], healing:0, misses:0, effects:[], positions:{}};
            results.push(item);
            return item;
        }

        // Target.negativeEffects sends Burn before Scorched and Poison before
        // Virus. Each pair shares an element, even when both are active.
        private function tickSource(unit:Object, hit:Object):String {
            var item:Object = result(unit);
            if (hit.element == "fire") {
                if (unit.status.burn && !item.burnSeen) {
                    item.burnSeen = true;
                    return "burn";
                }
                return "scorched";
            }
            if (hit.element == "bio") {
                if (unit.status.poison && !item.poisonSeen) {
                    item.poisonSeen = true;
                    return "poison";
                }
                return "virus";
            }
            if (hit.statusEffect == status.DEATH) return unit.status.doom == 1 ? "doom" : "stoned";
            return hit.element == "none" && unit.isPlayer ? "delete1" : null;
        }

        // Selection, animation, cast and individual hits can all describe one action.
        // Keep the first announcement across reloads until the game advances.
        private function begin(unit:Object, name:String = null, counter:Boolean = false, hint:String = null,
                               manual:Boolean = false):void {
            if (!unit) return;
            if (actor && session.unknownCaster != unitId(unit)) return;
            // Weather and summons can send hits via synthetic PlayerWeather/WeatherFoe units.
            if (battle.players.indexOf(unit) < 0 && battle.foes.indexOf(unit) < 0) return;
            var starting:Boolean = !actor;
            if (starting) actor = label(unit);
            // Doll counter2 sends the linked hit directly, without a spell or animation.
            if (counter && !name && /^foes::Doll(Matt|Natalie|Lance|Anna|NoLegs)$/.test(getQualifiedClassName(unit)))
                name = locale.text("combat.voodoo");
            move = name;
            var key:String = unit.isPlayer || hint == "attack" ? "combat.attacks" : "combat.acts";
            if (hint == "buffAllies" || hint == "healSelf" || hint == "ticksDown" || hint == "explodes")
                key = "combat." + hint;
            session.unknownCaster = !name && key == "combat.acts" ? unitId(unit) : null;
            if (starting && (counter || battle.counter || battle.foeCounter || globals.counter))
                announce(locale.text("combat.counter"));
            if (!session.unknownCaster)
                announce(name ? locale.format("combat.uses", actor, name) : locale.format(key, actor),
                         !manual || config.announcePlayerActions);
        }

        // A random animation may still lead to a named cast. Commit the fallback
        // only when the action starts hitting, produces a result or ends.
        private function commitFallback():void {
            if (!session.unknownCaster) return;
            session.unknownCaster = null;
            announce(locale.format("combat.acts", actor));
        }

        private function spellName(movie:String):String {
            var name:String;
            for each (var spell:Object in spells.ALL_SPELLS) {
                if (!spell || spell.MC != movie || !spell.name) continue;
                if (name && name != spell.name) return null;
                name = spell.name;
            }
            return name;
        }

        private function process(row:Object, unit:Object):void {
            var item:Object;
            var effect:String;
            switch (row.kind) {
                case "advance":
                case "turn":
                case "end":
                case "wave":
                case "victory":
                case "gameOverResolved":
                    flush();
                    if (row.kind == "victory" || (row.kind == "gameOverResolved" && battle.end)) {
                        announce(row.kind == "victory" ? strings.getMenusFile().victory1 : strings.getMenusFile().gameOver);
                        return;
                    }
                    return;
                case "waveResolved":
                    announce(strings.getMenusFile().wave + " " + row.wave);
                    for each (var foe:Object in battle.foes)
                        if (foe && !foe.dead) announce(locale.format("combat.joins", label(foe)));
                    return;
                case "reinforcement":
                    commitFallback();
                    if (unit) announce(locale.format("combat.joins", label(unit)));
                    return;
                case "select":
                    if (row.move) begin(battle.currentPlayer, row.move, false, null, row.manual);
                    return;
                case "gearCast":
                    // A weapon can follow a hit without an intervening advance.
                    // Finish that hit before announcing the extra spell.
                    flush();
                    actor = label(unit);
                    move = row.move;
                    announce(locale.format("combat.gearCast", actor, row.gear, move),
                             row.attackTriggered ? config.announceAttackSkills : config.announceGearEffects);
                    return;
                case "skill":
                case "item":
                    begin(unit, row.move);
                    return;
                case "animation":
                    if (!unit) return;
                    // All three capture boxes play evade on the escaping foe.
                    if (row.move == "evade" && session.captureTarget && row.unit == session.captureTarget) {
                        session.captureTarget = null;
                        announce(locale.format("combat.captureFailed", label(unit)));
                    } else if (row.move == "die" || row.move == "revive") {
                        result(unit).life = locale.text(row.move == "die" ? "combat.defeated" : "combat.revived");
                    } else if ((!actor || session.unknownCaster == row.unit) && unit == skills.user &&
                               (/^(attack|special|shoot)/.test(row.move) ||
                               (!unit.isPlayer && /^magic\d+$/.test(row.move)))) {
                        var hint:String = FoeMoves.hints[getQualifiedClassName(unit) + "." + row.move];
                        var known:String = hint && hint.indexOf("spell:") == 0 ? spellName(hint.substr(6)) : null;
                        begin(unit, known, false, hint);
                    }
                    return;
                case "cast":
                    if (!actor || session.unknownCaster == row.unit) begin(unit, spellName(row.move));
                    return;
                case "sendHit":
                    if (unit == skills.user) begin(unit, null, row.counter);
                    if (session.unknownCaster == row.actor) commitFallback();
                    return;
                case "hit":
                    // Weather also visits dead foes after their name bars disappear.
                    item = result(unit);
                    item.aliveBeforeHit = !row.dead;
                    item.effectAttempt = row.effectAttempt;
                    item.tick = row.tick;
                    item.hitAlly = row.ally;
                    item.hitType = row.damageType;
                    item.hitElement = row.element;
                    if (!row.dead && !actor && row.actor && row.actor == unitId(skills.user) && skills.user != unit)
                        begin(skills.user, null, row.counter);
                    if (session.unknownCaster == row.actor) commitFallback();
                    return;
                case "hitResolved":
                    item = result(unit);
                    if (item.effectAttempt && !row.dead) item.effectResolved = true;
                    delete item.effectAttempt;
                    delete item.tick;
                    delete item.hitAlly;
                    delete item.hitType;
                    delete item.hitElement;
                    if (row.dead && item.aliveBeforeHit) {
                        item.life = locale.text("combat.defeated");
                        // The die animation precedes the final damage display.
                        // Finish just this foe before a chained attack retargets.
                        if (!unit.isPlayer) {
                            results.splice(results.indexOf(item), 1);
                            report(item);
                        }
                    }
                    return;
                case "heal":
                    result(unit).beforeHeal = row.hp;
                    return;
                case "healResolved":
                    item = result(unit);
                    if ("beforeHeal" in item) {
                        // A completed heal can restore zero HP, including absorbed hits at full HP.
                        item.hasHeal = true;
                        item.healing += Math.max(0, row.hp - item.beforeHeal);
                        item.resolvedHeal = true;
                        delete item.beforeHeal;
                    }
                    return;
                case "display":
                    // Capture scans the foe and can clear its bar before the naming prompt.
                    if (row.style == damageNumber.CAUGHT) {
                        session.captureTarget = null;
                        announce(locale.format("combat.captured", unit.fname || label(unit)));
                        return;
                    }
                    // Foes.scan emits SCAN once per newly recorded type, before the bars refresh.
                    if (row.style == damageNumber.SCAN) {
                        if (!details.revealedName(unit)) result(unit).scanned = true;
                        return;
                    }
                    // Status and buff displays also call displayDamage. Handle them only once.
                    if ([1,2,4,7,8,9].indexOf(row.style) < 0) return;
                    item = result(unit);
                    if (row.style == 2) {
                        item.hasHeal = true;
                        if (!item.resolvedHeal) item.healing += Math.abs(row.amount);
                        item.resolvedHeal = false;
                    }
                    else if (row.style == 4) {
                        item.misses++;
                        item.missAlly = item.hitAlly;
                    } else {
                        if (row.style == 7 || row.style == 8)
                            effect = locale.text(row.style == 7 ? "combat.strong" : "combat.weak");
                        if (item.tick) {
                            var name:String = details.effect(item.tick, false);
                            if (!item.ticks) item.ticks = [];
                            item.ticks.push(locale.format("combat.condition", name, locale.format("combat.damage", String(row.amount))));
                        } else {
                            item.damageHits.push({amount:row.amount, ally:item.hitAlly, damageType:item.hitType,
                                                  element:item.hitElement, effect:effect});
                            return;
                        }
                    }
                    break;
                case "buff":
                    item = result(unit);
                    effect = details.effect(row.effect, true) + " " + (row.value > 0 ? "+" : "") + row.value + "%";
                    break;
                case "status":
                    item = result(unit);
                    item.statusApplied = true;
                    if (/^critical/.test(row.effect)) effect = locale.text("combat.critical");
                    else if (row.effect == "surrender") effect = locale.text("combat.surrender");
                    else {
                        effect = details.effect(row.effect, false);
                        if (effect == row.effect || (row.effect == "defend" && move && actor == item.name)) return;
                        if (row.value > 0) effect += " " + row.value;
                    }
                    break;
                default: return;
            }
            if (!effect) return;
            if (row.weather && !/^critical/.test(row.effect) && row.effect != "surrender") {
                if (!item.weather) item.weather = {effects:[], positions:{}};
                item = item.weather;
            }
            // A multi-hit spell can increase the same condition several times.
            var key:String = row.effect ? row.kind + "." + row.effect : "display." + row.style;
            if (key in item.positions) item.effects[item.positions[key]] = effect;
            else if (item.effects.indexOf(effect) < 0) {
                item.positions[key] = item.effects.length;
                item.effects.push(effect);
            }
        }

        public function obtained(row:Object):void {
            idle = false;
            // Battle.addDrops grants one unit per roll. Keep the first drop's
            // position and count separately from the raw event history.
            if (row.source == "drop") {
                for each (var item:Object in results) {
                    if (item.reward == "drop" && item.type == row.type && item.id == row.id) {
                        item.amount += row.amount;
                        return;
                    }
                }
            }
            results.push({reward:row.source, type:row.type, id:row.id, name:row.name, amount:row.amount});
            session.pending = {actor:actor, move:move, results:results};
        }

        public function announce(message:String, audible:Boolean = true):void {
            message = message.replace(/[.。]+\s*$/, "");
            // Only plain data crosses reloads. Preserve the names visible at the time.
            entries.push({id:"event." + entries.length, role:"text", label:message, value:""});
            if (!audible) return;
            speak(message, !queued);
            queued = true;
        }

        public function flush(finished:Boolean = true):void {
            // Tutorial dialogue can open between selection and the first hit.
            if (finished || results.length) commitFallback();
            if (finished) {
                session.pending = null;
                session.captureTarget = null;
                actor = move = null;
            }
            for each (var item:Object in results) report(item);
            results.length = 0;
        }

        private function showHitCount(ally:Boolean):Boolean {
            return ally ? config.announceAllyDamageHitCount : config.announceEnemyDamageHitCount;
        }

        // Group at report time so a settings change applies to the whole action.
        private function damageGroups(hits:Array):Array {
            var groups:Array = [];
            var byKey:Object = {};
            for each (var hit:Object in hits) {
                var type:String = "";
                if (hit.ally ? config.announceAllyDamageType : config.announceEnemyDamageType) {
                    if (hit.damageType == "attack") type = "damagePhysical";
                    if (hit.damageType == "magicAttack") type = "damageMagical";
                }
                var showElement:Boolean = hit.ally ? config.announceAllyDamageElement : config.announceEnemyDamageElement;
                var element:String = showElement && elements.indexOf(hit.element) >= 0 ? hit.element : "";
                var key:String = type + ":" + element;
                var group:Object = byKey[key];
                if (!group) {
                    group = {type:type, element:element, damage:0, hits:0, showHits:showHitCount(hit.ally), effects:[]};
                    byKey[key] = group;
                    groups.push(group);
                }
                group.damage += hit.amount;
                group.hits++;
                if (hit.effect && group.effects.indexOf(hit.effect) < 0) group.effects.push(hit.effect);
            }
            return groups;
        }

        private function damageText(group:Object):String {
            var amount:String = String(group.damage);
            var type:String = group.type ? locale.text(group.type) : "";
            var element:String = group.element ? strings.getElementString(group.element).toLowerCase() : "";
            if (type && element) return locale.format("combat.typedElementDamage", amount, type, element);
            if (type) return locale.format("combat.typedDamage", amount, type);
            if (element) return locale.format("combat.elementDamage", amount, element);
            return locale.format("combat.damage", amount);
        }

        private function announceResult(name:String, parts:Array, audible:Boolean = true):void {
            announce(name + " " + parts.join(", "), audible);
        }

        private function report(item:Object):void {
            if (item.reward) {
                announce(locale.format(item.reward == "steal" ? "itemStolen" : "itemObtained",
                                       item.name, String(item.amount)), config.announceCombatItems);
                return;
            }
            if (item.scanned) {
                var revealed:String = details.revealedName(item.unit);
                if (revealed) announce(locale.format("combat.scanned", revealed));
            }
            var parts:Array = [];
            var groups:Array = damageGroups(item.damageHits);
            for each (var group:Object in groups) {
                parts = [damageText(group)];
                if (group.showHits && group.hits > 1) parts.push(locale.format("combat.hits", String(group.hits)));
                parts = parts.concat(group.effects);
                // Keep target-wide results on the last announcement only.
                if (group != groups[groups.length - 1]) announceResult(item.name, parts);
            }
            if (!groups.length && item.misses && !item.ticks && !item.healing) {
                if (item.misses > 1 && showHitCount(item.missAlly))
                    parts.push(locale.format("combat.misses", String(item.misses)));
                else parts.push(locale.text("combat.miss"));
            }
            if (item.ticks) parts = parts.concat(item.ticks);
            if (item.hasHeal || item.healing) parts.push(locale.format("combat.healed", String(item.healing)));
            parts = parts.concat(item.effects);
            if (item.weather) {
                if (config.announceWeatherEffects) parts = parts.concat(item.weather.effects);
                else announceResult(item.name, item.weather.effects, false);
            }
            if (item.life) parts.push(item.life);
            // Wait for the whole action. Some successful statuses are intentionally silent.
            if (!parts.length && item.effectResolved && !item.statusApplied && !item.scanned)
                parts.push(locale.text("combat.noEffect"));
            if (parts.length) announceResult(item.name, parts);
        }

        public function clear():void {
            entries.length = 0;
            session.pending = null;
            session.captureTarget = null;
            session.unknownCaster = null;
            actor = move = null;
            queued = idle = false;
            results.length = 0;
        }
    }
}
