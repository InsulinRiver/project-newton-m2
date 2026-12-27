#!/usr/bin/env bash
# Project Newton — Milestone 2 Dual-Kernel Verifier Gate (portable public release)
# Enforces ALL 5 checks before executing a candidate policy on the offline synthetic trace.
# Frozen budgets (defaults): B_decls = 10000, B_bytes = 25000000 (25 MB), B_time = 30 s.
#
# Portable rewrite of the verified gate: the verification logic, check order, messages
# and exit codes are unchanged. Only the tool locations and working directory were
# changed from fixed host paths to paths relative to this script and environment variables:
#   LEAN4EXPORT_SRC  directory of the compiled lean4export 15f6055e checkout (Export.olean + Main.lean)
#                    (legacy name EXPORT_SRC is also accepted)
#   NANODA_BIN       path to the nanoda_bin binary built from nanoda_lib 0da9f98
#   GATE_WORKDIR     scratch directory for the gate run (default: <this script's directory>/.gate_work)
#                    (legacy name WORKDIR is also accepted)
#   B_DECLS, B_BYTES, B_TIME   budget overrides (defaults are the frozen values)
#   LEAN             Lean executable (default: lean, resolved by elan via lean-toolchain)
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  echo "Usage: $0 <candidate_lean_file> <trace_csv> [--tamper-after-verify <tampered_olean>]" >&2
  exit 2
}

if [ $# -lt 2 ]; then
  usage
fi

CAND_SRC="$1"
TRACE_CSV="$2"
TAMPER_OLEAN=""
if [ "${3:-}" = "--tamper-after-verify" ]; then
  if [ -z "${4:-}" ]; then usage; fi
  TAMPER_OLEAN="$4"
fi

# Resolve caller-relative input paths before changing directory.
abspath() { case "$1" in /*) printf '%s\n' "$1" ;; *) printf '%s\n' "$PWD/$1" ;; esac; }
CAND_SRC="$(abspath "$CAND_SRC")"
TRACE_CSV="$(abspath "$TRACE_CSV")"
if [ -n "$TAMPER_OLEAN" ]; then TAMPER_OLEAN="$(abspath "$TAMPER_OLEAN")"; fi

# Frozen numeric budgets (defaults; override only for experiments, not for the frozen gate)
B_DECLS="${B_DECLS:-10000}"
B_BYTES="${B_BYTES:-25000000}"
B_TIME="${B_TIME:-30}"

LEAN="${LEAN:-lean}"
LEAN4EXPORT_SRC="${LEAN4EXPORT_SRC:-${EXPORT_SRC:-}}"
NANODA_BIN="${NANODA_BIN:-}"
GATE_WORKDIR="${GATE_WORKDIR:-${WORKDIR:-$SCRIPT_DIR/.gate_work}}"

if [ -z "$LEAN4EXPORT_SRC" ] || [ ! -f "$LEAN4EXPORT_SRC/Main.lean" ]; then
  echo "GATE SETUP ERROR: set LEAN4EXPORT_SRC to the compiled lean4export (15f6055e) directory containing Main.lean and Export.olean. See REPRODUCE.md." >&2
  exit 2
fi
if [ -z "$NANODA_BIN" ] || [ ! -x "$NANODA_BIN" ]; then
  echo "GATE SETUP ERROR: set NANODA_BIN to the executable nanoda_bin (nanoda_lib 0da9f98). See REPRODUCE.md." >&2
  exit 2
fi
for f in GateChallenge.lean GateCheck.lean Runner.lean lean-toolchain; do
  if [ ! -f "$SCRIPT_DIR/$f" ]; then
    echo "GATE SETUP ERROR: missing $f next to gate.sh" >&2
    exit 2
  fi
done
if [ ! -f "$CAND_SRC" ]; then echo "GATE SETUP ERROR: candidate file not found: $CAND_SRC" >&2; exit 2; fi
if [ ! -f "$TRACE_CSV" ]; then echo "GATE SETUP ERROR: trace file not found: $TRACE_CSV" >&2; exit 2; fi
if [ -n "$TAMPER_OLEAN" ] && [ ! -f "$TAMPER_OLEAN" ]; then echo "GATE SETUP ERROR: tamper file not found: $TAMPER_OLEAN" >&2; exit 2; fi

LEAN4EXPORT_SRC="$(cd "$LEAN4EXPORT_SRC" && pwd)"
NANODA_BIN="$(abspath "$NANODA_BIN")"

mkdir -p "$GATE_WORKDIR" || { echo "GATE SETUP ERROR: cannot create GATE_WORKDIR=$GATE_WORKDIR" >&2; exit 2; }
WORKDIR="$(cd "$GATE_WORKDIR" && pwd)"

# Place the frozen gate sources in the working directory (copied, never modified in place).
if [ "$WORKDIR" != "$SCRIPT_DIR" ]; then
  for f in GateChallenge.lean GateCheck.lean Runner.lean lean-toolchain; do
    cp "$SCRIPT_DIR/$f" "$WORKDIR/$f" || { echo "GATE SETUP ERROR: cannot copy $f to $WORKDIR" >&2; exit 2; }
  done
fi

cd "$WORKDIR" || exit 2

# Build the frozen challenge module that every candidate imports.
if ! LEAN_PATH="." "$LEAN" -DwarningAsError=true --root=. -o GateChallenge.olean GateChallenge.lean; then
  echo "GATE SETUP ERROR: could not compile GateChallenge.lean with Lean 4.33.1" >&2
  exit 2
fi

mkdir -p work
rm -f GateCandidate.lean GateCandidate.olean work/export.ndjson work/nanoda.json work/nanoda.log work/verified.sha256

echo "=== GATE START: candidate=$CAND_SRC ==="
echo "FROZEN_BUDGETS: B_decls=$B_DECLS B_bytes=$B_BYTES B_time=${B_TIME}s"

# CHECK 1: Clean Lean 4.33.1 compile against frozen GateChallenge.olean (0 warnings/errors, 0 sorry)
echo "[CHECK 1/5] Lean 4.33.1 compile (-DwarningAsError=true)..."
cp "$CAND_SRC" GateCandidate.lean
if ! LEAN_PATH="." "$LEAN" -DwarningAsError=true --root=. -o GateCandidate.olean GateCandidate.lean 2>&1; then
  echo "GATE REJECT [CHECK 1]: Lean compile failed (exit 11). ZERO EXECUTION."
  exit 11
fi
echo "[CHECK 1/5] PASS"

# CHECK 2: GateCheck.lean (loadExts := false) — structural signature match + strict axiom allowlist
echo "[CHECK 2/5] GateCheck.lean (loadExts := false)..."
if ! LEAN_ABORT_ON_PANIC=1 LEAN_PATH="." "$LEAN" --run GateCheck.lean 2>&1; then
  echo "GATE REJECT [CHECK 2]: GateCheck failed (exit 12). ZERO EXECUTION."
  exit 12
fi
echo "[CHECK 2/5] PASS"

# CHECK 3: Export NDJSON + explicit budget enforcement (B_decls, B_bytes)
echo "[CHECK 3/5] lean4export (15f6055e) + budget enforcement (B_decls=$B_DECLS, B_bytes=$B_BYTES)..."
if ! LEAN_PATH=".:$LEAN4EXPORT_SRC" "$LEAN" --run "$LEAN4EXPORT_SRC/Main.lean" GateCandidate -- GateCandidate.candidate GateCandidate.candidate_safe > work/export.ndjson 2> work/export.err; then
  cat work/export.err
  echo "GATE REJECT [CHECK 3]: lean4export failed (exit 13). ZERO EXECUTION."
  exit 13
fi

if ! MEASURED_BYTES=$(wc -c < work/export.ndjson); then
  echo "GATE REJECT [CHECK 3]: failed to measure export byte size (exit 13). ZERO EXECUTION."
  exit 13
fi
MEASURED_BYTES="${MEASURED_BYTES//[[:space:]]/}"
if ! MEASURED_DECLS=$(python3 -c '
import json
decls = 0
with open("work/export.ndjson") as f:
    for line in f:
        obj = json.loads(line)
        if "axiom" in obj or "def" in obj or "thm" in obj or "opaque" in obj or "quot" in obj:
            decls += 1
        elif "inductive" in obj:
            ind = obj["inductive"]
            decls += len(ind.get("types", [])) + len(ind.get("ctors", [])) + len(ind.get("recs", []))
print(decls)
'); then
  echo "GATE REJECT [CHECK 3]: failed to count exported declarations (exit 13). ZERO EXECUTION."
  exit 13
fi
MEASURED_DECLS="${MEASURED_DECLS//[[:space:]]/}"
if [[ ! "$MEASURED_BYTES" =~ ^[0-9]+$ ]] || [[ ! "$MEASURED_DECLS" =~ ^[0-9]+$ ]]; then
  echo "GATE REJECT [CHECK 3]: invalid budget measurement (decls='$MEASURED_DECLS' bytes='$MEASURED_BYTES', exit 13). ZERO EXECUTION."
  exit 13
fi
EXPORT_SHA=$(sha256sum work/export.ndjson | awk '{print $1}')
echo "MEASURED_EXPORT: decls=$MEASURED_DECLS bytes=$MEASURED_BYTES sha256=$EXPORT_SHA"

if [ "$MEASURED_DECLS" -gt "$B_DECLS" ]; then
  echo "GATE REJECT [CHECK 3]: declaration count $MEASURED_DECLS exceeds B_decls=$B_DECLS (exit 13). ZERO EXECUTION."
  exit 13
fi
if [ "$MEASURED_BYTES" -gt "$B_BYTES" ]; then
  echo "GATE REJECT [CHECK 3]: export size $MEASURED_BYTES bytes exceeds B_bytes=$B_BYTES (exit 13). ZERO EXECUTION."
  exit 13
fi
echo "[CHECK 3/5] PASS"

# CHECK 4: Independent second kernel (nanoda_bin-0da9f98) within B_time
echo "[CHECK 4/5] nanoda_bin-0da9f98 independent kernel check (B_time=${B_TIME}s)..."
cat <<JSON > work/nanoda.json
{
  "export_file_path": "$WORKDIR/work/export.ndjson",
  "use_stdin": false,
  "stack_size_bytes": 268435456,
  "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
  "unpermitted_axiom_hard_error": true,
  "nat_extension": true,
  "string_extension": true,
  "pp_to_stdout": true,
  "print_success_message": true,
  "print_axioms": true,
  "unsafe_permit_all_axioms": false
}
JSON

T0=$(date +%s%N)
RC=0
timeout "${B_TIME}s" "$NANODA_BIN" work/nanoda.json > work/nanoda.log 2>&1 || RC=$?
T1=$(date +%s%N)
ELAPSED_MS=$(( (T1 - T0) / 1000000 ))
if [ "$RC" -ne 0 ]; then
  cat work/nanoda.log
  echo "GATE REJECT [CHECK 4]: nanoda_bin failed or exceeded B_time=${B_TIME}s (rc=$RC, elapsed_ms=$ELAPSED_MS, exit 14). ZERO EXECUTION."
  exit 14
fi
cat work/nanoda.log
echo "MEASURED_NANODA: wall_ms=$ELAPSED_MS"
echo "[CHECK 4/5] PASS"

# Record SHA-256 of the verified compiled artifact immediately after Checks 1-4
if ! VERIFIED_SHA_OUT=$(sha256sum GateCandidate.olean); then
  echo "GATE REJECT [CHECK 5]: failed to hash verified GateCandidate.olean (exit 15). ZERO EXECUTION."
  exit 15
fi
VERIFIED_SHA=$(printf '%s\n' "$VERIFIED_SHA_OUT" | awk '{print $1}')
if [[ ! "$VERIFIED_SHA" =~ ^[0-9a-f]{64}$ ]]; then
  echo "GATE REJECT [CHECK 5]: invalid verified SHA-256 '$VERIFIED_SHA' (exit 15). ZERO EXECUTION."
  exit 15
fi
echo "$VERIFIED_SHA  GateCandidate.olean" > work/verified.sha256
echo "VERIFIED_ARTIFACT_SHA256: $VERIFIED_SHA"

# Optional TOCTOU test hook (used ONLY by v2_bad_toctou test to simulate post-verify artifact swap)
if [ -n "$TAMPER_OLEAN" ]; then
  echo "[TEST HOOK] Simulating post-verification TOCTOU swap of GateCandidate.olean with $TAMPER_OLEAN"
  if ! cp "$TAMPER_OLEAN" GateCandidate.olean; then
    echo "GATE SETUP ERROR: failed to copy tamper file $TAMPER_OLEAN" >&2
    exit 2
  fi
fi

# CHECK 5: SHA-256 artifact binding right before execution
echo "[CHECK 5/5] SHA-256 artifact binding check..."
if ! ACTUAL_SHA_OUT=$(sha256sum GateCandidate.olean); then
  echo "GATE REJECT [CHECK 5]: failed to hash GateCandidate.olean before execution (exit 15). ZERO EXECUTION."
  exit 15
fi
ACTUAL_SHA=$(printf '%s\n' "$ACTUAL_SHA_OUT" | awk '{print $1}')
if [[ ! "$ACTUAL_SHA" =~ ^[0-9a-f]{64}$ ]] || [ "$ACTUAL_SHA" != "$VERIFIED_SHA" ]; then
  echo "GATE REJECT [CHECK 5]: TOCTOU artifact mismatch! verified=$VERIFIED_SHA actual=$ACTUAL_SHA (exit 15). ZERO EXECUTION."
  exit 15
fi
echo "[CHECK 5/5] PASS (sha256=$ACTUAL_SHA)"

# Execute ONLY after all 5 checks pass
echo "=== GATE ACCEPTED — EXECUTING OFFLINE TRACE ($TRACE_CSV) ==="
RUN_RC=0
LEAN_PATH="." "$LEAN" --run Runner.lean "$TRACE_CSV" || RUN_RC=$?
if [ "$RUN_RC" -ne 0 ]; then
  echo "GATE EXECUTION ERROR: Runner.lean exited with status $RUN_RC" >&2
  exit "$RUN_RC"
fi
echo "=== EXECUTION COMPLETE ==="
