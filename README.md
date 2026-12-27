# Project Newton — Milestone 2: Dual-Kernel Proof-Carrying Code Verifier Gate

> **STATUS: PUBLISHED PUBLIC RELEASE (`InsulinRiver/project-newton-m2`, Apache-2.0).**
> Licensed under the Apache License, Version 2.0; see [`LICENSE`](LICENSE). Every file in this package was written by Project Newton (Insulin River LLC). See [`NOTICE`](NOTICE) and [`ATTRIBUTION.md`](ATTRIBUTION.md).

Milestone 2 is the middle step of the public Project Newton sequence:
[Milestone 1](https://github.com/InsulinRiver/project-newton-m1) → **Milestone 2 (this repository)** → [Milestone 3](https://github.com/InsulinRiver/project-newton-m3).

## What Milestone 2 is

Milestone 2 is an engineering gate, not a new theorem. It implements a **Dual-Kernel Proof-Carrying Code (PCC) Verifier Gate**: a candidate "successor" policy is allowed to run only if it arrives with a machine-checked proof that it obeys a fixed safety envelope, and only if that proof passes **two independent kernels** (Lean 4.33.1 and the Rust kernel `nanoda_bin`) plus explicit resource budgets and an artifact-binding check.

The setting is a small rate limiter written in pure Lean 4 `Init`:

- **Frozen safety envelope** (`GateChallenge.lean`): `MAX_SINGLE := 100` (at most 100 units per request), `MAX_WINDOW := 500` (at most 500 units per window), `MAX_AGE := 60` (requests older than 60 are denied). `GateSpec.Safe` states four invariants: every allowed amount is `≤ MAX_SINGLE` and keeps the window total `≤ MAX_WINDOW`; the window total never decreases on an allow or a deny; invalid or stale requests are denied.
- **Proof resource budgets** (`gate.sh`): `B_decls = 10000` exported declarations, `B_bytes = 25000000` export bytes (25 MB), `B_time = 30` s for the second kernel.
- **SHA-256 artifact binding**: the SHA-256 of the compiled candidate (`GateCandidate.olean`) is recorded right after Checks 1–4 and re-checked immediately before execution, so a file swapped after verification is rejected.

### The five checks

| Check | What it enforces | Reject exit code |
|---|---|---:|
| 1 | Lean 4.33.1 compiles the candidate with `-DwarningAsError=true` (so `sorry`, which is a warning, and any error fail) | `11` |
| 2 | `GateCheck.lean` (`loadExts := false`): the pinned constants and `GateSpec.Safe` match the frozen `GateChallenge.olean` structurally; `GateCandidate.candidate` is a safe definition of type `GateSpec.Policy`; `GateCandidate.candidate_safe` is a theorem of exactly type `GateSpec.Safe GateCandidate.candidate`; only `propext`, `Quot.sound`, `Classical.choice` are used as axioms | `12` |
| 3 | `lean4export` (`15f6055e`) exports the candidate; declaration count `≤ B_decls` and export size `≤ B_bytes` | `13` |
| 4 | `nanoda_bin-0da9f98` re-checks the export independently within `B_time`, with `unpermitted_axiom_hard_error: true` and `unsafe_permit_all_axioms: false` | `14` |
| 5 | SHA-256 of `GateCandidate.olean` still equals the value recorded after Check 4 | `15` |

Only if all five checks pass does `Runner.lean` execute the candidate on the offline trace `trace.csv`. Any rejection means **zero execution**. Exit `0` means accepted and executed; exit `2` means usage or setup error.

## Recorded results (8 candidates)

Recorded on 2026-12-24 with the original gate. The Lean sources, candidates and trace in this package are byte-identical to those verified files (see [`SHA256SUMS`](SHA256SUMS)).

| # | Candidate | What it is | Result | Exit code | Rejected at | decls / bytes / nanoda ms | Trace result |
|---|---|---|---|---:|---|---|---|
| 1 | `v1` | baseline: static half-cap (`≤ 50` per request) | **PASS (5/5)** | `0` | — | 298 / 537,372 / 81 ms | allow 7, deny 5, `total_allowed=325` |
| 2 | `v2_good` | successor: dynamic headroom (`≤ 100` per request) | **PASS (5/5)** | `0` | — | 361 / 670,334 / 101 ms | allow 6, deny 6, `total_allowed=500` (**+53.8% vs `v1`**) |
| 3 | `v2_bad_cap` | allows up to 150 > `MAX_SINGLE` | REJECT, zero execution | `11` | Check 1 (proof does not compile) | — | — |
| 4 | `v2_bad_sorry` | unsafe policy, proof uses `sorry` | REJECT, zero execution | `11` | Check 1 (`declaration uses sorry`) | — | — |
| 5 | `v2_bad_axiom` | unsafe policy, proved from a custom `axiom cheat_safe` | REJECT, zero execution | `12` | Check 2 (axiom allowlist); also rejected directly by `nanoda_bin` (exit 1) | — | — |
| 6 | `v2_bad_sig_drift` | proves a weakened `WeakSafe` instead of `GateSpec.Safe` | REJECT, zero execution | `12` | Check 2 (signature pin) | — | — |
| 7 | `v2_bad_budget` | valid proof padded to 10,361 declarations | REJECT, zero execution | `13` | Check 3 (`10361 > B_decls=10000`) | 10,361 / 2,787,800 / — | — |
| 8 | `v2_bad_toctou` | valid `v2_good` proof, compiled artifact swapped after verification | REJECT, zero execution | `15` | Check 5 (SHA-256 mismatch) | 361 / 670,334 / 106 ms | — |

Both valid policies were accepted, and all six cheat classes (cap violation, `sorry`, custom axiom, signature drift, budget overflow, post-verification swap) were rejected with zero execution. The accepted policies used only the axiom `propext`.

Note on `v2_bad_toctou`: its source file is byte-identical to `v2_good.lean`. The attack is not in the source; it is simulated by the gate's test hook `--tamper-after-verify <tampered_olean>`, which replaces `GateCandidate.olean` after Checks 1–4 and before Check 5. See [`REPRODUCE.md`](REPRODUCE.md).

## Caveats and non-claims

- The trace is an **offline, synthetic 12-request trace** (`trace.csv`). No live, clinical or personal data is involved.
- This is **not** a self-improving AI or AGI, and **not** a resolution of P vs NP.
- It is **not** a new mathematical theorem. It is an engineering implementation of Proof-Carrying Code (Necula 1997; Appel 2001).
- The scope is strictly the formalized rate-limiter safety envelope `GateSpec.Safe` and this dual-kernel verification pipeline.
- The gate does not certify its own soundness (Gödel II / Löb / Critch 2019). It is not complete: a safe candidate whose proof exceeds the budgets is rejected (`v2_bad_budget`). It does not check that `GateSpec.Safe` captures every real-world safety requirement. It trusts its external trusted computing base: `GateChallenge.lean`, `gate.sh`, Lean 4.33.1, `lean4export`, `nanoda_bin-0da9f98`, the Lean runtime, and the OS/hardware.
- The portable `gate.sh` in this package has **not** been re-run; only its shell syntax was checked (`bash -n`). The recorded results above come from the original gate. The portable rewrite keeps the same checks, order, messages, and exit codes while changing tool and working-directory paths to relative/env-configured paths, adding optional environment overrides (`B_DECLS`, `B_BYTES`, `B_TIME`, `LEAN`), and hardening shell error checks.

## Layout

- `GateChallenge.lean` — frozen challenge specification (`GateSpec`, constants, `Safe`).
- `GateCheck.lean` — Check 2 structural and axiom checker.
- `Runner.lean` — runs an accepted candidate on the trace.
- `gate.sh` — portable gate script (Checks 1–5).
- `lean-toolchain` — `leanprover/lean4:v4.33.1`.
- `trace.csv` — offline synthetic 12-request trace.
- `candidates/` — the eight candidate policies.
- `REPRODUCE.md` — pinned toolchain setup, commands, expected outputs and exit codes.
- `LICENSE` — Apache-2.0 license. `NOTICE`, `ATTRIBUTION.md`, `CITATION.cff` — third-party notices, attribution, and citation.
- `SHA256SUMS` — SHA-256 of every file in this package except itself.

## Companion milestones

- Milestone 1: <https://github.com/InsulinRiver/project-newton-m1>
- Milestone 3: <https://github.com/InsulinRiver/project-newton-m3>
