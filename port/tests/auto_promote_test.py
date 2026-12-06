#!/usr/bin/env python3
"""Tests for port/auto_promote.py (automatic validated promotion, policy 2026-12-06)."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE.parent / "auto_promote.py"

BASE = {
    "validated": {"deb_version": "156.0.8078.47-4", "build_signature": "old"},
    "candidates": [{"ci_run": 1, "status": "BUILD_VERIFIED_CANDIDATE"}],
    "blocked": {},
    "history": [],
    "last_successful_build": {
        "status": "BUILD_VERIFIED_CANDIDATE",
        "upstream_version": "158.0.8127.107",
        "deb_version": "158.0.8127.107",
        "deb_sha256": "0d3150de" + "a" * 56,
        "signature": "9f848a6bc2478890",
        "port_sha": "a32d4dd57bd2709e",
        "termux_sha": "ca3b001a5d9485eb122fc4c7fee251abd90ca3b4",
        "ci_run": 47241534867,
    },
}


def run(state: dict):
    tmp = Path(tempfile.mkdtemp(prefix="promote-"))
    (tmp / "state.json").write_text(json.dumps(state))
    r = subprocess.run([sys.executable, str(TOOL), "--state", str(tmp / "state.json"),
                        "--out", str(tmp / "out.json"), "--now", "2026-12-06T00:00:00Z"],
                       capture_output=True, text=True, timeout=60)
    out = json.loads((tmp / "out.json").read_text()) if (tmp / "out.json").exists() else None
    return r, out


class AutoPromoteTest(unittest.TestCase):
    def test_promotes_verified_candidate(self):
        st = json.loads(json.dumps(BASE))
        r, out = run(st)
        self.assertEqual(r.returncode, 0, r.stderr)
        v = out["validated"]
        self.assertEqual(v["deb_version"], "158.0.8127.107")
        self.assertEqual(v["deb_sha256"], BASE["last_successful_build"]["deb_sha256"])
        self.assertEqual(v["build_signature"], "9f848a6bc2478890")
        self.assertEqual(v["ci_run"], 47241534867)
        self.assertIn("NO DEVICE TEST", v["note"])
        self.assertIn("AUTO-PROMOTED", v["note"])
        self.assertEqual(out["candidates"], BASE["candidates"])   # untouched
        self.assertEqual(out["last_successful_build"], BASE["last_successful_build"])
        self.assertTrue(any("auto_promotion" in h for h in out["history"]))

    def test_noop_when_already_promoted(self):
        st = json.loads(json.dumps(BASE))
        st["validated"]["build_signature"] = "9f848a6bc2478890"
        r, out = run(st)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("already promoted", r.stdout)
        self.assertEqual(out["validated"]["deb_version"], "156.0.8078.47-4")

    def test_noop_when_not_verified(self):
        st = json.loads(json.dumps(BASE))
        st["last_successful_build"]["status"] = "BUILD_FAILED"
        r, out = run(st)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("no verified candidate", r.stdout)

    def test_refuses_malformed_sha(self):
        st = json.loads(json.dumps(BASE))
        st["last_successful_build"]["deb_sha256"] = "deadbeef"
        r, _ = run(st)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("malformed", r.stderr)

    def test_refuses_missing_signature(self):
        st = json.loads(json.dumps(BASE))
        st["last_successful_build"]["signature"] = ""
        r, _ = run(st)
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("signature", r.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
