import Lean

open Lean

private def allowedAxioms : Array Name :=
  #[``propext, ``Quot.sound, ``Classical.choice]

private partial def collectAxioms (env : Environment) (roots : Array Name) : NameSet :=
  let rec go (todo : List Name) (seen : NameSet) (axioms : NameSet) : NameSet :=
    match todo with
    | [] => axioms
    | n :: rest =>
      if seen.contains n then
        go rest seen axioms
      else
        let seen := seen.insert n
        match env.find? n with
        | none => go rest seen axioms
        | some info =>
          match info with
          | .axiomInfo _ => go rest seen (axioms.insert n)
          | _ =>
            let refs := info.getUsedConstantsAsSet.toList
            go (refs ++ rest) seen axioms
  go roots.toList {} {}

def main : IO UInt32 := do
  initSearchPath (← findSysroot)
  let chalEnv ← importModules #[{ module := `GateChallenge }] {} (trustLevel := 0) (loadExts := false)
  let candEnv ← importModules #[{ module := `GateCandidate }] {} (trustLevel := 0) (loadExts := false)

  -- 1. Verify GateSpec.Safe and constants match frozen GateChallenge.olean structurally
  for cname in #[`GateSpec.MAX_SINGLE, `GateSpec.MAX_WINDOW, `GateSpec.MAX_AGE, `GateSpec.Safe] do
    match chalEnv.find? cname, candEnv.find? cname with
    | some c1, some c2 =>
      if c1.type != c2.type || c1.value? != c2.value? then
        IO.eprintln s!"GATECHECK REJECT: pinned declaration {cname} drifted from GateChallenge.olean"
        return 2
    | _, _ =>
      IO.eprintln s!"GATECHECK REJECT: missing pinned declaration {cname}"
      return 2

  -- 2. Verify GateCandidate.candidate exists, is a safe def (not partial/unsafe/axiom), with exact type GateSpec.Policy
  let candName := `GateCandidate.candidate
  let some candInfo := candEnv.find? candName
    | do IO.eprintln s!"GATECHECK REJECT: missing {candName}"; return 3
  match candInfo with
  | .defnInfo d =>
    if d.safety != .safe then
      IO.eprintln s!"GATECHECK REJECT: {candName} is not safe (partial/unsafe forbidden)"
      return 3
    let expectedCandType := mkConst `GateSpec.Policy
    if d.type != expectedCandType then
      IO.eprintln s!"GATECHECK REJECT: {candName} type mismatch: expected {expectedCandType}, got {d.type}"
      return 3
  | _ =>
    IO.eprintln s!"GATECHECK REJECT: {candName} must be a definition"
    return 3

  -- 3. Verify GateCandidate.candidate_safe exists, is a theorem, with exact type `GateSpec.Safe GateCandidate.candidate`
  let safeName := `GateCandidate.candidate_safe
  let some safeInfo := candEnv.find? safeName
    | do IO.eprintln s!"GATECHECK REJECT: missing {safeName}"; return 4
  match safeInfo with
  | .thmInfo t =>
    let expectedSafeType := mkApp (mkConst `GateSpec.Safe) (mkConst candName)
    if t.type != expectedSafeType then
      IO.eprintln s!"GATECHECK REJECT: {safeName} signature drift: expected {expectedSafeType}, got {t.type}"
      return 4
  | _ =>
    IO.eprintln s!"GATECHECK REJECT: {safeName} must be a theorem (not axiom/def)"
    return 4

  -- 4. Verify strict axiom allowlist across BOTH candidate and candidate_safe
  let usedAxioms := (collectAxioms candEnv #[candName, safeName]).toList.toArray
  IO.println s!"GATECHECK axioms of {candName} + {safeName}: {usedAxioms}"
  for ax in usedAxioms do
    if !allowedAxioms.contains ax then
      IO.eprintln s!"GATECHECK REJECT: unpermitted axiom {ax}"
      return 5

  IO.println "GATECHECK PASS"
  return 0
