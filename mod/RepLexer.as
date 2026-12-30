package {
    // All offsets are UTF-16 indices in the original source, end exclusive.
    public final class RepLexer {
        public function RepLexer() {}
        public var tokens:Array = [];
        public var lines:Array = [];

        public function scan(source:String):void {
            tokens = [];
            lines = [];
            var offset:int = source.charAt(0) == "\uFEFF" ? 1 : 0;
            while (true) {
                var lf:int = source.indexOf("\n", offset);
                var end:int = lf < 0 ? source.length : lf;
                if (lf > offset && source.charAt(lf - 1) == "\r") end--;
                var line:String = source.substring(offset, end);
                lines.push(line);
                var before:int = tokens.length;
                scanLine(line, offset);
                if (tokens.length > before)
                    emit("nl", "", offset, line.length, lf < 0 ? end : lf + 1);
                if (lf < 0) break;
                offset = lf + 1;
            }
            emit("eof", "", offset, line.length, source.length);
        }

        private function emit(kind:String, raw:String, base:int, pos:int, end:int,
                              value:* = null, problem:String = null):void {
            tokens.push({kind:kind, raw:raw, value:value, problem:problem,
                         start:base + pos, end:end, line:lines.length, column:pos + 1});
        }

        private function scanLine(line:String, base:int):void {
            // The final alternative consumes a single unexpected character.
            var pattern:RegExp = /[ \t]+|[A-Za-z_][A-Za-z_0-9]*(?:-[A-Za-z]+)?|-?[0-9]+|--?[A-Za-z]+|==|!=|&&|\|\||[\s\S]/g;
            var match:Object;
            while ((match = pattern.exec(line)) != null) {
                var raw:String = match[0];
                var pos:int = match.index;
                var first:String = raw.charAt(0);
                if (first == "#") break;
                if (first == " " || first == "\t") continue;
                var end:int = base + pattern.lastIndex;
                if (first == '"') {
                    pattern.lastIndex = quoted(line, base, pos);
                } else if (/^[A-Za-z_]/.test(raw)) {
                    var lower:String = raw.toLowerCase();
                    if (raw.indexOf("-") < 0) emit("id", raw, base, pos, end, lower);
                    else if (lower == "assert-on" || lower == "assert-has" || lower == "has-item")
                        emit("keyword", raw, base, pos, end, lower);
                    else emit("bad", raw, base, pos, end, null, "Unexpected hyphen in a word.");
                } else if (/^-?[0-9]/.test(raw)) {
                    // Number represents all int32 values exactly. Never wrap on overflow.
                    var n:Number = Number(raw);
                    if (n < int.MIN_VALUE || n > int.MAX_VALUE)
                        emit("bad", raw, base, pos, end, null, "Expected a signed 32-bit integer.");
                    else emit("int", raw, base, pos, end, int(n));
                } else if (raw.toLowerCase() == "-q" || raw.toLowerCase() == "--queue") {
                    emit("flag", raw, base, pos, end);
                } else if (raw.length == 1 && "{}[](),.!".indexOf(raw) >= 0 ||
                           raw == "==" || raw == "!=" || raw == "&&" || raw == "||") {
                    emit(raw, raw, base, pos, end);
                } else {
                    emit("bad", raw, base, pos, end, null, "Expected a Rep token.");
                }
            }
        }

        private function quoted(line:String, base:int, pos:int):int {
            var value:String = "";
            var escapes:Object = {'"':'"', "\\":"\\", n:"\n", r:"\r", t:"\t"};
            var bad:int = -1;
            var i:int = pos + 1;
            while (i < line.length) {
                var c:String = line.charAt(i++);
                if (c == "\r") {
                    emit("bad", c, base, i - 1, base + i, null, "Use the escape \\r inside a string.");
                    return line.length;
                }
                if (c == '"') {
                    if (bad >= 0)
                        emit("bad", line.substr(bad, 2), base, bad, base + bad + 2, null,
                             'Expected an escape for quote, backslash, n, r or t.');
                    else emit("string", line.substring(pos, i), base, pos, base + i, value);
                    return i;
                }
                if (c == "\\") {
                    if (i == line.length) break;
                    c = line.charAt(i++);
                    if (!escapes.hasOwnProperty(c)) {
                        if (bad < 0) bad = i - 2;
                        continue;
                    }
                    c = escapes[c];
                }
                value += c;
            }
            emit("bad", line.substr(pos), base, pos, base + i, null,
                 "Expected a closing quote on the same line as this opening quote.");
            return i;
        }
    }
}
