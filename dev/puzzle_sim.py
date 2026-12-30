"""Evaluate the dev host's validated Rep syntax tree against a private board."""
import re

from puzzle_model import DIRECTIONS, FACING, adjacent, moved, xy


class Simulation:
    def __init__(self, board):
        self.board = board
        self.player = board.data["player"]
        self.face = FACING[board.data["facing"]]
        self.anchors = board.start
        self.occupied = board.occupied(self.anchors)
        self.trace = []
        self.line = 0

    def entity(self, name):
        if re.fullmatch(r"instance\d+", name):
            return None
        found = [e for e in self.board.data["entities"] if e.get("name") == name]
        if len(found) > 1:
            raise ValueError(f"Ambiguous target {name}")
        return found[0] if found else None

    def position(self, target):
        kind = target["kind"]
        if kind == "player":
            return self.player
        if kind == "entity":
            e = self.entity(target["name"])
            if not e:
                return None
            if e in self.board.blocks:
                return self.anchors[self.board.blocks.index(e)]
            return e["tile"]
        if kind == "tile":
            target = target["coords"]
        return target["y"] * 20 + target["x"]

    def routes(self):
        return self.board.routes(self.player, self.occupied)

    def evaluate(self, n):
        k = n["kind"]
        if k == "literal":
            return n["value"]
        if k == "coord":
            return self.position(n)
        if k == "exists":
            return self.position(n["target"]) is not None
        if k == "walkable":
            return self.position(n["target"]) in self.routes()
        if k in ("assert-has", "has-item"):
            return self.board.data["inventory"][n["item"]] >= n["amount"]
        if k == "!":
            return self.evaluate(n["operand"]) != bool(n["count"] % 2)
        if k in ("&&", "||"):
            return (all if k == "&&" else any)(self.evaluate(x) for x in n["terms"])
        if k in ("==", "!="):
            return (self.evaluate(n["left"]) == self.evaluate(n["right"])) == (k == "==")
        if k == "property":
            t = n["target"]
            pos = self.position(t)
            if pos is None:
                raise ValueError(f'Missing {t["name"]}')
            prop = n["path"][0]
            if prop == "coords":
                return pos if len(n["path"]) == 1 else (pos % 20 if n["path"][1] == "x" else pos // 20)
            if prop == "id":
                if pos in self.occupied:
                    return 8
                if pos in self.board.floor and pos not in self.board.static:
                    return 4
                return self.board.grid[pos]
            if prop == "flipped" and t["kind"] == "entity":
                e = self.entity(t["name"])
                if prop in e:
                    return e[prop]
            if prop in ("lit", "solved"):
                for e in self.board.data["entities"]:
                    if e["tile"] == pos and prop in e:
                        return e[prop]
            raise ValueError(f"Unavailable property {prop} at {xy(pos)}")
        raise ValueError(f"Unsupported expression {k}")

    def walk(self, dest, routes):
        if dest not in routes:
            raise ValueError(f"No ordinary route to {xy(dest)}")
        if dest != self.player:
            delta = dest - routes[dest]
            self.face = next(d for d, v in DIRECTIONS.items() if v == delta)
            self.player = dest

    def activate(self, target):
        if target and target["kind"] == "player":
            return
        if target:
            pos = self.position(target)
            if pos not in self.occupied:
                raise ValueError("Only ordinary push block interactions are modeled")
            i = self.occupied[pos]
            cells = [pos]
            if target["kind"] == "entity":
                cells = [pos + off for off in self.board.offsets[i]]
            routes = self.routes()
            distances = {}
            for tile, prev in routes.items():
                distances[tile] = 0 if prev is None else distances[prev]+1
            best = None
            for cell in cells:
                for direction, d in DIRECTIONS.items():
                    stand = cell-d
                    if stand not in routes or not adjacent(cell, -d) or self.board.grid[stand] == 60:
                        continue
                    cost = distances[stand]
                    if best is None or cost < best[0] or (cost == best[0] and direction != "south"):
                        best = cost, stand, direction
            if not best:
                raise ValueError("Cannot approach block")
            _, self.player, self.face = best
        if self.board.solved(self.occupied):
            raise ValueError("Cannot predict post-solve map changes")
        for push in self.board.pushes(self.anchors, self.occupied, {self.player}):
            if push.direction == self.face:
                self.anchors = moved(self.anchors, push)
                self.occupied = self.board.occupied(self.anchors)
                self.trace.append(f'{self.board.blocks[push.index]["name"]} -> {xy(push.dest)}')
                return
        raise ValueError(f"Blocked push or unsupported interaction at {xy(self.player)} facing {self.face}")

    def execute(self, statements):
        for n in statements:
            self.line = n["line"]
            k = n["kind"]
            if k == "branch":
                arm = n["otherwise"] or []
                for test in n["tests"]:
                    self.line = test["line"]
                    if self.evaluate(test["condition"]):
                        arm = test["body"]
                        break
                if self.execute(arm):
                    return True
            elif k == "exit":
                return True
            elif k == "fatal":
                raise ValueError(n["text"])
            elif k in ("speak", "wait"):
                continue
            elif k.startswith("assert"):
                if k == "assert-on":
                    ok = self.position(n["target"]) == self.position(n["coords"])
                else:
                    ok = self.evaluate(n["condition"] if k == "assert" else n)
                if not ok:
                    raise ValueError(n["message"] or f"{k} failed")
            elif k == "turn":
                self.face = n["direction"]
            elif k == "move":
                self.walk(self.position(n["target"]), self.routes())
            elif k == "step":
                for _ in range(n["amount"]):
                    dest = self.player + DIRECTIONS[n["direction"]]
                    if dest not in self.board.links[self.player] or dest in self.occupied or dest in self.board.static:
                        raise ValueError(f"Blocked or special step from {xy(self.player)}")
                    self.player, self.face = dest, n["direction"]
            elif k == "activate":
                self.activate(n["target"])
            else:
                raise ValueError(f"Unsupported statement {k}")
        return False

    def run(self, program):
        if program["header"]["map"] != self.board.data["map"]:
            raise ValueError("Rep map does not match the snapshot")
        try:
            exited = self.execute(program["preflight"]) or self.execute(program["actions"])
        except ValueError as exc:
            raise ValueError(f"Line {self.line}: {exc}") from exc
        return self.trace + [f'{"Exited" if exited else "Completed"} at {xy(self.player)} facing {self.face}']
