#!/usr/bin/env python3
"""Round 39: APT publish automation sync tests.

Static checks on publish-apt.yml (automation trigger + idempotent skip gates)
and behavioural tests of port/apt/apt_should_publish.sh (site freshness check).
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
fresh = steps["Check whether the site already serves this release"]
check("P4 freshness step calls apt_should_publish.sh and sets skip output",
      "apt_should_publish.sh" in fresh["run"]
      and 'echo "skip=true" >> "$GITHUB_OUTPUT"' in fresh["run"]
      and 'echo "skip=false" >> "$GITHUB_OUTPUT"' in fresh["run"],
      fresh["run"])
for n in ("Build APT metadata and sign", "Assemble Pages site",
          "Configure Pages", "Upload Pages artifact"):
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
def run_should(ver, sha, url):
    return subprocess.run(["bash", str(SCRIPT), ver, sha, url],
                          capture_output=True, text=True, timeout=60)


tmp = Path(tempfile.mkdtemp(prefix="aptsite-"))
pkg = tmp / "Packages"
pkg.write_text(
    "Package: chromium-sandboxed\nVersion: 159.0.8154.58\n"
    "SHA256: " + "a" * 64 + "\n"
    "Package: chromium-sandboxed\nVersion: 158.0.8127.107\n"
    "SHA256: " + "b" * 64 + "\n")
url = pkg.as_uri()

r = run_should("159.0.8154.58", "a" * 64, url)
check("A1 matching version+sha -> skip (exit 0)", r.returncode == 0 and "skip" in r.stdout,
      f"rc={r.returncode} out={r.stdout!r}")

r = run_should("159.0.8154.58", "c" * 64, url)
check("A2 same version, different sha -> publish (non-zero)", r.returncode != 0,
      f"rc={r.returncode} out={r.stdout!r}")

r = run_should("160.0.0.1", "a" * 64, url)
check("A3 unknown version -> publish (non-zero)", r.returncode != 0,
      f"rc={r.returncode} out={r.stdout!r}")

r = run_should("158.0.8127.107", "b" * 64, url)
check("A4 older matching entry still skips (any served version)", r.returncode == 0,
      f"rc={r.returncode} out={r.stdout!r}")

empty = tmp / "empty-Packages"
empty.write_text("")
r = run_should("159.0.8154.58", "a" * 64, empty.as_uri())
check("A5 empty site -> publish (fail-safe)", r.returncode != 0,
      f"rc={r.returncode} out={r.stdout!r}")

missing = (tmp / "no-such-file").as_uri()
r = run_should("159.0.8154.58", "a" * 64, missing)
check("A6 unreachable site -> publish (fail-safe, exit 2)", r.returncode == 2,
      f"rc={r.returncode} out={r.stdout!r}")

r = subprocess.run(["bash", str(SCRIPT)], capture_output=True, text=True, timeout=30)
check("A7 missing args -> non-zero (no accidental skip)", r.returncode != 0,
      f"rc={r.returncode}")

print(f"\nPUBLISH-APT PASS={PASS} FAIL={FAIL}")
sys.exit(1 if FAIL else 0)
