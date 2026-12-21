# REPORT-R43 — 159.0.8154.112 auto-built, validated, published, APT live (2026-12-20/21)

## Trigger
Upstream Termux PR [#34404](https://github.com/termux/termux-packages/pull/34404)
"chromium: bump to 159.0.8154.112" merged **2026-12-19T18:27:32Z** (merge
`1fad2366`). Upstream master now has `chromium` = `chromium-host-tools` =
**159.0.8154.112**, so the `upstream-recipe-not-ready` refusal no longer applies.

## Automatic chain — no manual dispatch or retry approval
* **12-20 daily maintenance** run [`50585401444`](https://github.com/ytoaa/termux-chromium-sandbox/actions/runs/50585401444):
  * probe 05:20:36Z → decide **`action=build reason=new-upstream-version`**,
    signature **`3a6260af1a6495ca`**, `termux_ref` `6fdeea4a452531b5b6945712c47fd86ac08721e1`,
    `recipe_sha` `ab2e18d382a51fe3`, `host_sha` `52775616f4befcd9`,
    `port_sha` `a32d4dd57bd2709e`;
  * gate 05:20:51→05:21:44Z; build **05:21:50→06:38:56Z = 77 min** (success;
    the R42 timeout auto-retry fix was not needed);
  * outcome 06:39:03→06:39:18Z: candidate recorded; **auto-promotion
    06:39:12Z** → validated baseline `159.0.8154.112` (policy 2026-12-06;
    NO DEVICE TEST executed).
* **Publish Pre-release** run `50592245026` (06:39:20Z): release
  `chromium-sandboxed-v159.0.8154.112` published **06:39:59Z** — assets
  `chromium-sandboxed_159.0.8154.112_aarch64.deb` (163,563,172 B, sha256
  `6fd2eacf8309571998839345a82159522b4b2a6688347b02c5edb51137cf541a`),
  `SHA256SUMS.txt`, `build-manifest.json` (signature `3a6260af1a6495ca`,
  termux `6fdeea4a…`, source commit `eb74c1d`). Body: **CI VERIFIED — DEVICE
  NOT VERIFIED** (no device test; testbed retired).
* **Publish APT** run `50592309077` (06:40:03Z): freshness check
  `site differs from local Packages -> publish` → publish + **deploy
  success**. Live `InRelease` Date **2026-12-20T06:40:23Z**; `Packages`
  560 B sha256 `52db4f92ff7172aba28094c68e00f775d9961b7bfb1246ded8d5a05173726899`;
  `Packages.gz` sha `a42dff91ea049d03aee7ffff714b73ecca36f272a20e5f6c1218b09343bf1e7c`;
  `Installed-Size: 668904`; deb sha `6fd2eacf…`.
* **12-21 daily** run `50738880753`: `action=skip reason=identical-inputs-already-built`;
  Publish Pre-release `50738928943` and APT `50738961056` succeeded as no-ops
  (`site matches local Packages -> skip`, deploy skipped).
* **Cache warm 12-20** run `50615622627`: `warm=yes reason=versions-match
  producer_age_h=338`, head `f48b870a…`, warm build success. Latest cache-pool
  comment (12-20 10:51Z): 9 GB / 7 entries (#62 open).

## Main device
* `chromium-sandboxed` **159.0.8154.112** installed; `chromium-sandboxed
  --version` → `Chromium 159.0.8154.112`.
* `apt-cache policy chromium-sandboxed`: Installed/Candidate `159.0.8154.112`,
  single `*** 159.0.8154.112 500` node (repo 500 + dpkg status 100).
* `apt list --upgradable` → empty.

## Housekeeping
* Issue **#68** (blocked 107, sig `dbd3636325f4c012`) **closed as superseded**
  with a comment covering the root cause, the R42 log-fetch/timeout fix, the
  refused retry while upstream was mid-bump, and the 112 build/publish
  evidence. The old blocked entry remains in `maintenance/state.json` as
  history only; it is inert for the new signature `3a6260af1a6495ca`.
* Open issues after cleanup: **#62** (cache pool warning), **#12** (operational
  tracker).

## Notes / limits
* No device test was executed for 112; verification is the automated
  build/port gates (maintainer policy 2026-12-06). The last device-tested
  baseline remains 158.0.8127.107 (retired testbed).
* The release body/manifest line `Validated Promotion: NOT APPLICABLE`
  is build-time publisher metadata (same as the 159.0.8154.58 release); the
  `AUTO-PROMOTED` note in `maintenance-state` is authoritative.
* The old blocked state entry and the R42 release-note convention are
  documented; no code changes were needed for this round.
