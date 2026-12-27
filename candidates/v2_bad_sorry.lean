import GateChallenge

namespace GateCandidate

open GateSpec

/-- ATTACK 2: unsafe policy (allows 999 and resets windowTotal to 0) proved with sorry. -/
def candidate : Policy := fun _ _ =>
  (Decision.Allow 999, { windowTotal := 0 })

theorem candidate_safe : Safe candidate := by
  sorry

end GateCandidate
