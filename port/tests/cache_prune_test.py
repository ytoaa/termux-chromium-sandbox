#!/usr/bin/env python3
"""Unit tests for port/cache_prune.sh (cache budget guard + auto-prune).

Runs the real script against a mocked `gh` on PATH with a mutable cache-state
file. Covers: superseded-generation pruning, 0-byte removal, the >9 GB lineage
eviction, the in-progress-build guard, and the no-op case.
"""
import json
import os
import shutil
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE.parent / "cache_prune.sh"

MOCK_GH = r'''#!/usr/bin/env bash
set -uo pipefail
STATE="${MOCK_STATE:?}"
args=("$@")
jqexpr=""
for ((k=0;k<${#args[@]};k++)); do
  if [ "${args[k]}" = "--jq" ]; then jqexpr="${args[k+1]:-}"; fi
done
if [ "${1:-}" = "api" ] && [ "${2:-}" = "-X" ] && [ "${3:-}" = "DELETE" ]; then
  id=${4##*/}
  python3 - "$STATE" "$id" <<'PY'
import json,sys
p,i=sys.argv[1],int(sys.argv[2])
d=json.load(open(p)); d['actions_caches']=[c for c in d['actions_caches'] if c['id']!=i]
d['total_count']=len(d['actions_caches']); json.dump(d,open(p,'w'))
PY
  exit 0
fi
case "$*" in
  *"/actions/caches?per_page=100"*) out=$(cat "$STATE") ;;
  *"/actions/runs?status=in_progress"*) out="${MOCK_RUNS:-{\"workflow_runs\":[]\}}" ;;
  *"/jobs"*) out="${MOCK_JOBS:-{\"jobs\":[]\}}" ;;
  *"issue list"*) out="${MOCK_ISSUES:-[]}" ;;
  *"issue create"*) echo "MOCK-ISSUE-CREATE $*" >> "$MOCK_LOG"; out='{}' ;;
  *"issue comment"*) echo "MOCK-ISSUE-COMMENT $*" >> "$MOCK_LOG"; out='{}' ;;
  *"issue close"*) echo "MOCK-ISSUE-CLOSE $*" >> "$MOCK_LOG"; out='{}' ;;
  *) out='{}' ;;
esac
if [ -n "$jqexpr" ]; then printf '%s' "$out" | jq -r "$jqexpr"; else printf '%s' "$out"; fi
'''


def sha(tag: str) -> str:
    return (tag * 40)[:40]


def entry(prefix: str, tag: str, run_id: int, size_mb: int):
    return {
        "id": run_id,
        "key": f"{prefix}-{sha(tag)}-{run_id}",
        "size_in_bytes": size_mb * 1000000,
        "ref": "refs/heads/main",
    }


OLD_POOL = [
    {"id": 10792004012, "key": "7.0.0-1020-azure-deadbeef", "size_in_bytes": 0},
    entry("chromium-sccache-aarch64", "a", 11418714942, 2178),
    entry("chromium-sccache-aarch64", "b", 11559829247, 2441),
    entry("chromium-sccache-aarch64", "c", 11555352265, 2441),
    entry("chromium-sccache-aarch64", "d", 11628454364, 2441),
    entry("chromium-srccache-aarch64-v2", "s1", 11559846376, 1024),
    entry("chromium-srccache-aarch64-v2", "s2", 11628459653, 1024),
    entry("chromium-srccache-aarch64-v2", "s3", 11555359011, 1024),
    entry("termux-depcache-aarch64", "s1", 11559809239, 433),
    entry("termux-depcache-aarch64", "s2", 11628439790, 433),
    entry("termux-depcache-aarch64", "s3", 11555340618, 433),
]

# same lineage twice: older run must be dropped by pass 1
DUP_POOL = [
    entry("chromium-sccache-aarch64", "x", 20000000000, 1000),
    entry("chromium-sccache-aarch64", "x", 20000000001, 1000),
    entry("termux-depcache-aarch64", "y", 19999999999, 400),
    entry("termux-depcache-aarch64", "y", 20000000002, 400),
]


class CachePruneTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="cache-prune-"))
        bindir = self.tmp / "bin"
        bindir.mkdir()
        gh = bindir / "gh"
        gh.write_text(MOCK_GH)
        gh.chmod(0o755)
        self.env = dict(os.environ)
        self.env["PATH"] = f"{bindir}:{self.env['PATH']}"
        self.env["GITHUB_REPOSITORY"] = "o/r"
        self.env["GITHUB_RUN_ID"] = "999999"
        self.env["MOCK_STATE"] = str(self.tmp / "state.json")
        self.env["MOCK_LOG"] = str(self.tmp / "mock.log")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_script(self, pool, runs=None, jobs=None, issues=None):
        (self.tmp / "state.json").write_text(json.dumps({"total_count": len(pool), "actions_caches": pool}))
        if runs is not None:
            self.env["MOCK_RUNS"] = json.dumps({"workflow_runs": runs})
        if jobs is not None:
            self.env["MOCK_JOBS"] = json.dumps({"jobs": jobs})
        if issues is not None:
            self.env["MOCK_ISSUES"] = json.dumps(issues)
        r = subprocess.run(["bash", str(SCRIPT)], capture_output=True, text=True,
                           timeout=120, env=self.env)
        self.assertEqual(r.returncode, 0, r.stderr)
        state = json.loads((self.tmp / "state.json").read_text())
        return r.stdout, state

    def test_zero_byte_and_old_pool(self):
        out, state = self.run_script(OLD_POOL)
        keys = {c["key"] for c in state["actions_caches"]}
        ids = {c["id"] for c in state["actions_caches"]}
        self.assertNotIn(10792004012, ids)          # 0-byte dropped
        self.assertIn(11628454364, ids)             # newest sccache kept
        self.assertIn(11559829247, ids)             # 2nd newest lineage kept
        self.assertNotIn(11418714942, ids)          # older lineages evicted (>9GB)
        self.assertNotIn(11555352265, ids)
        self.assertEqual(len(state["actions_caches"]), 6, out)
        self.assertIn("pass 2: deleted=5", out)

    def test_superseded_generation_is_dropped(self):
        out, state = self.run_script(DUP_POOL)
        ids = {c["id"] for c in state["actions_caches"]}
        self.assertNotIn(20000000000, ids)          # older sccache run
        self.assertNotIn(19999999999, ids)          # older depcache run
        self.assertIn(20000000001, ids)
        self.assertIn(20000000002, ids)
        self.assertIn("pass 1: deleted=2", out)
        self.assertIn("pass 2 skipped", out)        # under 9 GB

    def test_eviction_skipped_while_a_build_runs(self):
        out, state = self.run_script(OLD_POOL, runs=[{"id": 123456, "status": "in_progress"}])
        self.assertEqual(len(state["actions_caches"]), 10, out)  # only 0-byte dropped
        self.assertIn("other_active=1", out)

    def test_noop_on_healthy_pool(self):
        healthy = [entry("chromium-sccache-aarch64", "d", 11628454364, 2441),
                   entry("chromium-srccache-aarch64-v2", "s2", 11628459653, 1024),
                   entry("termux-depcache-aarch64", "s2", 11628439790, 433)]
        out, state = self.run_script(healthy, issues=[])
        self.assertEqual(len(state["actions_caches"]), 3, out)
        self.assertIn("deleted=0", out)


if __name__ == "__main__":
    unittest.main(verbosity=2)
