#!/usr/bin/env python3
"""Round 39/41: APT publish automation sync tests.

Static checks on publish-apt.yml (automation trigger, skip gates, metadata
generation) and behavioural tests of port/apt/apt_should_publish.sh (site
freshness check compares the generated Packages index with the live one).
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
WORKFLOW = ROOT / ".github" / "workflows" / "publish-apt.yml"
SCRIPT = ROOT / "port" / "apt" / "apt_should_publish.sh"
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


def load_on(doc):
    return doc[True] if True in doc else doc["on"]


wf = yaml.safe_load(WORKFLOW.read_text())
on = load_on(wf)
jobs = wf["jobs"]
pub = jobs["publish"]
deploy = jobs["deploy"]
steps = {s.get("name"): s for s in pub["steps"]}
step_names = [s.get("name") for s in pub["steps"]]

# --- triggers -------------------------------------------------------------
check("P1 workflow_run on Publish Pre-release (completed)",
      on.get("workflow_run", {}).get("workflows") == ["Publish Pre-release"]
      and on["workflow_run"].get("types") == ["completed"],
      str(on.get("workflow_run")))
check("P1b release:published + workflow_dispatch retained",
      on.get("release", {}).get("types") == ["published"]
      and "workflow_dispatch" in on
      and "release_tag" in on["workflow_dispatch"].get("inputs", {}))
pr = yaml.safe_load((ROOT / ".github" / "workflows" / "publish-release.yml").read_text())
pre_on = load_on(pr)
check("P1c no workflow_run cycle (publisher does not watch Publish APT)",
      "Publish APT repository" not in pre_on.get("workflow_run", {}).get("workflows", []))

# --- workflow_run gating --------------------------------------------------
pub_if = pub.get("if", "")
check("P2 workflow_run only on successful default-branch publisher run",
      "github.event.workflow_run.conclusion == 'success'" in pub_if
      and "github.event.workflow_run.head_branch == github.event.repository.default_branch" in pub_if
      and "github.event_name != 'workflow_run'" in pub_if,
      pub_if)

# --- idempotent skip ------------------------------------------------------
stage = steps["Stage deb into the pool"]
check("P3 stage step exposes version+sha outputs",
      "version=" in stage["run"] and "sha=" in stage["run"]
      and "GITHUB_OUTPUT" in stage["run"])
build = steps["Build APT metadata and sign"]
check("P3b metadata step generates Packages via packages_entry.py (apt VersionHash fields)",
      "packages_entry.py" in build["run"]
      and "dists/stable/main/binary-aarch64/Packages" in build["run"]
      and build.get("if") is None,
      str(build.get("if")))
check("P3c freshness check runs AFTER metadata generation",
      step_names.index("Check whether the live site already matches")
      > step_names.index("Build APT metadata and sign"))
fresh = steps["Check whether the live site already matches"]
check("P4 freshness step compares generated Packages and sets skip output",
      "apt_should_publish.sh dists/stable/main/binary-aarch64/Packages" in fresh["run"]
      and 'echo "skip=true" >> "$GITHUB_OUTPUT"' in fresh["run"]
      and 'echo "skip=false" >> "$GITHUB_OUTPUT"' in fresh["run"],
      fresh["run"])
for n in ("Assemble Pages site", "Configure Pages", "Upload Pages artifact"):
    check(f"P4b {n} skipped when site is current",
          steps[n].get("if") == "steps.fresh.outputs.skip != 'true'",
          str(steps[n].get("if")))
check("P5 publish job exposes skip output",
      pub.get("outputs", {}).get("skip") == "${{ steps.fresh.outputs.skip }}",
      str(pub.get("outputs")))
check("P6 deploy only after a non-skipped successful publish",
      deploy.get("if") == "needs.publish.result == 'success' && needs.publish.outputs.skip != 'true'",
      str(deploy.get("if")))
check("P7 signing/Pages permissions unchanged",
      wf.get("permissions") == {"contents": "read", "actions": "read",
                                "pages": "write", "id-token": "write"},
      str(wf.get("permissions")))

# --- behavioural: apt_should_publish.sh ----------------------------------
tmp = Path(tempfile.mkdtemp(prefix="aptsite-"))
env = dict(os.environ, TMPDIR=str(tmp))
site = tmp / "Packages"
site.write_text(
    "Package: chromium-sandboxed\nVersion: 159.0.8154.58\n"
    "Installed-Size: 668520\nDepends: atk, zlib\n"
    "SHA256: " + "a" * 64 + "\n\n")
url = site.as_uri()


def run_should(local, target_url, title="A"):
    r = subprocess.run(["bash", str(SCRIPT), str(local), target_url],
                       capture_output=True, text=True, timeout=60, env=env)
    return r


same = tmp / "same-Packages"
same.write_text(site.read_text())
r = run_should(same, url)
check("A1 identical local/live Packages -> skip (exit 0)",
      r.returncode == 0 and "skip" in r.stdout, f"rc={r.returncode} out={r.stdout!r}")

diff = tmp / "diff-Packages"
diff.write_text(site.read_text().replace("159.0.8154.58", "160.0.0.1"))
r = run_should(diff, url)
check("A2 different local/live Packages -> publish (exit 1)", r.returncode == 1,
      f"rc={r.returncode} out={r.stdout!r}")

metadata_only = tmp / "metadata-Packages"
metadata_only.write_text(site.read_text().replace("Depends: atk, zlib", "Depends: atk"))
r = run_should(metadata_only, url)
check("A2b metadata-only difference -> publish (exit 1)", r.returncode == 1,
      f"rc={r.returncode} out={r.stdout!r}")

empty = tmp / "empty-Packages"
empty.write_text("")
r = run_should(same, empty.as_uri())
check("A3 empty live site -> publish (failure-safe, non-zero)", r.returncode != 0,
      f"rc={r.returncode} out={r.stdout!r}")

missing_local = tmp / "does-not-exist"
r = run_should(missing_local, url)
check("A4 missing local Packages file -> non-zero (fail-safe)", r.returncode == 3,
      f"rc={r.returncode} out={r.stdout!r}")

gone = (tmp / "no-such-site").as_uri()
r = run_should(same, gone)
check("A5 unreachable site -> publish (exit 2)", r.returncode == 2,
      f"rc={r.returncode} out={r.stdout!r}")

r = subprocess.run(["bash", str(SCRIPT)], capture_output=True, text=True, timeout=30, env=env)
check("A6 missing args -> non-zero (no accidental skip)", r.returncode != 0,
      f"rc={r.returncode}")

print(f"\nPUBLISH-APT PASS={PASS} FAIL={FAIL}")
sys.exit(1 if FAIL else 0)
