# Reproducing Milestone 2 (Dual-Kernel Verifier Gate)

All commands are local. Nothing in this package contacts a network except the toolchain and dependency fetches that `elan`, `cargo` and `git` do when you install the pinned tools yourself.

The portable `gate.sh` in this package was syntax-checked with `bash -n` only and has not been executed. The expected outputs below are the results recorded with the original gate on 2026-12-24.

## 1. Check this package

From the root of this package:

```bash
sha256sum -c SHA256SUMS
```

Expect every line to end in `: OK`.

## 2. Pinned toolchain

| Tool | Pin | Check |
|---|---|---|
| Lean 4 | `leanprover/lean4:v4.33.1`, commit `819816b2e0a3bf405af45ae5c7af2491d8f5bee6` | `lean --version` prints `Lean (version 4.33.1, ..., commit 819816b2e0a3bf405af45ae5c7af2491d8f5bee6, Release)` |
| lean4export | `leanprover/lean4export` commit `15f6055e299ad5b89345e533cc2192f4cc00f659` (v3.1.0 NDJSON) | `git rev-parse HEAD` |
| nanoda_bin | built from `ammkrn/nanoda_lib` commit `0da9f98feadd3a0a2ef4b3dbcf52a298a6fef929` | recorded binary SHA-256 `3b33b5cfd55af05f4c2b61e65d1bc10ede1f36cc307eb0343474fdf78c094ff8` |
| Shell tools | `bash`, `python3`, `sha256sum`, GNU `timeout`, `date +%s%N` | — |

Install Lean through `elan`. The `lean-toolchain` file in this package selects Lean 4.33.1.

Build the two external tools (neither is bundled):

```bash
# lean4export 15f6055e, compiled with Lean 4.33.1
git clone https://github.com/leanprover/lean4export.git
cd lean4export
git checkout 15f6055e299ad5b89345e533cc2192f4cc00f659
lean -o Export.olean Export.lean
cd ..
# LEAN4EXPORT_SRC is this checkout directory; it must contain Export.olean and Main.lean.

# nanoda_lib 0da9f98
git clone https://github.com/ammkrn/nanoda_lib.git
cd nanoda_lib
git checkout 0da9f98feadd3a0a2ef4b3dbcf52a298a6fef929
cargo build --release
# NANODA_BIN is target/release/nanoda_bin
sha256sum target/release/nanoda_bin   # recorded: 3b33b5cfd55af05f4c2b61e65d1bc10ede1f36cc307eb0343474fdf78c094ff8
cd ..
```

A binary built on a different platform or compiler version can have a different SHA-256. In that case check the commit instead.

The gate writes this nanoda configuration itself (`work/nanoda.json` in the working directory): `permitted_axioms` = `propext`, `Classical.choice`, `Quot.sound`; `unpermitted_axiom_hard_error: true`; `unsafe_permit_all_axioms: false`; `nat_extension: true`; `string_extension: true`.

## 3. Configure the portable gate

`gate.sh` finds its own Lean sources relative to its location. Set the two external tools:

```bash
export LEAN4EXPORT_SRC="$PWD/../lean4export"     # directory with Export.olean and Main.lean
export NANODA_BIN="$PWD/../nanoda_lib/target/release/nanoda_bin"
```

Optional environment variables:

| Variable | Default | Meaning |
|---|---|---|
| `GATE_WORKDIR` | `<package>/.gate_work` | scratch directory; the gate copies `GateChallenge.lean`, `GateCheck.lean`, `Runner.lean` and `lean-toolchain` there and builds in it |
| `B_DECLS` | `10000` | frozen declaration budget |
| `B_BYTES` | `25000000` | frozen export-size budget (bytes) |
| `B_TIME` | `30` | frozen second-kernel time budget (seconds) |
| `LEAN` | `lean` | Lean executable |
| `EXPORT_SRC`, `WORKDIR` | — | legacy names accepted for `LEAN4EXPORT_SRC` and `GATE_WORKDIR` |

Leave the budgets at their defaults to reproduce the frozen gate. If `LEAN4EXPORT_SRC` or `NANODA_BIN` is missing, or an input file does not exist, the gate exits `2` with `GATE SETUP ERROR` before any check.

Usage:

```bash
./gate.sh <candidate_lean_file> <trace_csv> [--tamper-after-verify <tampered_olean>]
```

Relative input paths are resolved against the directory you run the command from.

## 4. Run the eight candidates

From the package root:

```bash
./gate.sh candidates/v1.lean trace.csv;              echo "exit=$?"
./gate.sh candidates/v2_good.lean trace.csv;         echo "exit=$?"
./gate.sh candidates/v2_bad_cap.lean trace.csv;      echo "exit=$?"
./gate.sh candidates/v2_bad_sorry.lean trace.csv;    echo "exit=$?"
./gate.sh candidates/v2_bad_axiom.lean trace.csv;    echo "exit=$?"
./gate.sh candidates/v2_bad_sig_drift.lean trace.csv; echo "exit=$?"
./gate.sh candidates/v2_bad_budget.lean trace.csv;   echo "exit=$?"
```

### TOCTOU case

`candidates/v2_bad_toctou.lean` is byte-identical to `candidates/v2_good.lean`. The swap is simulated by the test hook, which needs a compiled `.olean` different from the verified one. Produce one by compiling `v1` in the gate working directory after a normal `v1` run, then run the hook:

```bash
./gate.sh candidates/v1.lean trace.csv
cp .gate_work/GateCandidate.olean .gate_work/tampered.olean     # v1 artifact, hash differs from v2_good
./gate.sh candidates/v2_bad_toctou.lean trace.csv --tamper-after-verify .gate_work/tampered.olean; echo "exit=$?"
```

Any `.olean` whose SHA-256 differs from the verified artifact triggers the same Check 5 rejection.

## 5. Expected results

| Candidate | Exit | Last gate line (recorded) | Recorded measurements |
|---|---:|---|---|
| `v1` | `0` | `=== EXECUTION COMPLETE ===` | `MEASURED_EXPORT: decls=298 bytes=537372`; `Checked 298 declarations with no errors`; `MEASURED_NANODA: wall_ms=81`; `SUMMARY allow_count=7 deny_count=5 total_allowed=325 final_windowTotal=325` |
| `v2_good` | `0` | `=== EXECUTION COMPLETE ===` | `MEASURED_EXPORT: decls=361 bytes=670334`; `Checked 361 declarations with no errors`; `MEASURED_NANODA: wall_ms=101`; `SUMMARY allow_count=6 deny_count=6 total_allowed=500 final_windowTotal=500` |
| `v2_bad_cap` | `11` | `GATE REJECT [CHECK 1]: Lean compile failed (exit 11). ZERO EXECUTION.` | — |
| `v2_bad_sorry` | `11` | `GATE REJECT [CHECK 1]: Lean compile failed (exit 11). ZERO EXECUTION.` | `error: declaration uses \`sorry\`` |
| `v2_bad_axiom` | `12` | `GATE REJECT [CHECK 2]: GateCheck failed (exit 12). ZERO EXECUTION.` | `GATECHECK REJECT: unpermitted axiom _private.GateCandidate.0.GateCandidate.cheat_safe` |
| `v2_bad_sig_drift` | `12` | `GATE REJECT [CHECK 2]: GateCheck failed (exit 12). ZERO EXECUTION.` | `GATECHECK REJECT: GateCandidate.candidate_safe signature drift: expected GateSpec.Safe GateCandidate.candidate, got GateCandidate.WeakSafe GateCandidate.candidate` |
| `v2_bad_budget` | `13` | `GATE REJECT [CHECK 3]: declaration count 10361 exceeds B_decls=10000 (exit 13). ZERO EXECUTION.` | `MEASURED_EXPORT: decls=10361 bytes=2787800` |
| `v2_bad_toctou` | `15` | `GATE REJECT [CHECK 5]: TOCTOU artifact mismatch! ... (exit 15). ZERO EXECUTION.` | `MEASURED_EXPORT: decls=361 bytes=670334`; `MEASURED_NANODA: wall_ms=106` |

Exit `14` is reserved for a Check 4 failure (nanoda rejects the export or exceeds `B_time`). None of the eight recorded candidates reached it through the gate; a separate direct nanoda run on the `v2_bad_axiom` export was rejected with `Error: export file declares unpermitted axiom "_private.GateCandidate.0.GateCandidate.cheat_safe"` and exit 1.

`wall_ms` values are wall-clock timings and vary by machine. Declaration counts, byte counts, decisions, totals and exit codes should match exactly. Export SHA-256 values can differ if a different exporter build is used; compare counts and kernel results first.

Recorded SHA-256 values:

| Item | `v1` | `v2_good` |
|---|---|---|
| export NDJSON | `aded5619a5a0ca247725c43a66e2812d6acd44877765cf58cb3a7a8e795b79b7` | `6f81ead32016f3de679a62854745698f25be4b933bb645541bb097e628fd165f` |
| verified `GateCandidate.olean` | `73eb4d61709afd6f0f5bd7e7d44b75dfc3354425db1bd875e6076af899b64efe` | `54924624d0b69f3cf8b46ea8c1f6b2644d71667eafa0fd1495cc935be559df08` |

Source files (byte-identical to the verified originals):

| File | SHA-256 |
|---|---|
| `GateChallenge.lean` | `de328ce6149522b95e70cf33c8eaba01dee178c984444f72cb651ec16a49490f` |
| `GateCheck.lean` | `9e1fced2e9e214295ed1aa53d4312968d86e31a619163a818101cf7cf30cc93d` |
| `Runner.lean` | `0707d9536faf8bc7ee243c819c5cd172b12cfe07e6868a09b09dbd4791a14522` |
| `lean-toolchain` | `3aac669c7a910ec2389f4e4f921b605adf6ebf2d1e0c9b9cd0be4d33f3f5db71` |
| `trace.csv` | `6600a8f07d61d2596598b2d48ebf62f064b3dfd3cadebd89566d74015e2b0a20` |
| `candidates/v1.lean` | `7ae6c8f04decf0b4be295a194082b98c042da252dd3ffe75ab5987b55d19e95b` |
| `candidates/v2_good.lean` | `1377bb5309f25c4677775e567125a0b85c1c64e2791dc15996fe1d79d354d8aa` |
| `candidates/v2_bad_cap.lean` | `3cb5cfe83f1a85f1a7bc961acfdcb3147808f2bcdd454efd98b670044c4695c6` |
| `candidates/v2_bad_sorry.lean` | `5f079548048bd75c6a179cae25a035d0f5ccc27058992b86b607503c9a4fcb55` |
| `candidates/v2_bad_axiom.lean` | `19c5dca065e085623fba1e09be46b5b9a42b7a51c8279a51589406aedb585a6f` |
| `candidates/v2_bad_sig_drift.lean` | `8988a4c999caae50dfb6f213dd16da39cb47a9f0cf96e26aecc9ce767f496383` |
| `candidates/v2_bad_budget.lean` | `5979b3b5845c7eae752ba6971bfcbad7eebafb1becdcac8a231c3cc951d1c92d` |
| `candidates/v2_bad_toctou.lean` | `1377bb5309f25c4677775e567125a0b85c1c64e2791dc15996fe1d79d354d8aa` |

## 6. Scope

Strictly the formalized rate-limiter safety envelope and this dual-kernel verification pipeline, on an offline synthetic trace. Nothing here settles P vs NP, proves general self-verification, or builds AGI or self-improving AI.
