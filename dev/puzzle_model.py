"""Static overworld model shared by push search and Rep dry runs."""
from collections import deque
from dataclasses import dataclass

DIRECTIONS = {"west": -1, "east": 1, "north": -20, "south": 20}
FACING = dict(zip(("left", "right", "up", "down"), DIRECTIONS))
# Route only on ordinary terrain. A transition, slide or trigger needs live verification.
SPECIAL = {41, 43, 44, 45, 50, 51, 52, 53, 58, 60, 61, 62, 63, 64, 65}


def xy(tile):
    return f"{tile % 20},{tile // 20}"


def adjacent(tile, delta):
    dest = tile + delta
    return 0 <= dest < 240 and abs(dest % 20 - tile % 20) <= 1


@dataclass(frozen=True)
class Push:
    index: int
    stand: int
    direction: str
    dest: int


class Board:
    def __init__(self, snapshot):
        self.data = snapshot
        self.grid = snapshot["grid"]
        self.blocks = [e for e in snapshot["entities"] if e["type"] == "push block"]
        self.start = tuple(e["tile"] for e in self.blocks)
        self.offsets = [tuple(c - e["tile"] for c in e["cells"]) for e in self.blocks]
        self.goals = set(snapshot["goals"])
        self.floor = {i for i, v in enumerate(self.grid) if v in (4, 8)}
        self.links = [[j for j in row if self.grid[j] not in SPECIAL]
                      for row in snapshot["links"]]
        self.static = {i for i, v in enumerate(self.grid) if v == 8} - set(self.occupied(self.start))

    def occupied(self, anchors):
        return {a + offset: i for i, a in enumerate(anchors) for offset in self.offsets[i]}

    def solved(self, occupied):
        return bool(self.goals) and all(t in occupied or t in self.static or self.grid[t] == 25
                                        for t in self.goals)

    def routes(self, player, occupied):
        previous = {player: None}
        queue = deque([player])
        while queue:
            source = queue.popleft()
            for dest in self.links[source]:
                if dest not in previous and dest not in occupied and dest not in self.static:
                    previous[dest] = source
                    queue.append(dest)
        return previous

    def pushes(self, anchors, occupied, reachable):
        for i, anchor in enumerate(anchors):
            block = self.blocks[i]
            if block["fixed"]:
                continue
            cells = [anchor + off for off in self.offsets[i]]
            for direction, d in DIRECTIONS.items():
                if any(not adjacent(t, d) or t+d not in self.floor or t+d in self.static
                       or occupied.get(t+d, i) != i for t in cells):
                    continue
                for t in cells:
                    stand = t-d
                    if adjacent(t, -d) and stand in reachable and self.grid[stand] != 60:
                        yield Push(i, stand, direction, anchor+d)

    def solve(self, target=None, limit=50000):
        if target is None and not self.goals:
            raise ValueError("No marked goals. Supply --reach X,Y for a passage puzzle.")
        initial = self.start, self.data["player"]
        queue = deque([initial])
        parent = {initial: None}
        seen = set()
        while queue:
            state = queue.popleft()
            anchors, player = state
            occupied = self.occupied(anchors)
            routes = self.routes(player, occupied)
            solved = self.solved(occupied)
            if (solved if target is None else target in routes):
                path = []
                while parent[state]:
                    state, push = parent[state]
                    path.append(push)
                return path[::-1]
            # Equivalent standing regions yield exactly the same legal pushes.
            key = anchors, sum(1 << t for t in routes)
            if key in seen or solved:
                continue
            seen.add(key)
            for push in self.pushes(anchors, occupied, routes):
                child = moved(anchors, push), push.stand
                if child not in parent:
                    if len(parent) >= limit:
                        raise ValueError(f"Search reached {limit} states. Narrow the goal or increase --limit.")
                    parent[child] = state, push
                    queue.append(child)
        raise ValueError("No solution using ordinary walking and push blocks in this snapshot.")

    def script(self, path, target):
        lines = ['name "Puzzle draft"', 'description "From the inspected layout."',
                 f'map {self.data["map"]}']
        for i in sorted({p.index for p in path}):
            name = self.blocks[i]["name"]
            if sum(e.get("name") == name for e in self.data["entities"]) != 1:
                raise ValueError(f"Ambiguous block name {name}")
            lines.append(f"assert-on {name} {xy(self.start[i])}")
        lines.append("start")
        for p in path:
            lines.extend([f"move {xy(p.stand)}", f"turn {p.direction}", "activate",
                          f'assert-on {self.blocks[p.index]["name"]} {xy(p.dest)}'])
        if target is not None:
            lines.append(f"move {xy(target)}")
        return "\n".join(lines + ["end"])


def moved(anchors, push):
    return anchors[:push.index] + (push.dest,) + anchors[push.index+1:]
