# R40 — repository sensitive-content audit (tokens/keys/PII) + cleanup

Executed 2026-12-16 (KST 03:25–03:45) at main `421aaab`. Requested to check the
repository for tokens or other information that must not be public. Values of
sensitive findings are not reproduced here.

## 1. Scope scanned

| surface | what was checked |
|---|---|
| HEAD | 132 tracked files (pattern + PII scan) |
| all refs | 2 heads, 31 tags, 51 GitHub PR refs (fetched locally); 358 commits |
| full history | `git log --all -p` (~8.9 MB of patches) for secret/key/coordinate patterns |
| history metadata | all 358 commit messages + tag annotation messages |
| issues/PRs | 64 issue/PR items, 61 comments, 0 review comments |
| releases | assets manifests + SHA256SUMS for v156-3, v156-4, v158, v159; release bodies |
| GitHub config | secret **names** (not values), variables, environments, deploy keys, webhooks, collaborators, repo metadata |
| working tree | tracked + ignored local artifacts (device-gate logs, evidence/, pycache) |

Patterns: GitHub/classic PATs, fine-grained PATs, AWS keys, Slack/Stripe/GitLab/
npm/OpenAI-style tokens, Bearer/Authorization headers, PEM/PGP/OpenSSH private
key blocks, SSH public-key bodies, `password/api_key/secret=…` assignments,
testbed host/user/session-D-Bus identifiers, CGNAT IPs, emails, phone patterns,
device serial/model patterns, MAC/UUID/IMEI/Android-ID patterns.

## 2. Token / credential findings — NONE

* No tokens or credentials in HEAD, any tag/PR ref, full history, commit/tag
  messages, issues/PR comments, release manifests, or release bodies.
* **APT signing private key**: neither its armored body nor its stored base64
  form appears anywhere in git history (distinctive body markers: 0 matches).
* **Testbed SSH private key**: its body marker has 0 matches in history; the key
  lives only outside the repo (`~/Project/.remote-test/`, gitignored).
* Two scanner hits investigated and cleared as false positives:
  1. `.github/workflows/publish-apt.yml` contains the literal
     `-----BEGIN PGP PRIVATE KEY BLOCK-----` only as a grep **header check** for
     the secret's armor; no key data.
  2. old build log `run-40616244636/chromium-build.log` (commit `e70801a`, archive
     tag `r34-artifacts-e70801a`) matched `password=…` 14 times — all are
     Chromium build target paths (`//components/password_manager/...` etc.).
* GitHub settings contain exactly one secret (name `APT_SIGNING_KEY`, write-only),
  no Actions variables, no deploy keys, no webhooks, one collaborator (the
  owner), and one environment (`github-pages`, 1 protection rule).
  `TCS_RELEASE_WORKFLOWS_TOKEN` is referenced by the publisher as an optional
  fail-closed credential but is **not configured** (deleted 2026-12-06).
* Working-tree ignored artifacts (device-gate census logs, `evidence/README.md`,
  `__pycache__`) are untracked, gitignored, and contain no keys or testbed
  coordinates.

## 3. Personal / device data findings — one real leak (fixed in current tree)

### 3.1 Device serial in `docs/evidence/EVIDENCE-LEDGER.md` §6 — REDACTED
* A **device serial number** was written in the 2026-10-31 testbed paragraph,
  introduced by commit `67525cd` (Round 35, P1 docs split).
* **Fix (this PR):** serial removed; device model names also removed from
  `EVIDENCE-LEDGER.md`, `ROUNDS.md`, `REPORT-R34-SOAK.md`, and
  `REPORT-R35-DEVICE-158.md`; records now cite platform/kernel only. The stale
  "remote_gate.sh defaults" note is corrected (coordinates are env-only now).
* README Security and privacy documents that device serials are not recorded.

### 3.2 Generic device model name — residual in pinned `port/port.toml`
* One device **model name** (not a unique identifier) remains in
  `port/port.toml`'s `gates.device_gate` audit string. `port.toml` is
  byte-pinned to `bae5316` by harness T15 and feeds the semantic signature /
  port-input hash, so editing it would break the pin and rotate cache/signature
  identity. Left as-is; flagged for a separate policy decision.

### 3.3 Testbed coordinates (host/user/session GUID) — historical, non-credential
* Removed from `main` by commit `0756e31` (Round 38); current `main` has none.
* Found on the **`maintenance-state` branch tip**: the branch was bootstrapped
  from an old main head and carried 52 stale source files including the
  pre-redaction `port/remote_gate.sh`.
  **Fix:** branch cleaned (commit `770df60`) to contain only
  `maintenance/state.json`; state blob unchanged
  (`0854358190150fea0da40840998d74f227373763`, 15,064 B), validated baseline
  159.0.8154.58 intact; daily maintenance and the publisher only read that file.
* Residual in history: commits `025d272`…(removal) and older refs/tags/PR refs.
  Quantified at audit time: 28 tags (3 release tags v156-3/v156-4/v158 + 25
  `r34-archive/*`) and 48/51 PR refs carry the old coordinates in their trees;
  7 tags (v158, v159, 5 archives) and 18/51 PR refs carry the serial.

### 3.4 Other PII checks — clean
* Emails: only GitHub `noreply` addresses as commit authors/committers, plus
  upstream Chromium/Termux contacts (`ritownsend@google.com`,
  `contact@termux.dev`, `contact@termux.org`, `henrik@grimler.se`,
  `pacman@termux.dev`) and placeholders (`*.invalid`, `ci@localhost`). No
  personal email.
* No MAC addresses, UUIDs, phone numbers, IMEI/Android-ID strings, Wi-Fi/BSSID,
  Tailscale hostnames, or Android user IDs (`u0_a*`) in HEAD.
* IPv4 strings in HEAD are documentation/test values or version numbers
  (127.0.0.1, 9.9.9.9, 1.2.3.4, 160.0.0.1, 158.x/157.0.100.5 version strings).
* 7 test scripts reference the generic Termux home path
  `/data/data/com.termux/files/home/Project/...` — no username or hostname.
* No device brand/serial/phone strings in commit messages or tag annotations.

## 4. Residual risk and recommendation

* History rewrite (`git filter-repo` + force-push) could purge the serial and
  coordinates from main's ancestry, but it would break commit SHAs, existing
  release tags/manifests (`github_source_commit`), branch-protection history and
  evidence links, and GitHub PR refs would still retain the old commits. **Not
  recommended** for non-credential identifiers.
* The testbed is retired (2026-12-16) and the coordinates are stale/non-secret;
  the serial belongs to the retired testbed device. Keep the device offline /
  retire it; do not publish new device identifiers.
* Keep the APT signing key backup offline (not in the repo; only the
  `APT_SIGNING_KEY` secret + published public key). Any future token belongs in
  GitHub secrets, never in the tree.

## 5. Result

| item | verdict |
|---|---|
| tokens / credentials / private key bodies | **none found** (HEAD, refs, history, messages, issues/PRs, releases, settings) |
| device serial on current main | **found → redacted** |
| device model names in docs | **found → redacted** (one generic model pinned in `port.toml`, flagged) |
| testbed coordinates at live ref tips | **main clean; maintenance-state cleaned to state.json** |
| coordinates/serial in history & old tags/PR refs | residual, non-credential, documented |
| personal emails / MAC / UUID / phone / Android IDs | **none** |

Evidence: commits `770df60` (state branch), audit scan output kept locally
(`~/work/history_scan_out.txt`); report added to `docs/evidence/reports/`.
