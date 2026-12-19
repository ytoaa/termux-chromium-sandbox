# REPORT-R42 — blocked 159.0.8154.107 build: retry attempt + timeout auto-retry fix (2026-12-19)

## State found
* Open issue **#68**: `[auto-build] Chromium 159.0.8154.107 revision 1 blocked
  (build, sig dbd3636325f4c012)` created 2026-12-17T10:15:36Z.
* **12-17 daily run `49989647782`** (06:10Z): build job failed at 10:14:31Z with
  `##[error]Process completed with exit code 124.` — the 240-minute build guard
  on a cold cache. No depcache/srccache existed for the pinned Termux SHA
  `17e86bdd…`; sccache restored from an older run; 15,622 compile requests
  executed; the step still hit `SCCACHE_PROFILE_BUILD_RC=124` at 14,400 s.
* The outcome job could not read the failed job's log: `gh api
  .../actions/jobs/154090537050/logs` refuses responses containing terminal
  escape sequences without `--allow-escape-sequences` (verified: rc=1 with
  exactly the error text quoted in issue #68; with the flag the log is
  5,388,781 bytes). `log_tail` became `log download failed (...)`, so the
  failure classified as `unknown` and became a permanent block instead of the
  designed single automatic `infra` retry.
* Even a successful download would have missed the error: `tail -c 4000` lands
  in post-job cleanup; the `##[error]` line is ~20 KB before the end.
* Cache warm: 12-17 run `50044566101` (head `dd9361`, chromium=host=
  159.0.8154.107) also hit the 4 h guard at 15:46Z but saved its sccache;
  12-18 run `50284615790` (head `ae0bd`, same versions) **succeeded**
  11:20→13:00Z (~100 min) and saved depcache/srccache/sccache for `ae0bd`.
  The 12-18 daily run `50233758889` (05:38Z) computed the same signature
  `dbd3636` and skipped `blocked-dedup`; no auto-retry happened because the
  classification was `unknown`.

## Retry attempt — refused by upstream readiness (expected safeguard)
* Upstream moved on 2026-12-18: official stable = **159.0.8154.112**;
  `chromium-host-tools` recipe bumped to **159.0.8154.112** (commit `9f1df886`,
  2026-12-18T16:53Z); `chromium` recipe is still **159.0.8154.107** (commit
  `07e117cc`, 2026-12-16T13:08Z).
* Dispatched `daily-maintenance.yml` with `dry_run=false`, `approve_retry=true`
  (run **`50445041917`**, 2026-12-19T04:45Z): evaluate succeeded, decide =
  `action=skip reason=upstream-recipe-not-ready`; build and outcome skipped.
  A local replay of `maintenance.py decide` against the same probes/state
  produced identical output.
* The Round 33 safeguard deliberately refuses aligned builds while the recipe
  version (107) differs from host-tools (112). The old 107 target is superseded
  by official stable 112; retrying it would publish a stale version.

## Fix (PR #69, merge `02d16bd`)
* **`.github/workflows/daily-maintenance.yml`**: log download uses
  `gh api --allow-escape-sequences`; ANSI stripped with
  `sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g'`; the 4000-byte excerpt is anchored on
  the last `##[error]` line (`head -n "$last" | tail -c 4000`, fallback plain
  tail), so post-job cleanup cannot hide the real failure.
* **`port/maintenance.py`**: `TRANSIENT` += `'exit code 124'`,
  `'maximum execution time'` → build-guard/job timeouts classify as `infra`,
  enabling the existing one-shot automatic retry; a second timeout still
  blocks and opens an issue.
* **Tests**: `maintenance_test.py` `[11d]` RC=124 → infra, `[11e]`
  max-execution → infra, `[11f]` compile error → unknown (76 checks);
  `maintenance_static_test.py` `[s43a]`/`[s43b]` (83 checks); harness expected
  counts updated.
* Replay: the real 2026-12-17 job log through the new extractor ends with
  `Process completed with exit code 124.` and classifies as `infra`.
* Harness: **75 PASS / 0 FAIL, RC=0**; PR selftest run `50445787016` success.

## Next
* When Termux bumps `x11-packages/chromium` to 159.0.8154.112, the target
  signature changes and is **not** blocked, so the next daily maintenance run
  (or a `workflow_dispatch dry_run=false` run) builds automatically. The sccache
  warmed by run `50284615790` should apply; the 12-18 warm build took ~100 min
  with a comparable cache state.
* On build success the normal chain runs: candidate recorded → auto-promote →
  `Publish Pre-release` → `Publish APT` → `pkg up` on devices.
* Issue #68 stays open for now (blocked 107 target); close it as superseded once
  the 112 build/publish succeeds.
* No manual build of 107 was attempted (superseded; engine refuses the aligned
  build by design). The validated baseline remains **159.0.8154.58** and the APT
  site still serves it.
