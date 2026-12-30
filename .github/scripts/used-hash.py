#!/usr/bin/env python3
"""Compute a deterministic fingerprint of the components WrtAfterAI actually uses.

Covered:
  - core build system / target / scripts / tools / toolchain
  - files/ overlay and package/wrtafterai/ (product layer)
  - .config and feeds.conf.default
  - Makefile + files/ of every package enabled in .config (core package/ and feeds/*/)

Excluded:
  - README / docs / other markdown files
  - packages not enabled in .config

Usage: python3 .github/scripts/used-hash.py [root] [--verbose]
"""
import hashlib
import os
import re
import sys

CORE_PREFIXES = (
    "Makefile", "rules.mk", ".config", "feeds.conf.default",
    "include/", "scripts/", "tools/", "toolchain/",
    "target/linux/x86/", "target/linux/generic/",
    "files/", "package/wrtafterai/",
)
CONFIG_RE = re.compile(r"^CONFIG_PACKAGE_([A-Za-z0-9_.-]+)=[ym]$")
SKIP_DIRS = {".git", "bin", "build_dir", "dl", "staging_dir", "tmp", "logs"}


def enabled_packages(root):
    cfg = os.path.join(root, ".config")
    if not os.path.isfile(cfg):
        return set()
    out = set()
    with open(cfg, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = CONFIG_RE.match(line.strip())
            if m:
                out.add(m.group(1))
    return out


def iter_files(base):
    for dirpath, dirnames, filenames in os.walk(base, followlinks=False):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for fn in filenames:
            yield os.path.join(dirpath, fn)


def file_hash(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def collect(root):
    """Return sorted [(relpath, sha256)] for all files that matter."""
    root = os.path.abspath(root)
    entries = {}
    for prefix in CORE_PREFIXES:
        p = os.path.join(root, prefix)
        if os.path.isfile(p):
            entries[prefix] = file_hash(p)
        elif os.path.isdir(p):
            for fp in iter_files(p):
                rel = os.path.relpath(fp, root).replace(os.sep, "/")
                entries[rel] = file_hash(fp)

    enabled = enabled_packages(root)
    pkg_dirs = set()
    for base in ("package", "feeds"):
        bpath = os.path.join(root, base)
        if not os.path.isdir(bpath):
            continue
        for dirpath, dirnames, filenames in os.walk(bpath, followlinks=False):
            dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
            if os.path.basename(dirpath) in enabled and "Makefile" in filenames:
                pkg_dirs.add(dirpath)

    for d in sorted(pkg_dirs):
        for fp in iter_files(d):
            rel = os.path.relpath(fp, root).replace(os.sep, "/")
            entries[rel] = file_hash(fp)
    return sorted(entries.items())


def digest(root):
    h = hashlib.sha256()
    for rel, value in collect(root):
        h.update(rel.encode("utf-8"))
        h.update(b"\0")
        h.update(value.encode("ascii"))
        h.update(b"\n")
    return h.hexdigest()


def main():
    root = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "."
    value = digest(root)
    print(value)
    if "--verbose" in sys.argv:
        print("tracked_files=%d" % len(collect(root)), file=sys.stderr)


if __name__ == "__main__":
    main()
