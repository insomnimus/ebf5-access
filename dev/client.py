"""Send one command to the local EBF5 development host."""
import argparse
import json
from pathlib import Path
import socket
import sys
from time import monotonic, sleep


def request(cmd, *, timeout=8, **args):
    with socket.create_connection(("127.0.0.1", 48551), timeout=timeout) as sock:
        sock.sendall((json.dumps(dict(cmd=cmd, **args)) + "\n").encode())
        with sock.makefile("rb") as stream:
            result = json.loads(stream.readline())
    if isinstance(result, dict) and "error" in result:
        raise RuntimeError(result["error"])
    return result


def wait(screen, timeout=10):
    """Wait for usable controls, not just Game.mode (also 'main menu' while loading)."""
    deadline = monotonic() + timeout
    last = "no reply"
    while monotonic() < deadline:
        try:
            status = request("status", timeout=max(0.01, deadline - monotonic()))
            last = "loading"
            if status["generation"] and not status["loading"]:
                if screen == "ready":
                    return status
                view = request("gui", timeout=max(0.01, deadline - monotonic()))
                last = view["screen"]
                if last == screen and (view["items"] or view.get("tab") or "overworld.north" in view["actions"]):
                    return view
        except (OSError, ValueError) as error:
            last = str(error)
        sleep(min(0.15, max(0, deadline - monotonic())))
    raise TimeoutError(f"Timed out waiting for {screen} (last observed {last})")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)
    for name in ("rep.status", "status", "state", "log", "reload", "quit", "gui", "screenshot"):
        sub.add_parser(name)
    rep = sub.add_parser("rep.load", help="Load a local Rep script without running it")
    rep.add_argument("file", type=Path)
    rep.add_argument("--verbosity", choices=("quiet", "default", "actions", "verbose"), default="default")
    sub.add_parser("input").add_argument("action")
    sub.add_parser("speech").add_argument("--since", type=int, default=0)
    sub.add_parser("events").add_argument("--since", type=int, default=0)
    say = sub.add_parser("say")
    say.add_argument("text")
    say.add_argument("--queue", action="store_true")
    until = sub.add_parser("wait")
    until.add_argument("screen")
    until.add_argument("--timeout", type=float, default=10)
    tree = sub.add_parser("tree")
    tree.add_argument("path", nargs="?", default=".")
    tree.add_argument("--depth", type=int, default=3)
    sub.add_parser("click").add_argument("path")
    key = sub.add_parser("key")
    key.add_argument("code", type=int)
    key.add_argument("--phase", choices=("tap", "down", "up"), default="tap")
    key.add_argument("--character", help="Character produced by the key on the active layout")
    key.add_argument("--ctrl", action="store_true")
    key.add_argument("--alt", action="store_true")
    key.add_argument("--shift", action="store_true")
    try:
        args = parser.parse_args()
        if args.cmd == "rep.load":
            result = request(args.cmd, filename=args.file.name, source=args.file.read_text(encoding="utf-8"),
                             verbosity=args.verbosity)
        elif args.cmd == "wait":
            result = wait(args.screen, args.timeout)
        else:
            result = request(**vars(args))
        sys.stdout.reconfigure(encoding="utf-8")
        print(json.dumps(result, indent=2, ensure_ascii=False))
    except (OSError, ValueError, RuntimeError) as error:
        sys.exit(f"Dev host: {error}")
