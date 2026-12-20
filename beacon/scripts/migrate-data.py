#!/usr/bin/env python3
"""Preview or copy legacy workspace data without deleting sources or replacing files."""
import argparse
import filecmp
import os
import shutil
import tempfile
from pathlib import Path

WORKSPACE = Path(__file__).resolve().parents[2]
SOURCES = {
    "knowledge": "docs/knowledge",
    "docs/usage-events.tsv": ".beacon/usage-events.tsv",
    "docs/audit.log": ".beacon/audit.log",
    "docs/local": ".beacon/local",
}


def validate(path):
    for part in (path, *path.parents):
        if part == WORKSPACE:
            break
        if part.is_symlink():
            raise SystemExit(f"Review symbolic link before migration: {part}")
        if part != path and part.exists() and not part.is_dir():
            raise SystemExit(f"Expected directory: {part}")


def plan():
    for old, new in SOURCES.items():
        root = WORKSPACE / old
        validate(root)
        if not root.exists():
            continue
        for src in [root, *sorted(root.rglob("*"))]:
            validate(src)
            dst = WORKSPACE / new / src.relative_to(root)
            validate(dst)
            if src.is_dir():
                if dst.exists() and not dst.is_dir():
                    raise SystemExit(f"Directory collision: {dst}")
                continue
            if not src.is_file():
                raise SystemExit(f"Unsupported file: {src}")
            if dst.exists():
                if not dst.is_file() or not filecmp.cmp(src, dst, shallow=False):
                    raise SystemExit(f"Resolve differences before copying: {src} and {dst}")
                continue
            yield src, dst


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    changes = list(plan())  # Check every destination before the first write.
    for src, dst in changes:
        print(f"{src.relative_to(WORKSPACE)} -> {dst.relative_to(WORKSPACE)}")
        if args.apply:
            dst.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.NamedTemporaryFile(dir=dst.parent) as temp:
                with src.open("rb") as data:
                    shutil.copyfileobj(data, temp)
                temp.flush()
                os.link(temp.name, dst)  # Atomic publication without replacement.
    print(f"{len(changes)} files {'copied' if args.apply else 'pending'}")


if __name__ == "__main__":
    main()
