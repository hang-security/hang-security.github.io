#!/usr/bin/env python3
"""Audit tracked Git history for private intake artifacts and known private data."""
import argparse
import hashlib
import re
import subprocess
from pathlib import Path

PRIVATE_DIRS = {".private", "attachments", ".runtime", "scratch", "review", "artifacts", "shared", "library-files"}
SECRET = re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AKIA[A-Z0-9]{16}")
CONTACT = re.compile(rb"(?<![\w./-])(?:\+?86[ -]?)?1[3-9]\d{9}(?![\w./-])")


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, check=True).stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--known-values", type=Path, help="Private local file with one sensitive value per line.")
    parser.add_argument("--private-file", action="append", type=Path, default=[],
                        help="Compare this private file's SHA-256 against the complete tracked history.")
    args = parser.parse_args()
    values = args.known_values.read_bytes().splitlines() if args.known_values else []
    private_hashes = {hashlib.sha256(path.read_bytes()).digest() for path in args.private_file}
    roots = set(git("log", "--all", "--format=%T").splitlines())
    if not roots:
        parser.error("No Git history to audit.")
    objects = {}
    findings = set()
    for root in roots:
        for record in git("ls-tree", "-r", "-z", root.decode()).split(b"\0"):
            if not record:
                continue
            metadata, name = record.split(b"\t", 1)
            _, kind, oid = metadata.split()
            path = Path(name.decode(errors="replace"))
            if PRIVATE_DIRS.intersection(part.casefold() for part in path.parts) or re.search(
                r"中文简历|(?:^|[-_. ])(?:raw|private)[-_. ]?(?:cv|resume)", path.name, re.I
            ):
                findings.add(("private material path", path.as_posix()))
            if kind == b"blob":
                objects.setdefault(oid.decode(), set()).add(path.as_posix())

    for oid, paths in objects.items():
        blob = git("cat-file", "blob", oid)
        for path in paths:
            if any(value and value in blob for value in values) or hashlib.sha256(blob).digest() in private_hashes:
                findings.add(("matches known private data", path))
            if path != "tools/audit_history.py" and SECRET.search(blob):
                findings.add(("possible credential", path))
            if "\0" not in blob[:4096].decode(errors="replace") and path.startswith(("_data/", "_bibliography/", "assets/")):
                if CONTACT.search(blob):
                    findings.add(("possible personal telephone number", path))

    for reason, path in sorted(findings):
        print(f"Review Git history: {reason}: {path}")
    print(f"Scanned {len(roots)} Git trees and {len(objects)} distinct blobs. Findings: {len(findings)}.")
    return bool(findings)


if __name__ == "__main__":
    raise SystemExit(main())
