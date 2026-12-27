# Attribution

Every file in this package was written by Project Newton (Insulin River LLC).

This gate builds on the following tools, all used as external programs and none bundled here:

- **Lean 4** v4.33.1 (`819816b2e0a3bf405af45ae5c7af2491d8f5bee6`), including the Lean 4 `Init` library, Apache-2.0. All Lean files in this package (`GateChallenge.lean`, `GateCheck.lean`, `Runner.lean` and the eight files in `candidates/`) use only Lean 4 `Init`. There is **no Mathlib dependency** and there are **no unlicensed dependencies**. `GateCheck.lean` imports `Lean` (the compiler's own metaprogramming library, part of the Lean 4 distribution).
- **lean4export** (`leanprover/lean4export`, commit `15f6055e299ad5b89345e533cc2192f4cc00f659`, v3.1.0 NDJSON format), Apache-2.0. Exports the compiled candidate to NDJSON for the second kernel.
- **nanoda_lib** / `nanoda_bin` (`ammkrn/nanoda_lib`, commit `0da9f98feadd3a0a2ef4b3dbcf52a298a6fef929`), Apache-2.0. Independent Rust kernel used as Check 4.

Background ideas used, none claimed as new here:

- Proof-Carrying Code: George C. Necula, *Proof-carrying code*, POPL 1997; Andrew W. Appel, *Foundational proof-carrying code*, LICS 2001.
- Gatekeeper architectures for guaranteed-safe AI: Dalrymple et al., *Towards Guaranteed Safe AI: A Framework for Ensuring Robust and Reliable AI Systems* (2024).
- Limits on self-certification respected in the scope statement: Gödel's second incompleteness theorem; Löb's theorem (1955); Critch, *A Parametric Resource Bound for Löb's Theorem*, Journal of Symbolic Logic 84(4):1368–1381 (2019).
