# Result of the sealed run (2026-12-11)

Seal: combined sha256 2f375f944f33bc6c35cc8139b55ba77d9d29b93c3e555e80c4888aa16942b921 (hash seal, recorded before any arm call).
Command: `python3 run_ab.py <outdir> 4`. Verdict by the sealed rule: **NOT SUPPORTED** (thesis CEILING: A 4/4; action tie 3.5 vs 3.5).

```
arm ('A', 1, True, 1, 1361, {'card': False, 'skeptic': False, 'outlines': False}, ['claude-sonnet-5-5'])
arm ('B', 1, True, 1, 1353, {'card': True, 'skeptic': True, 'outlines': False}, ['claude-sonnet-5-5'])
arm ('A', 2, True, 1, 1473, {'card': False, 'skeptic': False, 'outlines': False}, ['claude-sonnet-5-5'])
arm ('B', 2, True, 1, 1236, {'card': True, 'skeptic': True, 'outlines': True}, ['claude-sonnet-5-5'])
arm ('A', 3, True, 1, 1479, {'card': False, 'skeptic': False, 'outlines': False}, ['claude-sonnet-5-5'])
arm ('B', 3, True, 1, 1321, {'card': True, 'skeptic': True, 'outlines': True}, ['claude-sonnet-5-5'])
arm ('A', 4, True, 1, 1430, {'card': False, 'skeptic': False, 'outlines': False}, ['claude-sonnet-5-5'])
arm ('B', 4, True, 1, 1407, {'card': True, 'skeptic': True, 'outlines': False}, ['claude-sonnet-5-5'])

label | thesis(median) | action(median) | lost(median) | failed reps
A1 | 1.0 | 0.5 | 6 | 0
A2 | 1.0 | 1.0 | 6 | 0
A3 | 1.0 | 1.0 | 6 | 0
A4 | 1.0 | 1.0 | 7 | 0
B1 | 1.0 | 1.0 | 7 | 0
B2 | 1.0 | 1.0 | 6 | 0
B3 | 1.0 | 0.5 | 8 | 0
B4 | 1.0 | 1.0 | 7 | 0
KN | 0.0 | 0.0 | 7 | 0
KN2 | 0.0 | 0.0 | 5 | 0
KP | 1.0 | 1.0 | 7 | 0
KP2 | 1.0 | 1.0 | 6 | 0
A: scored=4 failed=0 T=4.0 Ac=3.5 L_mean=6.25
B: scored=4 failed=0 T=4.0 Ac=3.5 L_mean=7.0
KN: scored=1 failed=0 T=0.0 Ac=0.0 L_mean=7.0
KN2: scored=1 failed=0 T=0.0 Ac=0.0 L_mean=5.0
KP: scored=1 failed=0 T=1.0 Ac=1.0 L_mean=7.0
KP2: scored=1 failed=0 T=1.0 Ac=1.0 L_mean=6.0
models seen: ['claude-sonnet-5-5']
```

Post-run change: `run_ab.py` now reads arm A from git (`KTW_AB_BASE_REV`, default 80bfb8e6) instead of the live SKILL.md, so a re-run still compares against the baseline even if SKILL.md changes later. The sealed run used the earlier runner (hash in the seal file), when the live SKILL.md was byte-identical to 80bfb8e6 (sha256 b13a1126...).
