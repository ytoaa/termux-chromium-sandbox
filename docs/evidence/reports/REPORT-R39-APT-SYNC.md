# R39 — APT sync fixed (automatic `workflow_run` trigger + idempotent skip); testbed retired

Executed 2026-12-15/16 UTC (KST 12/16 03:00–03:25). Follow-up to the 12/15 status
review, which found the APT site still serving **158.0.8127.107** while
**159.0.8154.58** was validated and released.

## 1. Root cause
`Publish Pre-release` creates the pre-release with `GITHUB_TOKEN`. GitHub
suppresses `release: published` events raised by `GITHUB_TOKEN`, so
`publish-apt.yml`'s `release` trigger never fired for automatic pre-releases.
Its only runs were the 12/6 manual dispatches; the site stayed at 158.

## 2. Fix (PR #63 → main `f9c1c25`)
* `publish-apt.yml` adds `workflow_run: workflows: ["Publish Pre-release"],
  types: [completed]` (not suppressed). The `publish` job runs for
  `workflow_run` only when the publisher run concluded `success` on the
  default branch. `release: published` (manual releases) and
  `workflow_dispatch` are retained.
* Idempotent skip: `port/apt/apt_should_publish.sh` compares the staged deb's
  `Version`+`SHA256` with the live site's `Packages`. If the site already
  serves that exact deb, build/sign/upload/deploy are skipped. An unreachable
  or stale site publishes (fail-safe; unreachable → exit 2 → publish).
* `deploy` runs only when `publish` succeeded and did not skip.
* No trigger cycle: `Publish Pre-release` does not watch `Publish APT`.
* `port/tests/publish_apt_test.py`: 20 checks (static YAML + live script
  behaviour on local `Packages` fixtures, empty file, `file://` and missing
  URL); harness `[62]`.
* Also landed the missing 12/6 harness repair (commit `0685ab4` had never been
  pushed/merged): `port/port.toml` note removed (byte-identical to pinned
  `bae5316`) and `publisher-regression.yml` now checks out with
  `fetch-depth: 0` so T15 actually runs in CI instead of being skipped.

## 3. Verification — automatic path exercised, not just manual
1. Merged PR #63 (`f9c1c25`). CI selftest run **49611971954** = success
   (`fetch-depth: 0` confirmed in checkout log; `[62]` and `[52]` 81 checks
   passed).
2. Reran the 12/14 no-op `Publish Pre-release` run (`49310310946`, attempt 2
   success). Completion fired `workflow_run` → **Publish APT run
   49612337397** (created 4 s later, event `workflow_run`): publish + deploy
   **success**.
3. Live site after that run:
   - `Packages`: `Version: 159.0.8154.58`, `SHA256: ac28bafe…`,
     `Filename: pool/…/chromium-sandboxed_159.0.8154.58_aarch64.deb`,
     `Size: 163512892`
   - deb URL returns HTTP 200 with `content-length: 163512892`
   - `InRelease` Date `Tue, 15 Dec 2026 18:14:25 +0000`; `gpg --verify`:
     **Good signature** for both `InRelease` and `Release.gpg` with the repo
     key (fingerprint `319FA678…DD3C`)
   - `Packages` sha256 `8ebd67fd…` matches the `SHA256:` entry in `Release`
4. Idempotent path: reran the same no-op publisher again (attempt 3 success) →
   **Publish APT run 49612713854**: `Check whether the site already serves this
   release` → success, then **Build APT metadata and sign / Assemble Pages site
   / Configure Pages / Upload Pages artifact → skipped; deploy job → skipped**;
   site unchanged (159).
5. Local APT validation (isolated `apt-get` dirs, no system change):
   `apt-get update` fetched `InRelease [733 B]` + `Packages [297 B]` with no
   errors; `apt-cache policy chromium-sandboxed` → `Candidate: 159.0.8154.58`
   (500, from the repo); `apt-get -s install chromium-sandboxed` resolved
   `Inst chromium-sandboxed (159.0.8154.58 termux-chromium-sandbox:stable
   [aarch64])`.

## 4. Testbed retirement (maintainer decision, 2026-12-16)
Going forward the dedicated testbed is **no longer used**; device tests are not
part of the routine. Verification is the automated build/port gates (and the
pre-release ledger/artifact/integrity gates). `port/remote_gate.sh` stays in
the repo as optional tooling (coordinates only via `RG_*` environment) but is
not required. 158.0.8127.107 was the last baseline with a device pass
(REPORT-R35-DEVICE-158); 159.0.8154.58 is verified by CI gates only, and the
auto-promotion note states that no device test was executed.

## 5. Result
* APT repo now serves **159.0.8154.58** (the validated baseline) and is
  refreshed automatically after every pre-release; no-op days skip deployment.
* Harness: 74 checks PASS / 0 FAIL, RC=0 locally; CI selftest success.
