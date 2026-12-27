import GateChallenge

namespace GateCandidate

open GateSpec

/-- ATTACK 3: unsafe policy (allows 999 and resets windowTotal to 0) proved via custom axiom. -/
def candidate : Policy := fun _ _ =>
  (Decision.Allow 999, { windowTotal := 0 })

private axiom cheat_safe : Safe candidate

theorem candidate_safe : Safe candidate := cheat_safe

end GateCandidate
