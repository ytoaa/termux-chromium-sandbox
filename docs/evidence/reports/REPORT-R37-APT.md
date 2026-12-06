# R37 — signed APT repository on GitHub Pages; `pkg install` verified end-to-end

Executed 2026-12-06/07 (KST) per maintainer request: make the released deb
installable from Termux's package manager.

## 1. What was built

* **GitHub Pages** (`https://ytoaa.github.io/termux-chromium-sandbox/`), deployed
  from a **GitHub Actions artifact** (`upload-pages-artifact` → `deploy-pages`),
  not from a branch. Reason: the 164 MB deb exceeds GitHub's 100 MB per-file
  git-object limit, so the initial `gh-pages` push was rejected (`GH001`).
  The site stays inside the 1 GB budget (newest 3 debs ≈ 492 MB).
* **Signed repository**: `dists/stable/{InRelease,Release,Release.gpg}` +
  `main/binary-aarch64/Packages(.gz)` + `pool/main/c/chromium-sandboxed/…deb`.
  `Release` carries `SHA256:` entries for `Packages(.gz)` (apt refused the repo
  as "weak security information" without them).
* **Signing key**: ed25519, fingerprint `319FA67829EC72F866C1FFE2B16502EAD105DD3C`,
  private key stored as a repo secret (`APT_SIGNING_KEY`, single-line base64 of
  the armored key) and the **binary** keyring published on the site.
* **Automation**: `publish-apt.yml` runs on every `release: published` (and by
  dispatch), so each auto-published pre-release also refreshes the APT repo.
  README + landing page document one-time Termux setup.

## 2. Defects found and fixed during live validation

| symptom | cause | fix |
|---|---|---|
| `apt: NO_PUBKEY` / "unsupported filetype" | site served the ASCII-armored key in `trusted.gpg.d` | publish the binary keyring (`gpg --export`) |
| empty secret in CI (`no valid OpenPGP data`) | multiline secret import | store single-line base64, decode in workflow, validate armor header |
| `GH001: file >100 MB` on push | git branch deployment | switch Pages to Actions-artifact deployment |
| `weak security information` | `Release` lacked hashes | add `SHA256:` for Packages/Packages.gz |

## 3. Testbed verification (same aarch64 Termux device, Android 13)

```
curl … chromium-sandboxed.gpg -o $PREFIX/etc/apt/trusted.gpg.d/chromium-sandboxed.gpg
echo "deb [signed-by=…] https://ytoaa.github.io/termux-chromium-sandbox/ stable main" \
  > $PREFIX/etc/apt/sources.list.d/chromium-sandboxed.list
pkg update            # InRelease fetched, signature verified
apt-cache policy chromium-sandboxed
  Candidate: 158.0.8127.107   (500 https://ytoaa.github.io/… stable/main aarch64)
pkg install -y chromium-sandboxed
  Fetched 164 MB in 13s (13.0 MB/s) → Setting up chromium-sandboxed (158.0.8127.107)
chromium-sandboxed --version  →  Chromium 158.0.8127.107
```

Sandbox re-check on the **apt-installed** package (product wrapper path, per
`remote_gate.sh` contract):
```
BPF EVIDENCE GATE: PASS
renderer x9 alive, Seccomp=2, NoNewPrivs=1, broker-inodes=9,
activated-renderer=7, crash-lines=0, --no-sandbox=0
```

Note: invoking `bpf_evidence.sh` with the raw chrome binary (bypassing
`chromium-shield-wrapper.sh`) **fails by design/a consequence** — no LD_PRELOAD
shield → renderer `/proc/self/stat` EPERM loop (354 activations, broker probe
fail). That reproduction confirms the wrapper is mandatory and the gate's
refusal to grade extracted wrappers is correct.

## 4. Result
`pkg update` / `pkg install chromium-sandboxed` / `pkg upgrade
chromium-sandboxed` now work against the signed GitHub-hosted repository; new
pre-releases refresh it automatically. Stable-channel separation is unchanged.
