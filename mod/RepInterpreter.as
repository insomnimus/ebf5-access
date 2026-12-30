package {
    import flash.utils.getTimer;

    public final class RepInterpreter {
        private var io:RepHandles;
        private var locale:Localization;
        private var speak:Function;
        private var program:Object;
        private var errors:Array = [];
        private var review:int;
        private var level:String;
        private var state:String = "empty";
        private var checking:Boolean;
        private var preview:Boolean;
        private var installed:Boolean;

        private var single:Boolean;
        private var pc:Object;
        private var pending:String;
        private var started:uint;
        private var evaluating:Object;

        public function RepInterpreter(handles:RepHandles, language:Localization, announce:Function) {
            io = handles;
            locale = language;
            speak = announce;
        }

        public function get active():Boolean {
            return state == "running" || state == "paused" || state == "busy";
        }

        public function get waiting():Boolean { return pending != null; }
        public function get playingInstalled():Boolean { return active && installed; }

        public function parse(source:String, filename:String):Object {
            return new RepParser().parse(source, filename, io.knownItem);
        }

        public function load(source:String, filename:String = "<input>", verbosity:String = "actions"):void {
            loadParsed(parse(source, filename), verbosity);
        }

        private function loadParsed(result:Object, verbosity:String):void {
            if (active) throw new Error("Rep already running");
            if (ModConfig.MACRO_LEVELS.indexOf(verbosity) < 0) throw new Error("Invalid Rep verbosity");
            program = result.program;
            level = verbosity;
            errors = result.errors;
            review = 0;
            state = program ? "loaded" : "invalid";
            if (!program) speak(errors[0].message, true);
        }

        // Build continuations backwards. Empty arms and completed bodies jump
        // straight to the next visible unit without consuming an advance.
        private function link(list:Array, next:Object):Object {
            for (var i:int = list.length - 1; i >= 0; --i) {
                var node:Object = list[i];
                if (node.kind != "branch") {
                    next = {node:node, next:next};
                    continue;
                }
                var after:Object = next;
                if (node.otherwise) next = link(node.otherwise, after);
                for (var j:int = node.tests.length - 1; j >= 0; --j) {
                    var test:Object = node.tests[j];
                    next = {node:test, yes:link(test.body, after), next:next};
                }
            }
            return next;
        }

        public function startInstalled(parsed:Object, verbosity:String, previewOnly:Boolean = false):void {
            loadParsed(parsed, verbosity);
            installed = true;
            preview = previewOnly;
            begin(false, previewOnly);
        }

        public function start(stepping:Boolean = false, requirementsOnly:Boolean = false):void {
            if (active) throw new Error("Rep already running");
            installed = preview = false;
            begin(stepping, requirementsOnly);
        }

        private function begin(stepping:Boolean, requirementsOnly:Boolean):void {
            if (!program) {
                speak(errors.length ? errors[0].message : locale.text("rep.empty"), true);
                return;
            }
            errors = [];
            review = 0;
            checking = requirementsOnly;
            single = stepping;
            state = "running";
            try {
                io.bind(program.header.map);
                pc = link(program.preflight, checking ? null : link(program.actions, null));
                if (!preview) speak(program.header.name, true);
                boundary();
            } catch (e:Error) { fail(e.message); }
        }

        public function input(action:String):void {
            switch (action) {
                case "rep.run": case "rep.debug": case "rep.check":
                    if (!active) start(action == "rep.debug", action == "rep.check");
                    break;
                case "rep.advance": step(); break;
                case "rep.pause":
                    if (active) {
                        single = true;
                        if (!pending) state = "paused";
                    }
                    break;
                case "rep.resume":
                    if (active) {
                        single = false;
                        if (!pending) state = "running";
                    }
                    break;
                case "rep.cancel": cancel(); break;
                case "rep.error":
                    if (errors.length) {
                        speak(errors[review].message, true);
                        review = (review + 1) % errors.length;
                    }
                    break;
            }
        }

        public function step():Boolean {
            if (state == "paused") {
                state = "running";
                tick();
            }
            return !active;
        }

        public function cancel():void {
            if (active) finish("cancelled");
        }

        private function finish(outcome:String, message:String = null):void {
            state = outcome;
            pending = null;
            pc = evaluating = null;
            io.release();
            if (preview && !message) return;
            speak(message || locale.text("rep." + outcome), outcome == "failed" || outcome == "cancelled");
        }

        private function source(node:Object):String {
            return program.source.substring(node.start, node.end);
        }

        private function location(node:Object):Object {
            return {filename:program.filename, line:node.line, column:node.column,
                    start:node.start, end:node.end, excerpt:source(node), kind:node.kind};
        }

        public function inspect():Object {
            return {state:state, header:program ? program.header : null, verbosity:level,
                    next:pc ? location(pc.node) : null, pending:pending, errors:errors};
        }

        private function fail(reason:String, custom:String = null):void {
            var command:Object = pc ? pc.node : program.mapDeclaration;
            var detail:Object = location(evaluating || command);
            detail.command = source(command);
            detail.reason = reason;
            detail.message = program.filename + ", " + locale.format("rep.line", String(detail.line),
                String(detail.column)) + ". " + detail.excerpt + ". " + reason;
            errors.push(detail);
            finish("failed", custom || detail.message);
        }

        private function boundary():void {
            if (!active) return;
            if (!io.valid) cancel();
            else if (!pc) finish(checking ? "ready" : "completed");
            else state = single ? "paused" : "running";
        }

        public function tick():void {
            if (!active) return;
            try {
                if (!io.valid) { cancel(); return; }
                if (state == "paused") return;
                var node:Object = pc.node;
                if (pending) {
                    if (pending == "wait" ? uint(getTimer() - started) < node.milliseconds : !io.poll()) return;
                    pending = null;
                    pc = pc.next;
                } else {
                    traceUnit(node);
                    if (!active) return;
                    execute(node);
                    if (!active || pending) return;
                }
                boundary();
            } catch (e:Error) {
                if (active) fail(e.message);
            }
        }

        private function traceUnit(n:Object):void {
            if (preview || level == "quiet") return;
            if (level == "verbose") {
                speak(locale.format("rep.line", String(n.line), String(n.column)) + ". " + source(n), false);
                return;
            }
            var arg:String = "";
            switch (n.kind) {
                case "if": case "speak": case "fatal": return;
                case "turn": case "step":
                    arg = locale.text(n.direction);
                    break;
                case "assert": arg = source(n.condition); break;
                case "assert-on": arg = source(n.target) + " " + source(n.coords); break;
                case "assert-has": arg = n.item + " " + n.amount; break;
                case "wait": arg = String(n.milliseconds); break;
                case "move": case "activate": if (n.target) arg = source(n.target); break;
            }
            var summary:String = locale.format("rep." + n.kind, arg, n.kind == "step" ? String(n.amount) : "");
            speak(summary.replace(/\s+$/, ""), false);
        }

        private function execute(n:Object):void {
            switch (n.kind) {
                case "if":
                    pc = evaluate(n.condition) ? pc.yes : pc.next;
                    return;
                case "exit": finish("exited"); return;
                case "fatal": fail(n.text, n.text); return;
                case "speak": if (preview || level != "quiet") speak(n.text, !n.queue); break;
                case "assert":
                    if (!evaluate(n.condition)) { fail(locale.text("rep.failed"), n.message); return; }
                    break;
                case "assert-on":
                    var actual:Object = io.position(n.target);
                    if (!same(actual, n.coords)) {
                        fail(locale.format("rep.actual", actual ? actual.x + "," + actual.y : locale.text("rep.absent")), n.message);
                        return;
                    }
                    break;
                case "assert-has":
                    var count:int = io.quantity(n.item);
                    if (count < n.amount) {
                        fail(locale.format("rep.quantity", n.item, String(n.amount), String(count)), n.message);
                        return;
                    }
                    break;
                case "wait":
                    started = getTimer();
                    if (n.milliseconds) pending = "wait";
                    break;
                default:
                    if (!io.begin(n)) pending = n.kind;
            }
            if (!active) return;
            if (pending) state = "busy";
            else pc = pc.next;
        }

        private static function same(a:Object, b:Object):Boolean {
            return a && a.x == b.x && a.y == b.y;
        }

        // The parser has already checked operand types, including both sides
        // of short-circuited operators and every segment of a property path.
        private function evaluate(n:Object):* {
            evaluating = n;
            var result:*;
            switch (n.kind) {
                case "literal": result = n.value; break;
                case "coord": result = n; break;
                case "exists": result = io.position(n.target) != null; break;
                case "walkable": result = io.walkable(n.target); break;
                case "has-item": result = io.quantity(n.item) >= n.amount; break;
                case "property": result = io.property(n.target, n.path); break;
                case "!": result = evaluate(n.operand) != Boolean(n.count % 2); break;
                case "&&": case "||":
                    for each (var term:Object in n.terms) {
                        result = evaluate(term);
                        if (result == (n.kind == "||")) break;
                    }
                    break;
                case "==": case "!=":
                    var a:* = evaluate(n.left);
                    var b:* = evaluate(n.right);
                    result = (n.left.type == "coord" ? same(a, b) : a === b) == (n.kind == "==");
                    break;
                default: throw new Error("Invalid Rep expression");
            }
            evaluating = null;
            return result;
        }
    }
}
