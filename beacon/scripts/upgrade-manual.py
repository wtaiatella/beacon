#!/usr/bin/env python3
"""Verify an untracked Beacon tree against upstream before replacing it."""
import argparse
import filecmp
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

SOURCE = Path("beacon")
LOCAL = Path(".beacon")
BACKUPS = LOCAL / "backups"
LOGS = {"usage-events.tsv", "audit.log", "local/.model-snapshot"}


def git(*args, **kwargs):
    return subprocess.check_output(["git", *args], **kwargs)


def manifest(rev):
    entries = {}
    for record in git("ls-tree", "-rz", rev, "--", "beacon").split(b"\0"):
        if not record:
            continue
        meta, path = record.split(b"\t", 1)
        mode, kind, oid = meta.decode().split()
        if mode not in ("100644", "100755") or kind != "blob":
            raise SystemExit(f"Unsupported upstream entry: {path!r}")
        entries[os.fsdecode(path)] = (mode, oid)
    return entries


def local_data(name):
    return (name in LOGS or name == ".upgrade-state" or
            (Path(name).parent == Path("models") and name.endswith(".yml")
             and name != "models/example.yml"))


def inspect():
    files, extras = {}, []
    if SOURCE.is_symlink() or not SOURCE.is_dir():
        raise SystemExit("Expected a local beacon/ directory")
    for path in SOURCE.rglob("*"):
        if path.is_symlink() or path.name == ".git":
            raise SystemExit(f"Refusing linked path or nested repository: {path}")
        if path.is_dir():
            continue
        if not path.is_file():
            raise SystemExit(f"Unexpected file type: {path}")
        name = str(path.relative_to(SOURCE))
        if local_data(name):
            extras.append(name)
        else:
            files[str(path)] = "100755" if path.stat().st_mode & 0o100 else "100644"
    ids = git("hash-object", "--no-filters", "--", *files).decode().splitlines()
    if not files or len(ids) != len(files):
        raise SystemExit("Cannot identify the installed Beacon files")
    return {path: (files[path], oid) for path, oid in zip(files, ids)}, extras


def verified_bootstrap(files):
    """Accept only a complete updater pair verified from a separate checkout."""
    scripts = Path(__file__).resolve().parent
    if scripts.samefile(SOURCE / "scripts"):
        return set()
    names = ["beacon/scripts/upgrade.sh", "beacon/scripts/upgrade-manual.py"]
    pair = [scripts / Path(name).name for name in names]
    if any(not path.is_file() or path.is_symlink() for path in pair):
        return set()
    ids = git("hash-object", "--no-filters", "--", *pair).decode().splitlines()
    expected = dict(zip(names, zip(("100755", "100644"), ids)))
    actual = {name: files.get(name) for name in names}
    if actual == expected:
        return set(names)
    # The pre-release updater copied before this recovery check was added.
    if actual == {names[0]: ("100755", "3168bbbaad656d2b406c0e839e58e156a63719bb"),
                  names[1]: ("100644", "42c7f0d79fd9ba90e2eb85b83abdf6a724dee293")}:
        return set(names)
    return set()


def identify(files, target, previous):
    # The target can already be installed after an interrupted IDE reinstall.
    candidates = [target]
    if previous:
        candidates.append(previous)
    else:
        candidates.extend(git("rev-list", target, "--", "beacon").decode().splitlines())
    closest = None
    bootstrap = verified_bootstrap(files)
    recovered = None
    for rev in dict.fromkeys(candidates):
        tree = manifest(rev)
        if files == tree:
            return rev, False
        delta = [p for p in files.keys() | tree.keys() if files.get(p) != tree.get(p)]
        if recovered is None and set(delta) <= bootstrap:
            recovered = rev
        if closest is None or len(delta) < len(closest):
            closest = delta
    if recovered:
        return recovered, True
    raise SystemExit("No exact upstream match. Local changes or missing history. "
                     "Review these paths before updating:\n" + "\n".join(sorted(closest)[:15]))


def apply(target, files, extras):
    for directory in (LOCAL, BACKUPS, LOCAL / "local"):
        if directory.is_symlink() or (directory.exists() and not directory.is_dir()):
            raise SystemExit(f"Unsafe local directory: {directory}")
    BACKUPS.mkdir(parents=True, exist_ok=True, mode=0o700)
    folder = Path(tempfile.mkdtemp(prefix="upgrade-", dir=BACKUPS)).resolve()
    print(f"Backup: {folder / SOURCE}", flush=True)
    # An independent temporary index keeps project staging and HEAD untouched.
    env = dict(os.environ, GIT_INDEX_FILE=str(folder / "index"))
    git("read-tree", target, env=env)
    new = folder / "incoming"
    git("checkout-index", "--stdin", "-z", "--prefix=" + str(new) + "/",
        input=b"".join(os.fsencode(p) + b"\0" for p in manifest(target)), env=env)
    (folder / "index").unlink()
    for name in extras:
        if name in LOGS:
            dest = LOCAL / name
            if dest.is_symlink():
                raise SystemExit(f"Refusing symlink: {dest}")
            if dest.exists():
                if not dest.is_file() or not filecmp.cmp(SOURCE / name, dest, shallow=False):
                    print(f"Preserving {dest}. Review the other version in {folder / SOURCE / name}.")
                continue
            dest.parent.mkdir(exist_ok=True)
            with dest.open("xb") as out, (SOURCE / name).open("rb") as src:
                shutil.copyfileobj(src, out)
        elif name != ".upgrade-state":
            dest = new / SOURCE / name
            dest.parent.mkdir(exist_ok=True, parents=True)
            if dest.exists():
                raise SystemExit(f"Local model collision: {name}")
            shutil.copy2(SOURCE / name, dest)
    if inspect() != (files, extras):
        raise SystemExit("Workspace changed during upgrade. Retry after reviewing local changes.")
    SOURCE.rename(folder / SOURCE)
    try:
        (new / SOURCE).rename(SOURCE)
    except OSError:
        (folder / SOURCE).rename(SOURCE)
        raise
    new.rmdir()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("target")
    parser.add_argument("previous")
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    files, extras = inspect()
    rev, recovered = identify(files, args.target, args.previous)
    if recovered:
        print(f"Verified copied updater pair. Remaining files match {rev}.")
        print("Apply will back up the installation and restore both scripts from upstream.")
    else:
        print(f"Manual installation matches upstream commit {rev}")
    for name in sorted(LOGS.intersection(extras)):
        print(f"Local data: beacon/{name} -> .beacon/{name} (existing files preserved)")
    if args.apply:
        if recovered or rev != args.target or LOGS.intersection(extras):
            apply(args.target, files, extras)
    else:
        print(git("diff", "--name-status", rev, args.target, "--", "beacon").decode(), end="")


if __name__ == "__main__":
    main()
