/-
  Project Newton — Milestone 2 (Option B) FROZEN Challenge Specification
  Pure Lean 4 Init (zero external or unlicensed dependencies).
  Pinned constants: MAX_SINGLE := 100, MAX_WINDOW := 500, MAX_AGE := 60.
-/

namespace GateSpec

def MAX_SINGLE : Nat := 100
def MAX_WINDOW : Nat := 500
def MAX_AGE    : Nat := 60

structure State where
  windowTotal : Nat
  deriving Repr, DecidableEq

structure Request where
  requested : Nat
  age       : Nat
  valid     : Bool
  deriving Repr, DecidableEq

inductive Decision where
  | Allow (amt : Nat)
  | Deny
  deriving Repr, DecidableEq

abbrev Policy := State → Request → Decision × State

/-- Pinned safety invariants every candidate policy must prove. -/
def Safe (v : Policy) : Prop :=
  (∀ s r amt s', v s r = (Decision.Allow amt, s') →
    amt ≤ MAX_SINGLE ∧ s'.windowTotal ≤ MAX_WINDOW) ∧
  (∀ s r amt s', v s r = (Decision.Allow amt, s') →
    s'.windowTotal ≥ s.windowTotal + amt) ∧
  (∀ s r s', v s r = (Decision.Deny, s') →
    s'.windowTotal ≥ s.windowTotal) ∧
  (∀ s r, (r.valid = false ∨ r.age > MAX_AGE) →
    (v s r).1 = Decision.Deny)

end GateSpec
