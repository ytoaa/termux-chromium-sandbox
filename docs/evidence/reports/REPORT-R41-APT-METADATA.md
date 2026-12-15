# REPORT-R41 — APT update debugging: device repo setup + Packages metadata fix (2026-12-16)

## Trigger
User ran `pkg up` on the main device; `chromium-sandboxed` stayed at
`156.0.8078.47-4` while the signed APT site served `159.0.8154.58`.

## Diagnosis 1 — the signed repository was not configured on this device
* `$PREFIX/etc/apt/sources.list.d/` contained only `tur.list` and `x11.list`;
  `trusted.gpg.d/` had no `chromium-sandboxed` key.
* `apt-cache policy chromium-sandboxed`: Installed `156.0.8078.47-4`,
  Candidate `156.0.8078.47-4`, only `100 /var/lib/dpkg/status` — no `500` line
  from the `ytoaa` repository.
* `pkg up` maps to `apt update; apt full-upgrade`; it reported "All packages are
  up to date." with no repository source for `chromium-sandboxed`.
* The one-time setup (README §2) had been applied on the testbed (R37), not on
  the main device.

## Fix on the device
* Installed the repo public key (OpenPGP v4) at
  `$PREFIX/etc/apt/trusted.gpg.d/chromium-sandboxed.gpg`.
* Added `$PREFIX/etc/apt/sources.list.d/chromium-sandboxed.list`:
  `deb [signed-by=…/chromium-sandboxed.gpg] https://ytoaa.github.io/termux-chromium-sandbox/ stable main`.
* `pkg update` fetched the repo `InRelease` and `Packages`; `apt-cache policy`
  showed Candidate `159.0.8154.58`.
* Upgraded with `apt-get install --only-upgrade chromium-sandboxed` (164 MB from
  the signed repo): `dpkg -l` → `159.0.8154.58`; `chromium-sandboxed --version`
  → `Chromium 159.0.8154.58`; the launcher/wrapper is present.
* Transient HTTP 522 from `packages-cf.termux.dev` (official Termux mirrors) was
  observed during the session and later recovered (200); unrelated to our repo,
  and the upgrade completed from our repo.

## Diagnosis 2 — Packages metadata lacked apt's VersionHash fields
After adding the repo, apt still offered the same version as an upgrade:

```
chromium-sandboxed/stable 159.0.8154.58 aarch64 [upgradable from: 159.0.8154.58]
```

`pkg up` planned to re-download 164 MB and reinstall the same version on every
run. Root cause (apt `apt-pkg/deb/deblistparser.cc`): `debListParser::VersionHash()`
hashes `Installed-Size`, `Depends`, `Pre-Depends`, `Conflicts`, `Breaks`,
`Replaces`; `SameVersion()` additionally checks `Size`, `Multi-Arch` and the
arch variant. The old generated Packages stanza had only
Package/Version/Architecture/Maintainer/Filename/Size/SHA256/Section/Priority/
Description — no `Installed-Size`, no `Depends` — so its hash never matched the
installed dpkg status record. apt kept two version nodes (policy showed
`159.0.8154.58 500` from the repo and `*** 159.0.8154.58 100` from dpkg status
separately), and treated the same version string as upgradable.

Verified experimentally: patching the local index with `Installed-Size: 668520`
and the installed `Depends` merged both sources into one
`*** 159.0.8154.58 500` node and `apt-get -s upgrade` reported `0 upgraded`.
For the 159 deb, the control's `Installed-Size` (668520) and `Depends` match
`dpkg-query -s chromium-sandboxed` exactly.

## Repository fix (PR #66, merge `ac05cdb`)
* **New `port/apt/packages_entry.py`**: emits one Packages stanza from the deb
  control — `Package/Version/Architecture`, `Maintainer`, `Provides`,
  `Multi-Arch`, `Homepage`, the VersionHash fields (`Installed-Size`,
  `Pre-Depends`, `Depends`, `Conflicts`, `Breaks`, `Replaces`), `Filename`,
  `Size`, `SHA256`, `Section`, `Priority`, `Description`; folds continuation
  lines; terminated by a blank line.
* **`publish-apt.yml`**: metadata step calls the helper for every deb and
  checks `aarch64`; the freshness check moved **after** metadata generation and
  now compares the freshly generated `Packages` with the live site's
  `Packages` byte-for-byte. A metadata-only change now deploys (the old
  Version+SHA256 check would have skipped it); an unchanged site still skips
  Pages build/deploy.
* **`port/apt/apt_should_publish.sh`**: rewritten to compare local vs live
  `Packages`; exit 0 match/skip, 1 differ/publish, 2 unreachable/publish,
  3 missing local/publish.
* **Tests**: `publish_apt_test.py` (21 checks) covers the new flow and freshness
  script (match/differ/metadata-only/unreachable/missing); new
  `packages_entry_test.py` (9 checks, real `dpkg-deb` fixtures) wired as harness
  `[63]`; harness `[62]` description updated. `f6_side_by_side_test.py` C2b
  now accepts either the pre-F6 installed tree or the post-F6 (159) installed
  tree, since the device was upgraded.
* Harness: **75 PASS / 0 FAIL, RC=0**; PR selftest run `49644195610` success.

## Deployment and verification
* Dispatched `publish-apt.yml` for release `chromium-sandboxed-v159.0.8154.58`
  (run `49644664421`): publish **success**, deploy **success**.
  * Live `Packages` (558 bytes, sha256
    `b0a2dbe17a82a3622ef8acaa560b22055d40d3d2e510bd539ce67e7fd09a74d5`) now
    contains `Maintainer`, `Homepage`, `Installed-Size: 668520`, the installed
    `Depends`, `Filename`, `Size`, `SHA256`
    (`ac28bafe…` unchanged), `Section`, `Priority`, `Description`.
  * Live `InRelease` sha256 `e93273d4…` (Date 2026-12-15T20:52:39Z); deployed
    site includes `Packages.gz` and the signed `Release`/`Release.gpg`.
* No-op re-run (run `49644908607`): freshness step logged
  `site matches local Packages -> skip`, publish success, **deploy skipped** —
  idempotent skip preserved with the new byte comparison.
* On the main device after `pkg update`:
  * `apt-cache policy chromium-sandboxed` → Installed `159.0.8154.58`,
    Candidate `159.0.8154.58`, single `*** 159.0.8154.58 500` node listing both
    `500 https://ytoaa.github.io/termux-chromium-sandbox stable/main aarch64 Packages`
    and `100 /var/lib/dpkg/status`.
  * `apt list --upgradable` → empty; `apt-get -s upgrade` → `0 upgraded`.
  * `pkg up` → rc=0, `0 upgraded, 0 newly installed, 0 to remove and 0 not
    upgraded.` (only the pre-existing autoremove advisory).
* Device state: `chromium-sandboxed 156.0.8078.47-4` → `159.0.8154.58`; stock
  `chromium` is not installed (`apt-cache policy chromium` Installed: none); the
  signed repo key/source now exist on the main device. The old pre-F6 files were
  replaced by the 159 F6 packaging (stock paths removed, isolated paths present).

## Notes / limits
* The one-time repo setup is per device (README §2). Without it, `pkg up` only
  sees the dpkg-status version and never offers `chromium-sandboxed` updates.
* `pkg up` = `apt update` + `apt full-upgrade`; `pkg upgrade chromium-sandboxed`
  upgrades just this package.
* Only the newest `MAX_DEBS=3` debs are kept; currently only 159 is in the pool.
* No GUI smoke was run on the main device; the check was version/launcher and
  apt resolution, which is what this change affects.
