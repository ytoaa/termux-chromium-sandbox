# R36 — approval policy change, validated promotion, first auto-published pre-release

Executed 2026-12-06 (08:30–09:55Z) per maintainer decision: **release approval no
longer waits for a manual device test**; the automated build/port gates are the
verification that is executed and cited.

## 1. Policy change (PR #51 → main `9cfeaf9`)

* `port/auto_promote.py` — promotes the latest `BUILD_VERIFIED_CANDIDATE` from
  `maintenance/state.json` into `validated`, appends one history entry and
  writes an explicit note that **no device test was executed** for that baseline.
  Fail-closed on malformed deb sha256 / missing signature.
* `daily-maintenance.yml` runs it right after `maintenance.py apply` — every
  successful build now updates the validated baseline automatically.
* `port/port.toml` documented as the human/milestone ledger; live baseline is
  `maintenance-state:state.json:validated`.
* Tests: `port/tests/auto_promote_test.py` (5 cases) + harness `[60]`; `[s17]`
  re-pinned to the new policy. Harness 72/72 PASS, RC=0.

## 2. 158 promoted
`state:validated` = `158.0.8127.107`, signature `9f848a6bc2478890`, ci
`47241534867`, deb `0d3150de…`. Note records: automated gates executed; device
gate + 2-min smoke were also executed for this baseline (REPORT-R35-DEVICE-158)
but are optional evidence, not a gate. History entry `auto_promotion` appended.

## 3. Publisher enabled
`Publish Pre-release` was `disabled_manually`; enabled. It now runs on every
successful `Daily Maintenance` / manual build completion and publishes a
pre-release after its ledger + artifact + integrity gates.

## 4. Two defects found while publishing (fixed)

* **Stale release token**: the execute step preferred
  `secrets.TCS_RELEASE_WORKFLOWS_TOKEN`, which had been invalid since
  2026-10-26 → `HTTP 401 Bad credentials`. The secret was deleted (no other
  workflow references it), so publishing uses `github.token` with
  `contents: write`. Historical-commit targets still fail closed without it.
* **Do not rerun a build run to trigger the publisher**: re-running
  `47241534867` (Daily Maintenance) replaced its artifacts, deleting
  `build-47241534867`, so the first publisher attempt failed at the artifact
  ownership gate. Publishing was then done from a fresh, publish-enabled build
  (`47628596279`, same pin `ca3b001a…`).

## 5. Published release

```
tag           chromium-sandboxed-v158.0.8127.107     (pre-release, not draft)
published     2026-12-06T09:54:21Z
assets        chromium-sandboxed_158.0.8127.107_aarch64.deb  164,308,356 B
              sha256 0d3150debcb80b01fb2de4ff7c9af41a906453cd1204487a5d178fe9955328ee
              SHA256SUMS.txt, build-manifest.json
```
The rebuilt deb is **byte-identical** to the validated/R35 device-tested
artifact (same sha256).

## 6. Future behaviour
Every successful daily build on `main` now: records the candidate in
`maintenance-state`, auto-promotes the validated baseline, and publishes a
pre-release (ledger/artifact/integrity gates still fail closed). Device tests are
optional evidence and never a gate.

### Recorded trade-off
A sandbox regression can reach a pre-release without a device gate. Stable
releases remain a separate decision; the publisher refuses on ledger/artifact
mismatch.
