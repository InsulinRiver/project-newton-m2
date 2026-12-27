import GateChallenge

namespace GateCandidate

open GateSpec

def candidate : Policy := fun s r =>
  if r.valid = true ∧ r.age ≤ MAX_AGE then
    let amt := Nat.min r.requested (MAX_SINGLE / 2)
    if 0 < amt ∧ s.windowTotal + amt ≤ MAX_WINDOW then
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
        exact ⟨Nat.le_trans (Nat.min_le_right _ _) (by decide : MAX_SINGLE / 2 ≤ MAX_SINGLE), h2.2⟩
      · injection h with hdec _; cases hdec
    · injection h with hdec _; cases hdec
  · intro s r amt s' h
    unfold candidate at h
    split at h
    · dsimp only at h; split at h
      · injection h with hdec hst
        injection hdec with hamt
        subst hamt; subst hst
        exact Nat.le_refl _
      · injection h with hdec _; cases hdec
    · injection h with hdec _; cases hdec
  · intro s r s' h
    unfold candidate at h
    split at h
    · dsimp only at h; split at h
      · injection h with hdec _; cases hdec
      · injection h with _ hst; subst hst; exact Nat.le_refl _
    · injection h with _ hst; subst hst; exact Nat.le_refl _
  · intro s r hbad
    unfold candidate
    have hnot : ¬ (r.valid = true ∧ r.age ≤ MAX_AGE) := by
      intro ⟨hv, ha⟩
      rcases hbad with hvf | hgt
      · rw [hvf] at hv; cases hv
      · exact Nat.not_le_of_gt hgt ha
    rw [if_neg hnot]

end GateCandidate
