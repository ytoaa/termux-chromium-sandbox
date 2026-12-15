#!/usr/bin/env python3
"""Emit one APT Packages stanza for a .deb.

apt's debListParser::VersionHash() hashes the control fields Installed-Size,
Depends, Pre-Depends, Conflicts, Breaks and Replaces. The index entry must
carry the same values as the installed dpkg status record; otherwise apt keeps
the repository version as a separate version node and treats the already
installed same version as perpetually upgradable (observed with
chromium-sandboxed 159.0.8154.58: `pkg up` wanted to re-download/reinstall the
same 164 MB deb on every run).

usage: packages_entry.py <deb> <pool-relative-Filename>
Prints one stanza (terminated by a blank line) to stdout.
"""
import hashlib
import os
import subprocess
import sys
import tempfile

# Fields used by apt's VersionHash, in a stable order.
IDENTITY_FIELDS = ("Installed-Size", "Pre-Depends", "Depends",
                   "Conflicts", "Breaks", "Replaces")
# Additional descriptive fields carried over from the deb control.
EXTRA_FIELDS = ("Maintainer", "Provides", "Multi-Arch", "Homepage")
REQUIRED = ("Package", "Version", "Architecture")


def read_control(deb):
    """Return {lowercase-field: value}; continuation lines are folded to one line."""
    with tempfile.TemporaryDirectory(prefix="pkgctrl-") as td:
        subprocess.run(["dpkg-deb", "-e", deb, td], check=True,
                       stdout=subprocess.DEVNULL)
        with open(os.path.join(td, "control"), encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    fields = {}
    cur = None
    for line in text.splitlines():
        if line[:1] in (" ", "\t"):
            if cur is not None:
                fields[cur] += " " + line.strip()
            continue
        if not line.strip():
            cur = None
            continue
        if ":" in line:
            key, value = line.split(":", 1)
            cur = key.strip().lower()
            fields[cur] = value.strip()
    return fields


def main():
    if len(sys.argv) != 3:
        print("usage: packages_entry.py <deb> <pool-relative-Filename>", file=sys.stderr)
        return 2
    deb, rel = sys.argv[1], sys.argv[2]
    f = read_control(deb)
    for key in REQUIRED:
        if key.lower() not in f:
            print(f"packages_entry: deb control lacks {key}", file=sys.stderr)
            return 1
    size = os.path.getsize(deb)
    with open(deb, "rb") as fh:
        sha = hashlib.sha256(fh.read()).hexdigest()

    out = [f"Package: {f['package']}",
           f"Version: {f['version']}",
           f"Architecture: {f['architecture']}"]
    for key in EXTRA_FIELDS + IDENTITY_FIELDS:
        if key.lower() in f:
            out.append(f"{key}: {f[key.lower()]}")
    out.append(f"Filename: {rel}")
    out.append(f"Size: {size}")
    out.append(f"SHA256: {sha}")
    out.append(f"Section: {f.get('section', 'x11')}")
    out.append(f"Priority: {f.get('priority', 'optional')}")
    out.append(f"Description: {f.get('description', 'Chromium with seccomp-only sandbox for Termux')}")
    sys.stdout.write("\n".join(out) + "\n\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
