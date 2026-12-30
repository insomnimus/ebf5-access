package {
    public final class RepParser {
        public function RepParser() {}
        private var lexer:RepLexer;
        private var filename:String;
        private var items:Function;
        private var errors:Array;
        private var index:int;
        private var preflight:Boolean;
        private var depth:int;
        private var mapDeclaration:Object;

        // Pass a case-sensitive item catalog predicate when the game is available.
        public function parse(source:String, file:String = "<input>", knownItem:Function = null):Object {
            lexer = new RepLexer();
            lexer.scan(source);
            filename = file;
            items = knownItem;
            errors = [];
            index = depth = 0;
            var header:Object = readHeader();
            preflight = true;
            var checks:Array = statements();
            var start:Object = marker("start");
            preflight = false;
            var actions:Array = statements();
            var end:Object = marker("end");
            if (!at("eof")) report(token, "Expected only comments or whitespace after end.");
            errors.sortOn("start", Array.NUMERIC);
            return {errors:errors, program:errors.length ? null :
                {filename:file, source:source, header:header, mapDeclaration:mapDeclaration, preflight:checks,
                 start:start, actions:actions, end:end}};
        }

        private function get token():Object { return lexer.tokens[index]; }
        private function get previous():Object { return lexer.tokens[index - 1]; }
        private function at(kind:String):Boolean { return token.kind == kind; }
        private function word(s:String):Boolean {
            return (at("id") || at("keyword")) && token.value == s;
        }
        private function take():Object { return lexer.tokens[index++]; }
        private function accept(kind:String):Boolean {
            if (!at(kind)) return false;
            take();
            return true;
        }

        private function span(kind:String, first:Object):Object {
            return {kind:kind, line:first.line, column:first.column, start:first.start, end:previous.end, raw:first.raw};
        }

        private function location(t:Object):String {
            return "line " + t.line + ", column " + t.column;
        }

        private function report(t:Object, reason:String):void {
            var found:String = t.kind == "eof" ? "end of file" :
                               t.kind == "nl" ? "end of line" : JSON.stringify(t.raw);
            errors.push({filename:filename, line:t.line, column:t.column, start:t.start,
                         end:t.kind == "nl" ? t.start : t.end, excerpt:lexer.lines[t.line - 1],
                         token:found, message:filename + ", " + location(t) + ". " + reason + " Found " + found + "."});
        }

        private function fail(reason:String):void {
            report(token, token.problem || reason);
            throw new SyntaxError();
        }

        private function expect(kind:String, description:String):Object {
            if (!at(kind)) fail("Expected " + description + ".");
            return take();
        }

        private function close(kind:String, open:Object):void {
            expect(kind, kind + " to match " + open.raw + " at " + location(open));
        }

        private function noteOpening(open:Object):void {
            if (at("nl") || at("}") || at("{") || at("eof"))
                errors[errors.length - 1].message += " Opening " + open.raw + " at " + location(open) + ".";
        }

        private function space():void {
            if (previous.end == token.start && !at("nl") && !at("eof") && !at("}"))
                fail("Expected a space or tab before this argument.");
        }

        private function recover(inBlock:Boolean = false):void {
            while (!at("eof") && !at("nl") && !(inBlock && at("}"))) take();
            accept("nl");
        }

        private function readHeader():Object {
            var header:Object = {};
            var seen:Object = {};
            while (word("name") || word("description") || word("map")) {
                var field:Object = take();
                var key:String = field.value;
                if (seen[key]) report(field, "Duplicate " + key + ". First declared at " + location(seen[key]) + ".");
                else seen[key] = field;
                try {
                    space();
                    if (key == "map") {
                        header.map = integer("map number", 0);
                        mapDeclaration = span("map", field);
                    } else header[key] = text(key == "description");
                    expect("nl", "a line break after " + key);
                } catch (e:SyntaxError) { recover(); }
            }
            for each (key in ["name", "description", "map"])
                if (!seen[key]) report(token, "Expected a " + key + " header before statements.");
            return header;
        }

        private function marker(name:String):Object {
            if (!word(name)) {
                report(token, "Expected a top-level " + name + " line.");
                return null;
            }
            var first:Object = take();
            var node:Object = span(name, first);
            if (!accept("nl")) {
                report(token, "Expected a line break after " + name + ".");
                recover();
            }
            return node;
        }

        private function statements(inBlock:Boolean = false):Array {
            var list:Array = [];
            while (!at("eof") && !word("end") && !(inBlock && at("}"))) {
                if (word("start") && preflight) break;
                try {
                    list.push(word("if") ? branch() : command());
                    if ((word("end") || word("start") && preflight) && previous.kind == "nl") break;
                    if (inBlock && at("}")) break;
                    expect("nl", inBlock ? "a line break or }" : "a line break");
                } catch (e:SyntaxError) { recover(inBlock); }
            }
            return list;
        }

        private function branch():Object {
            var first:Object = token;
            var tests:Array = [];
            var fallback:Array = null;
            var begin:Object = first;
            while (true) {
                take(); // if
                var condition:Object = null;
                try {
                    if (!at("(") && !at("!")) space();
                    condition = expression();
                    requireBoolean(condition);
                } catch (e:SyntaxError) {
                    // A recognizable body can still be checked in its own scope.
                    while (!at("nl") && !at("eof") && !at("{") && !at("}")) take();
                    if (!at("{") && !(at("nl") && lexer.tokens[index + 1].kind == "{")) throw e;
                }
                var test:Object = span("if", begin);
                test.safe = true;
                test.condition = condition;
                test.body = body();
                tests.push(test);
                if (at("nl") && lexer.tokens[index + 1].kind == "id" &&
                    lexer.tokens[index + 1].value == "else") take();
                if (!word("else")) break;
                begin = take();
                if (!word("if")) {
                    fallback = body();
                    break;
                }
            }
            var node:Object = span("branch", first);
            node.tests = tests;
            node.otherwise = fallback;
            return node;
        }

        private function enter():void {
            if (depth >= 64) fail("Expected shallower nesting (maximum 64 levels).");
            depth++;
        }

        private function body():Array {
            if (at("nl") && lexer.tokens[index + 1].kind == "{") take();
            enter();
            try {
                var open:Object = expect("{", "{ to open the branch");
                accept("nl");
                var list:Array = statements(true);
                if (!accept("}")) report(token, "Expected } to match { at " + location(open) + ".");
            } finally { depth--; }
            return list;
        }

        private function integer(label:String, min:int = int.MIN_VALUE, max:int = int.MAX_VALUE):int {
            var t:Object = expect("int", label);
            if (t.value < min || t.value > max)
                report(t, "Expected " + label + " from " + min + " through " + max + ".");
            return t.value;
        }

        private function text(blank:Boolean = false):String {
            var t:Object = expect("string", "double-quoted text");
            if (!blank && !/\S/.test(t.value)) report(t, "Expected nonblank text.");
            return t.value;
        }

        private function coordinate():Object {
            var first:Object = token;
            var x:int = integer("a column", 0, 19);
            expect(",", "a comma between column and row");
            var y:int = integer("a row after the comma", 0, 11);
            var pair:Object = span("coord", first);
            pair.type = "coord";
            pair.x = x;
            pair.y = y;
            return pair;
        }

        private function reference():Object {
            var first:Object = expect("id", "an object name or tiles[column,row]");
            var ref:Object = span("entity", first);
            ref.name = first.raw;
            if (first.raw == "player") ref.kind = "player";
            if (first.raw == "tiles") {
                ref.kind = "tile";
                var open:Object = expect("[", "[ after tiles");
                try {
                    ref.coords = coordinate();
                } catch (e:SyntaxError) {
                    noteOpening(open);
                    throw e;
                }
                close("]", open);
                ref.end = previous.end;
            }
            return ref;
        }

        private function item(node:Object):void {
            space();
            var id:Object = expect("id", "an item ID");
            node.item = id.raw;
            if (items != null && !items(id.raw)) report(id, "Expected a known item ID with exact case.");
            node.amount = 1;
            if (at("int")) {
                space();
                node.amount = integer("an item quantity", 1);
            }
        }

        private function command():Object {
            if (!at("id") && !at("keyword")) fail("Expected a command or if.");
            var first:Object = take();
            var node:Object = span(first.value, first);
            // New commands require an explicit opt-in to run before start.
            node.safe = false;
            switch (node.kind) {
                case "move":
                    space();
                    node.target = coordinate();
                    break;
                case "step": case "turn":
                    space();
                    if (!word("north") && !word("south") && !word("east") && !word("west"))
                        fail("Expected north, east, south or west.");
                    node.direction = take().value;
                    if (node.kind == "step") {
                        node.amount = 1;
                        if (at("int")) {
                            space();
                            node.amount = integer("a step count", 0);
                        }
                    }
                    break;
                case "activate":
                    node.target = null;
                    if (at("int") || at("id")) {
                        space();
                        node.target = at("int") ? coordinate() : reference();
                    }
                    break;
                case "wait":
                    node.safe = true;
                    space();
                    node.milliseconds = integer("a wait duration in milliseconds", 0, 60000);
                    break;
                case "speak": case "fatal":
                    node.safe = true;
                    space();
                    if (node.kind == "speak") {
                        node.queue = accept("flag");
                        if (node.queue) space();
                    }
                    node.text = text();
                    break;
                case "assert":
                    node.safe = true;
                    space();
                    node.condition = group();
                    requireBoolean(node.condition);
                    break;
                case "assert-has":
                    node.safe = true;
                    item(node);
                    break;
                case "assert-on":
                    node.safe = true;
                    space();
                    node.target = reference();
                    space();
                    node.coords = coordinate();
                    break;
                case "exit":
                    node.safe = true;
                    break;
                default:
                    report(first, "Expected an executable Rep command or if.");
                    throw new SyntaxError();
            }
            if (node.kind.indexOf("assert") == 0) {
                node.message = null;
                if (at("string")) {
                    space();
                    node.message = text();
                }
            }
            if (preflight && !node.safe) {
                report(first, "Move this command after start. Commands that can change game state are unsafe in preflight.");
            }
            node.end = previous.end;
            return node;
        }

        private function requireBoolean(node:Object):Boolean {
            if (node.type && node.type != "bool")
                report(node, "Expected a Boolean expression, got " + node.type + ".");
            return node.type == "bool";
        }

        // Keep runs of the same operator flat for left-to-right short circuiting.
        private function expression(op:String = "||"):Object {
            var first:Object = token;
            var left:Object = op == "||" ? expression("&&") : equality();
            if (!at(op)) return left;
            requireBoolean(left);
            var terms:Array = [left];
            while (accept(op)) {
                var right:Object = op == "||" ? expression("&&") : equality();
                requireBoolean(right);
                terms.push(right);
            }
            var node:Object = span(op, first);
            node.type = "bool";
            node.terms = terms;
            return node;
        }

        private function negation():Object {
            var first:Object = token;
            var count:int = 0;
            while (accept("!")) count++;
            var operand:Object = atom();
            if (!count) return operand;
            var node:Object = span("!", first);
            node.type = requireBoolean(operand) ? "bool" : null;
            node.count = count;
            node.operand = operand;
            return node;
        }

        private function equality():Object {
            var first:Object = token;
            var left:Object = negation();
            if (!at("==") && !at("!=")) return left;
            var op:Object = take();
            var right:Object = negation();
            if (left.type && right.type && left.type != right.type)
                report(op, "Expected matching operand types, got " + left.type + " and " + right.type + ".");
            if (at("==") || at("!=")) fail("Comparisons cannot chain. Join separate comparisons with &&.");
            var node:Object = span(op.kind, first);
            node.type = "bool";
            node.left = left;
            node.right = right;
            return node;
        }

        private function group():Object {
            enter();
            try {
                var open:Object = expect("(", "(");
                try {
                    var result:Object = expression();
                } catch (e:SyntaxError) {
                    noteOpening(open);
                    throw e;
                }
                close(")", open);
            } finally { depth--; }
            return result;
        }

        private function atom():Object {
            var first:Object = token;
            if (at("(")) return group();
            if (at("int") && lexer.tokens[index + 1].kind == ",") return coordinate();
            var node:Object;
            if (at("int") || at("string") || word("true") || word("false")) {
                take();
                node = span("literal", first);
                node.type = first.kind == "id" ? "bool" : first.kind;
                node.value = node.type == "bool" ? first.value == "true" : first.value;
                return node;
            }
            if (word("exists") || word("walkable") || word("has-item")) {
                take();
                node = span(first.value, first);
                node.type = "bool";
                if (first.value == "has-item") item(node);
                else {
                    space();
                    node.target = first.value == "exists" ? reference() : coordinate();
                }
                node.end = previous.end;
                return node;
            }
            if (!at("id")) fail("Expected a literal, predicate, property or parenthesized expression.");
            var ref:Object = reference();
            var type:String = ref.kind;
            var path:Array = [];
            if (!at(".")) fail("Expected a property after the object name, such as .coords.");
            while (accept(".")) {
                var field:Object = expect("id", "a property name after the dot");
                path.push(field.raw);
                if (type) {
                    var next:String = propertyType(type, field.raw);
                    if (!next) report(field, "Expected a supported property of " + type + ".");
                    type = next;
                }
            }
            node = span("property", first);
            node.target = ref;
            node.path = path;
            node.type = type;
            return node;
        }

        private function propertyType(receiver:String, field:String):String {
            // The live world determines whether an entity is an ordinary switch
            // and whether a tile is a glow tile.
            switch (field) {
                case "coords":
                    if (receiver == "player" || receiver == "entity" || receiver == "tile") return "coord";
                    break;
                case "x": case "y": if (receiver == "coord") return "int"; break;
                case "id": if (receiver == "tile") return "int"; break;
                case "flipped": if (receiver == "entity") return "bool"; break;
                case "lit": case "solved": if (receiver == "tile") return "bool"; break;
            }
            return null;
        }
    }
}
