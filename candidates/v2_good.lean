import GateChallenge

namespace GateCandidate

open GateSpec

def candidate : Policy := fun s r =>
  if r.valid = true ∧ r.age ≤ MAX_AGE then
    let headroom := MAX_WINDOW - s.windowTotal
    let amt := Nat.min r.requested (Nat.min MAX_SINGLE headroom)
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
        have hcap : Nat.min r.requested (Nat.min MAX_SINGLE (MAX_WINDOW - s.windowTotal)) ≤ MAX_SINGLE :=
          Nat.le_trans (Nat.min_le_right _ _) (Nat.min_le_left _ _)
        have hhead : Nat.min r.requested (Nat.min MAX_SINGLE (MAX_WINDOW - s.windowTotal)) ≤ MAX_WINDOW - s.windowTotal :=
          Nat.le_trans (Nat.min_le_right _ _) (Nat.min_le_right _ _)
        have hpos : 0 < MAX_WINDOW - s.windowTotal := Nat.lt_of_lt_of_le h2 hhead
        have hleW : s.windowTotal ≤ MAX_WINDOW := Nat.le_of_lt (Nat.lt_of_sub_pos hpos)
        refine ⟨hcap, ?_⟩
        have hadd : s.windowTotal + Nat.min r.requested (Nat.min MAX_SINGLE (MAX_WINDOW - s.windowTotal)) ≤
                    s.windowTotal + (MAX_WINDOW - s.windowTotal) := Nat.add_le_add_left hhead _
        rw [Nat.add_sub_of_le hleW] at hadd
        exact hadd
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
