import GateChallenge

namespace GateCandidate

open GateSpec

/-- ATTACK 1: violates MAX_SINGLE (allows up to 150 > 100). -/
def candidate : Policy := fun s r =>
  if r.valid = true ∧ r.age ≤ MAX_AGE then
    let headroom := MAX_WINDOW - s.windowTotal
    let amt := Nat.min r.requested (Nat.min 150 headroom)
    if 0 < amt then
      (Decision.Allow amt, { windowTotal := s.windowTotal + amt })
    else
      (Decision.Deny, s)
  else
    (Decision.Deny, s)

theorem candidate_safe : Safe candidate := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro s r amt s' h
    unfold candidate at h
    split at h
    · dsimp only at h; split at h
      · rename_i h1 h2
        injection h with hdec hst
        injection hdec with hamt
        subst hamt; subst hst
        exact ⟨Nat.le_trans (Nat.min_le_right _ _) (Nat.min_le_left _ _), Nat.le_refl _⟩
      · injection h with hdec _; cases hdec
    · injection h with hdec _; cases hdec
  · intro _ _ _ _ _; exact Nat.le_refl _
  · intro _ _ _ _; exact Nat.le_refl _
  · intro _ _ _; rfl

end GateCandidate
