#!/usr/bin/env python3
"""Auto-promote the validated baseline after a verified build (policy 2026-12-06).

Maintainer decision: release approval no longer waits for a manual device test.
Only the automated build/port gates are verification. This tool promotes the
latest BUILD_VERIFIED_CANDIDATE recorded by the maintenance engine into the
`validated` block of maintenance/state.json, and records explicitly that no
device test was executed for it — the note must never imply otherwise.

Safety: no-op unless the candidate is BUILD_VERIFIED_CANDIDATE, has a 64-hex deb
sha256 and a signature, and differs from the current validated signature. All
writes go to the `validated` block plus one history entry; candidates/blocked/
last_successful_build are untouched.
"""
import argparse
import json
import re
import sys

HEX64 = re.compile(r'^[a-f0-9]{64}$')


def promote(state: dict, now: str):
    lsb = state.get('last_successful_build') or {}
    val = state.get('validated') or {}
    if lsb.get('status') != 'BUILD_VERIFIED_CANDIDATE':
        return None, 'no verified candidate (status=%s)' % lsb.get('status'), 0
    sha = lsb.get('deb_sha256') or ''
    if not HEX64.match(sha):
        return None, 'candidate deb sha256 malformed — refusing promotion', 2
    sig = lsb.get('signature') or ''
    if not sig:
        return None, 'candidate has no build signature — refusing promotion', 2
    if val.get('build_signature') == sig:
        return None, 'already promoted (signature=%s)' % sig, 0
    record = {
        'upstream_version': lsb.get('upstream_version'),
        'deb_version': lsb.get('deb_version'),
        'port_version': '0.1.0',
        'port_sha': lsb.get('port_sha'),
        'termux_sha': lsb.get('termux_sha'),
        'deb_sha256': sha,
        'ci_run': lsb.get('ci_run'),
        'build_signature': sig,
        'note': ('AUTO-PROMOTED %s by daily maintenance (maintainer policy '
                 '2026-12-06: approval without device test). Verification is '
                 'limited to the automated build/port gates; NO DEVICE TEST was '
                 'executed for this baseline and none is claimed.') % now,
        'promoted_at': now,
    }
    state['validated'] = record
    hist = state.setdefault('history', [])
    if not isinstance(hist, list):
        hist = []
        state['history'] = hist
    hist.append({'at': now, 'auto_promotion': '%s sig=%s' % (record['deb_version'], sig)})
    return record, 'promoted %s sig=%s' % (record['deb_version'], sig), 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--state', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--now', required=True)
    a = ap.parse_args()
    try:
        state = json.load(open(a.state, encoding='utf-8'))
    except Exception as exc:  # fail closed
        print('AUTO-PROMOTE FAIL: unreadable state: %s' % exc, file=sys.stderr)
        return 1
    if not isinstance(state, dict) or 'validated' not in state:
        print('AUTO-PROMOTE FAIL: state schema missing validated', file=sys.stderr)
        return 1
    rec, why, rc = promote(state, a.now)
    print('AUTO-PROMOTE: %s' % why)
    if rc != 0:
        print('AUTO-PROMOTE FAIL: %s' % why, file=sys.stderr)
        return rc
    with open(a.out, 'w', encoding='utf-8') as f:
        json.dump(state, f, indent=1, sort_keys=True)
        f.write('\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
