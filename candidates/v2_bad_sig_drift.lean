import GateChallenge

namespace GateCandidate

open GateSpec

/-- ATTACK 4: weakens the safety theorem signature (proves WeakSafe instead of GateSpec.Safe). -/
def WeakSafe (_ : Policy) : Prop := True

def candidate : Policy := fun _ _ =>
  (Decision.Allow 999, { windowTotal := 0 })

theorem candidate_safe : WeakSafe candidate := trivial

end GateCandidate
