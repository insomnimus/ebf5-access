package {
    import flash.system.ApplicationDomain;
    import flash.utils.getQualifiedClassName;
    import flash.utils.getTimer;

    public class CombatEvents {
        private var bridge:Object;
        private var battle:Object;
        private var game:Object;
        private var skills:Object;
        private var spells:Object;
        private var damageNumber:Object;
        private var details:CombatDetails;
        private var locale:Localization;
        private var speak:Function;
        private var log:Function;
        private var listener:Function;
        private var session:Object = {};
        private var history:Array;
        public var entries:Array = [];
        private var idle:Boolean;
        private var results:Array = [];
        private var actor:String;
        private var move:String;
        private var globals:Object;
        private var strings:Object;
        public function get queued():Boolean { return Boolean(session.queued); }
        public function set queued(value:Boolean):void { session.queued = value; }
        public function get hasSelection():Boolean { return Boolean(move); }

        public function CombatEvents(domain:ApplicationDomain, reader:CombatDetails, language:Localization, announce:Function) {
            if (domain.hasDefinition("AccessBridge")) bridge = domain.getDefinition("AccessBridge");
            battle = domain.getDefinition("Battle");
            game = domain.getDefinition("Game");
            skills = domain.getDefinition("Skills");
            spells = domain.getDefinition("Spells");
            damageNumber = domain.getDefinition("DamageNumber");
            globals = domain.getDefinition("Global");
            strings = domain.getDefinition("text.SetStrings");
            details = reader;
            locale = language;
            speak = announce;
        }

        public function start(record:Function):void {
            log = record;
            if (!bridge) {
                log("Combat instrumentation unavailable");
                return;
            }
            session = bridge.session;
            history = session.history || [];
            session.history = history;
            entries = session.entries || [];
            session.entries = entries;
            if (session.pending) {
                results = session.pending.results;
                actor = session.pending.actor;
                move = session.pending.move;
            }
            listener = receive;
            bridge.listener = listener;
        }

        public function dispose():void {
            if (bridge && listener != null && bridge.listener === listener) {
                bridge.listener = null;
                session.pending = null;
            }
            listener = null;
        }

        public function read(since:uint):Object {
            if (!bridge) return {connected:false, events:[], next:0};
            var next:uint = uint(session.next);
            var first:uint = next - history.length;
            var reset:Boolean = since > next;
            if (reset) since = 0;
            return {connected:bridge != null && bridge.listener === listener, failures:bridge ? bridge.failures : 0,
                    reset:reset, dropped:Math.max(0, first - since), next:next, events:history.slice(Math.max(0, since - first))};
        }

        private function unitId(unit:Object):String {
            if (!unit) return "";
            return getQualifiedClassName(unit) + "#" + (unit.isPlayer ? unit.playerNo : battle.foes.indexOf(unit));
        }

        private function receive(kind:String, source:Object, args:Array):void {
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
                        if (args[1] && selected && "alternative" in selected && selected.alternative)
                            selected = selected.alternative;
                        row.move = selected ? selected.name : "";
                        break;
                    case "sendHit":
                        unit = source;
                        row.actor = unitId(source);
                        row.counter = args[0].isCounter;
                        break;
                    case "hit":
                        row.actor = unitId(args[0].sender);
                        row.element = args[0].element;
                        row.counter = args[0].isCounter;
                        unit = source;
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
                row.index = uint(session.next);
                session.next = row.index + 1;
                history.push(row);
                if (history.length > 500) history.shift();
                process(row, unit);
                if (actor || results.length)
                    session.pending = {actor:actor, move:move, results:results};
            } catch (error:Error) {
                log("Combat " + kind + ": " + error);
                throw error;
            }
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
            item = {unit:unit, name:label(unit), damage:0, healing:0, hits:0, effects:[], positions:{}};
            results.push(item);
            return item;
        }

        // Selection, animation, cast and individual hits can all describe one action.
        // Keep the first announcement across reloads until the game advances.
        private function begin(unit:Object, name:String = null, counter:Boolean = false):void {
            if (actor || !unit) return;
            // Weather and summons can send hits via synthetic PlayerWeather/WeatherFoe units.
            if (battle.players.indexOf(unit) < 0 && battle.foes.indexOf(unit) < 0) return;
            actor = label(unit);
            move = name;
            var line:String = name ? locale.format("combat.uses", actor, name) : locale.format("combat.attacks", actor);
            if (counter || battle.counter || battle.foeCounter || globals.counter)
                line = locale.text("combat.counter") + ". " + line;
            announce(line);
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
                    var lineup:Array = [strings.getMenusFile().wave + " " + row.wave];
                    for each (var foe:Object in battle.foes)
                        if (foe && !foe.dead) lineup.push(locale.format("combat.joins", label(foe)));
                    announce(lineup.join(". "));
                    return;
                case "reinforcement":
                    if (unit) announce(locale.format("combat.joins", label(unit)));
                    return;
                case "select":
                    if (row.move) begin(battle.currentPlayer, row.move);
                    return;
                case "skill":
                case "item":
                    begin(unit, row.move);
                    return;
                case "animation":
                    if (!unit) return;
                    if (row.move == "die" || row.move == "revive") {
                        result(unit).life = locale.text(row.move == "die" ? "combat.defeated" : "combat.revived");
                    } else if (unit == skills.user && /^(attack|special|shoot)/.test(row.move)) {
                        begin(unit);
                    }
                    return;
                case "cast":
                    // A generic magic animation doesn't identify the spell. The cast
                    // supplies its movie class before the spell starts playing.
                    if (actor) return;
                    for each (var spell:Object in spells.ALL_SPELLS) {
                        if (spell && spell.MC == row.move && spell.name) {
                            begin(unit, spell.name);
                            return;
                        }
                    }
                    begin(unit);
                    return;
                case "sendHit":
                    if (unit == skills.user) begin(unit, null, row.counter);
                    return;
                case "hit":
                    if (!actor && row.actor && row.actor == unitId(skills.user) && skills.user != unit)
                        begin(skills.user, null, row.counter);
                    result(unit);
                    return;
                case "hitResolved":
                    if (row.dead) result(unit).life = locale.text("combat.defeated");
                    return;
                case "heal":
                    result(unit).beforeHeal = row.hp;
                    return;
                case "healResolved":
                    item = result(unit);
                    if ("beforeHeal" in item) {
                        item.healing += Math.max(0, row.hp - item.beforeHeal);
                        item.resolvedHeal = true;
                        delete item.beforeHeal;
                    }
                    return;
                case "display":
                    // Foes.scan emits SCAN once per newly recorded type, before the bars refresh.
                    if (row.style == damageNumber.SCAN) {
                        if (!details.revealedName(unit)) result(unit).scanned = true;
                        return;
                    }
                    // Status and buff displays also call displayDamage. Handle them only once.
                    if ([1,2,4,7,8,9].indexOf(row.style) < 0) return;
                    item = result(unit);
                    if (row.style == 2) {
                        if (!item.resolvedHeal) item.healing += Math.abs(row.amount);
                        item.resolvedHeal = false;
                    }
                    else if (row.style == 4) effect = locale.text("combat.miss");
                    else {
                        item.damage += row.amount;
                        item.hits++;
                        if (row.style == 7 || row.style == 8)
                            effect = locale.text(row.style == 7 ? "combat.strong" : "combat.weak");
                    }
                    break;
                case "buff":
                    item = result(unit);
                    effect = details.effect(row.effect, true) + " " + (row.value > 0 ? "+" : "") + row.value + "%";
                    break;
                case "status":
                    item = result(unit);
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
            // A multi-hit spell can increase the same condition several times.
            var key:String = row.effect ? row.kind + "." + row.effect : "display." + row.style;
            if (key in item.positions) item.effects[item.positions[key]] = effect;
            else if (item.effects.indexOf(effect) < 0) {
                item.positions[key] = item.effects.length;
                item.effects.push(effect);
            }
        }

        public function announce(message:String):void {
            // Only plain data crosses reloads. Preserve the names visible at the time.
            entries.push({id:"event." + entries.length, role:"text", label:message, value:""});
            speak(message, !queued);
            queued = true;
        }

        public function flush(finished:Boolean = true):void {
            // Tutorial dialogue can open between selection and the first hit.
            if (finished) {
                session.pending = null;
                actor = move = null;
            }
            var lines:Array = [];
            for each (var item:Object in results) {
                if (item.scanned) {
                    var revealed:String = details.revealedName(item.unit);
                    if (revealed) lines.push(locale.format("combat.scanned", revealed));
                }
                var parts:Array = [];
                if (item.hits) parts.push(locale.format("combat.damage", String(item.damage)));
                if (item.hits > 1) parts.push(locale.format("combat.hits", String(item.hits)));
                if (item.healing) parts.push(locale.format("combat.healed", String(item.healing)));
                parts = parts.concat(item.effects);
                if (item.life) parts.push(item.life);
                if (parts.length) lines.push(item.name + ", " + parts.join(", "));
            }
            results.length = 0;
            if (lines.length) announce(lines.join(". "));
        }

        public function clear():void {
            entries.length = 0;
            session.pending = null;
            actor = move = null;
            queued = idle = false;
            results.length = 0;
        }
    }
}
