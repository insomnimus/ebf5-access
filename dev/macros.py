"""Check the installed macro panel on an idle English overworld with default bindings."""
from pathlib import Path
from tempfile import NamedTemporaryFile
from time import monotonic, sleep

from client import request, wait


def action(name):
    return request("input", action=name)


def focus(path):
    view = action("ui.first")
    for item in view["items"]:
        if item["id"].endswith("/" + path.name):
            assert view["items"][view["focused"]] == item
            return item["label"]
        view = action("ui.down")
    raise AssertionError(view)


def main():
    wait("overworld")
    for command in ("mod.open", "ui.down", "ui.activate", "ui.down", "ui.down", "ui.activate"):
        view = action(command)
    assert view["screen"] == "mod.macros"
    picker = action("ui.activate")
    assert [row["label"] for row in picker["items"]] == ["Quiet", "Default", "Verbose", "Debug"]
    level = picker["items"][picker["focused"]]
    action("ui.last" if picker["focused"] == 0 else "ui.first")
    assert action("ui.back")["items"][0]["value"] == level["label"]
    action("mod.open")
    number = request("state")["map"]
    other = 21 if number != 21 else 177
    fixtures = []

    def fixture(source, name, checks="", body="", room=number):
        folder = Path(".tools/dev/ebf5-access") / source / "macros" / str(room)
        folder.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile(dir=folder, suffix=".rep", delete=False, mode="w", encoding="utf-8") as f:
            path = Path(f.name)
            fixtures.append(path)
            f.write(f'name "{name}"\ndescription "Test"\nmap {room}\n{checks}\nstart\n{body}\nend\n')
        return path

    try:
        ready = fixture("factory", "Playback", body='wait 2000\nfatal "Unexpected continuation"')
        failed = fixture("user", "Blocked", 'speak "First"\nwait 50\nfatal "Second"')
        invalid = fixture("user", "Invalid", body="turn up")
        distant = fixture("user", "Elsewhere", room=other)
        done = fixture("user", "Finish")
        request("reload")
        wait("overworld")
        for path in fixtures:
            path.unlink()
        fixtures.clear()
        cursor = request("speech")["next"]
        request("key", code=77)
        view = wait("macro.available")
        opening = request("speech", since=cursor)["lines"][0]["text"]
        assert opening.startswith("Macros, Available, tab 1 of 3"), opening
        assert all(not row["id"].endswith((invalid.name, distant.name)) for row in view["items"])
        assert focus(ready) == "Playback, Ready: Test"
        deadline = monotonic() + 3
        while "Checking" in focus(failed):
            assert monotonic() < deadline
            sleep(.05)
        assert focus(failed) == "Blocked, Requirements not met: Test"
        assert not any(line["text"] in ("First", "Second") for line in request("speech", since=cursor)["lines"])
        cursor = request("speech")["next"]
        assert action("ui.activate")["screen"] == "macro.available"
        assert [(line["text"], line["interrupt"]) for line in request("speech", since=cursor)["lines"]] == [
            ("Macro requirements not met", True), ("First", False), ("Second", False)]
        action("tab.next")
        assert focus(ready) == request("state")["scanner"]["mapName"] + ", Playback: Test"
        assert focus(distant).endswith(", Elsewhere: Test")
        assert action("ui.activate")["screen"] == "macro.all"
        action("tab.next")
        focus(invalid)
        cursor = request("speech")["next"]
        action("ui.activate")
        assert invalid.name in request("speech", since=cursor)["lines"][0]["text"]
        cursor = request("speech")["next"]
        action("tab.1")
        returning = request("speech", since=cursor)["lines"][0]["text"]
        assert returning.startswith("Available, tab 1 of 3"), returning
        focus(ready)
        request("key", code=13)
        wait("overworld")
        assert request("rep.status")["verbosity"] == level["id"]
        cursor = request("speech")["next"]
        request("key", code=90)
        assert request("rep.status")["state"] == "cancelled"
        lines = request("speech", since=cursor)["lines"]
        assert lines[0]["text"] == "Macro cancelled" and lines[0]["interrupt"]
        assert lines[1]["text"] == request("state")["scanner"]["mapName"] and not lines[1]["interrupt"]
        action("overworld.macros")
        focus(done)
        action("ui.activate")
        assert request("rep.status")["state"] == "completed"
        print("Macro panel checks passed")
    finally:
        for path in fixtures:
            path.unlink(missing_ok=True)
        request("reload")
        wait("ready")


if __name__ == "__main__":
    main()
