#!/usr/bin/env python3
"""Round 41: Packages stanza generator tests.

Builds fixture .deb files with dpkg-deb and checks that the generated Packages
entry carries the deb control fields apt's VersionHash uses (Installed-Size,
Depends, Pre-Depends, Conflicts, Breaks, Replaces), plus Filename/Size/SHA256.
Missing those fields makes apt treat the repo version as distinct from the
installed dpkg-status version and re-offer the same version forever.
"""
import hashlib
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
TOOL = ROOT / "port" / "apt" / "packages_entry.py"
PASS = 0
FAIL = 0


def check(name, cond, extra=""):
    global PASS, FAIL
    if cond:
        PASS += 1
        print(f"PASS  [{name}]")
    else:
        FAIL += 1
        print(f"FAIL  [{name}] {extra}")


def build_deb(tmp: Path, control: str) -> Path:
    pkg = tmp / "fixture"
    (pkg / "DEBIAN").mkdir(parents=True)
    (pkg / "data").mkdir()
    (pkg / "DEBIAN" / "control").write_text(control)
    (pkg / "data" / "file.txt").write_text("x\n")
    for d in (pkg, pkg / "DEBIAN", pkg / "data"):
        os.chmod(d, 0o755)
    for f in (pkg / "DEBIAN" / "control", pkg / "data" / "file.txt"):
        os.chmod(f, 0o644)
    deb = tmp / "fixture.deb"
    subprocess.run(["dpkg-deb", "--build", str(pkg), str(deb)],
                   check=True, capture_output=True, text=True)
    return deb


def run_tool(deb, rel):
    return subprocess.run([sys.executable, str(TOOL), str(deb), rel],
                          capture_output=True, text=True, timeout=60)


def fields(stanza: str):
    out = {}
    for line in stanza.strip().splitlines():
        if ":" in line and not line.startswith(" "):
            k, v = line.split(":", 1)
            out[k.strip()] = v.strip()
    return out


FULL_CONTROL = """Package: chromium-sandboxed
Version: 9.9.9
Architecture: aarch64
Installed-Size: 668520
Maintainer: Test Maintainer <t@example.invalid>
Depends: atk, cups, dbus, fontconfig
Pre-Depends: baz
Conflicts: qux
Breaks: quux
Replaces: corge
Homepage: https://example.invalid
Description: Chromium web browser
"""

tmp = Path(tempfile.mkdtemp(prefix="pkgentry-"))
deb = build_deb(tmp, FULL_CONTROL)
rel = "pool/main/c/chromium-sandboxed/fixture.deb"
r = run_tool(deb, rel)
check("B1 generator exits 0", r.returncode == 0, r.stderr)
f = fields(r.stdout)
check("B2 control identity fields emitted (apt VersionHash)",
      f.get("Installed-Size") == "668520"
      and f.get("Depends") == "atk, cups, dbus, fontconfig"
      and f.get("Pre-Depends") == "baz"
      and f.get("Conflicts") == "qux"
      and f.get("Breaks") == "quux"
      and f.get("Replaces") == "corge",
      str({k: f.get(k) for k in ("Installed-Size", "Depends", "Pre-Depends", "Conflicts", "Breaks", "Replaces")}))
check("B3 package identity + repository fields",
      f.get("Package") == "chromium-sandboxed" and f.get("Version") == "9.9.9"
      and f.get("Architecture") == "aarch64" and f.get("Filename") == rel
      and f.get("Size") == str(os.path.getsize(deb))
      and f.get("SHA256") == hashlib.sha256(open(deb, "rb").read()).hexdigest(),
      str(f.get("Filename")))
check("B4 metadata carried (Maintainer/Homepage/Description), Description last",
      f.get("Maintainer") == "Test Maintainer <t@example.invalid>"
      and f.get("Homepage") == "https://example.invalid"
      and f.get("Description") == "Chromium web browser"
      and r.stdout.strip().splitlines()[-1].startswith("Description:"),
      r.stdout.strip().splitlines()[-1])
check("B5 stanza terminated by a blank line",
      r.stdout.endswith("\n\n"), repr(r.stdout[-6:]))

# folded Depends continuation -> single line with normalized whitespace
folded = FULL_CONTROL.replace("Depends: atk, cups, dbus, fontconfig",
                              "Depends: atk,\n cups,\n dbus, fontconfig")
tmp2 = Path(tempfile.mkdtemp(prefix="pkgentry2-"))
deb2 = build_deb(tmp2, folded)
r2 = run_tool(deb2, rel)
f2 = fields(r2.stdout)
check("B6 folded Depends continuation folded to one line",
      r2.returncode == 0 and f2.get("Depends") == "atk, cups, dbus, fontconfig",
      str(f2.get("Depends")))

# minimal control: no optional/identity fields, different package name
MIN_CONTROL = """Package: demo-pkg
Version: 1.2.3
Architecture: aarch64
Description: minimal package
"""
tmp3 = Path(tempfile.mkdtemp(prefix="pkgentry3-"))
deb3 = build_deb(tmp3, MIN_CONTROL)
r3 = run_tool(deb3, "pool/main/d/demo-pkg/demo-pkg_1.2.3_aarch64.deb")
f3 = fields(r3.stdout)
check("B7 minimal control emits Package from control + defaults, no empty fields",
      r3.returncode == 0 and f3.get("Package") == "demo-pkg"
      and f3.get("Version") == "1.2.3" and f3.get("Architecture") == "aarch64"
      and "Installed-Size" not in f3 and "Depends" not in f3
      and f3.get("Section") == "x11" and f3.get("Priority") == "optional"
      and f3.get("Description") == "minimal package",
      str(f3))

# unreadable/missing deb -> fail closed (dpkg-deb itself rejects incomplete control)
r4 = run_tool(tmp / "no-such.deb", "pool/main/b/broken/broken.deb")
check("B8 missing/unreadable deb -> non-zero (fail closed)", r4.returncode != 0,
      f"rc={r4.returncode} err={r4.stderr[-120:]!r}")

r5 = subprocess.run([sys.executable, str(TOOL)], capture_output=True, text=True, timeout=30)
check("B9 missing args -> non-zero", r5.returncode != 0, f"rc={r5.returncode}")

print(f"\nPACKAGES-ENTRY PASS={PASS} FAIL={FAIL}")
sys.exit(1 if FAIL else 0)
