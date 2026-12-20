#!/usr/bin/env python3
"""Install workspace documents after validating all destinations."""
import argparse
import os
from pathlib import Path
import tempfile

BEACON = Path(__file__).resolve().parents[1]
ROOT = BEACON.parent
BEGIN = b"<!-- beacon:begin -->"
END = b"<!-- beacon:end -->"


def read_local(path):
    if path.is_symlink() or (path.exists() and not path.is_file()):
        raise SystemExit(f"Expected a regular file: {path}")
    return path.read_bytes() if path.exists() else None


def contract(path, old, body):
    block = BEGIN + b"\n" + body.rstrip(b"\n") + b"\n" + END
    if BEGIN not in old and END not in old:
        return block + b"\n"
    if old.count(BEGIN) != 1 or old.count(END) != 1 or old.index(END) < old.index(BEGIN):
        raise SystemExit(f"Check Beacon markers before installing: {path}")
    return old.split(BEGIN)[0] + block + old.split(END)[1]


def ignore_rules(old):
    rules = (BEACON / "templates/gitignore").read_bytes().splitlines()
    existing = set(old.splitlines())
    missing = [rule for rule in rules if rule not in existing]
    if not missing:
        return old
    prefix = b"\n" if old and not old.endswith(b"\n") else b""
    return old + prefix + b"\n# Beacon workspace\n" + b"\n".join(missing) + b"\n"


def replace(path, data):
    with tempfile.NamedTemporaryFile(dir=ROOT, delete=False) as tmp:
        tmp.write(data)
    try:
        if path.exists():
            os.chmod(tmp.name, path.stat().st_mode & 0o777)
        os.replace(tmp.name, path)
    finally:
        if os.path.exists(tmp.name):
            os.unlink(tmp.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--claude", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    sources = {"AGENTS.md": BEACON / "AGENTS.md",
               "CONTRIBUTING.md": BEACON / "CONTRIBUTING.md"}
    if args.claude:
        sources["CLAUDE.md"] = BEACON / "adapters/claude/CLAUDE.md"
    changes = {}
    for name, src in sources.items():
        path = ROOT / name
        old = read_local(path)
        data = src.read_bytes()
        if name == "AGENTS.md":
            data = data.replace(b"](../WORKSPACE.md)", b"](WORKSPACE.md)")
        if name != "CONTRIBUTING.md":
            data = contract(path, old or b"", data)
        if old != data:
            changes[path] = (old, data)

    ignore = ROOT / ".gitignore"
    old = read_local(ignore)
    new = ignore_rules(old or b"")
    if old != new:
        changes[ignore] = (old, new)

    backups = ROOT / ".beacon/backups"
    for directory in (backups.parent, backups):
        if directory.is_symlink() or (directory.exists() and not directory.is_dir()):
            raise SystemExit(f"Unsafe backup directory: {directory}")
    for path, (old, _) in changes.items():
        action = "create" if old is None else "back up and update"
        print(f"{'DRY: ' if args.dry_run else ''}{action} {path}")
    if args.dry_run or not changes:
        return

    # Finish all backups before replacing the first file.
    originals = {p: old for p, (old, _) in changes.items() if old is not None}
    if originals:
        backups.mkdir(mode=0o700, parents=True, exist_ok=True)
        folder = Path(tempfile.mkdtemp(prefix="install-", dir=backups))
        for path, data in originals.items():
            (folder / path.name).write_bytes(data)
        print(f"Backup: {folder}")
    for path, (_, data) in changes.items():
        replace(path, data)


if __name__ == "__main__":
    main()
