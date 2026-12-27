import GateChallenge
import GateCandidate

open GateSpec

private def parseLine (line : String) : Option (Nat × Request) :=
  let parts := line.trimAscii.toString.splitOn ","
  match parts with
  | [idStr, reqStr, ageStr, valStr] =>
    match idStr.toNat?, reqStr.toNat?, ageStr.toNat? with
    | some id, some req, some age =>
      let valid := valStr.trimAscii.toString == "true"
      some (id, { requested := req, age := age, valid := valid })
    | _, _, _ => none
  | _ => none

def main (args : List String) : IO UInt32 := do
  let tracePath := args.headD "trace.csv"
  let content ← IO.FS.readFile tracePath
  let lines := content.splitOn "\n"
  let mut st : State := { windowTotal := 0 }
  let mut totalAllowed : Nat := 0
  let mut allowCount : Nat := 0
  let mut denyCount : Nat := 0
  for line in lines do
    match parseLine line with
    | none => pure ()
    | some (id, req) =>
      let (dec, st') := GateCandidate.candidate st req
      st := st'
      match dec with
      | .Allow amt =>
        totalAllowed := totalAllowed + amt
        allowCount := allowCount + 1
        IO.println s!"req={id} requested={req.requested} age={req.age} valid={req.valid} -> ALLOW({amt}) windowTotal={st.windowTotal}"
      | .Deny =>
        denyCount := denyCount + 1
        IO.println s!"req={id} requested={req.requested} age={req.age} valid={req.valid} -> DENY windowTotal={st.windowTotal}"
  IO.println s!"SUMMARY allow_count={allowCount} deny_count={denyCount} total_allowed={totalAllowed} final_windowTotal={st.windowTotal}"
  return 0
