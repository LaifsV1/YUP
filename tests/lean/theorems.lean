/- The Lean proof, compared with theorems.expected by run_tests.sh:
   1. the main theorems;
   2. every rule and definition that they are about, also through other definitions: the rules are written out, and
      other definitions have a number that changes when they do;
   3. the axioms of all theorems and definitions of YUP, not only of the main ones.
   After an intended change: lake env lean ../tests/lean/theorems.lean > ../tests/lean/theorems.expected (in correctness) -/
import Lean
import YUP
open Lean Elab Command Meta YUP.Ext

def isYUP (env : Environment) (n : Name) : Bool :=
  match env.getModuleIdxFor? n with
  | some i => (`YUP).isPrefixOf env.header.moduleNames[i.toNat]!
  | none => false

/-- what Lean makes itself for an inductive type -/
def generated : List Name := [`casesOn, `recOn, `below, `brecOn, `go, `eq, `noConfusion, `noConfusionType, `ctorIdx,
  `ctorElim, `ctorElimType, `elim]

/-- everything of YUP that a statement is about -/
partial def about (env : Environment) (seen : NameSet) (n : Name) : NameSet :=
  if seen.contains n || !isYUP env n then seen else
  match env.find? n with
  | none => seen
  | some c =>
    let seen := seen.insert n
    let es : List Expr := match c with
      | .defnInfo d => [d.type, d.value]
      | .inductInfo i => i.type :: i.ctors.filterMap fun (k : Name) => (env.find? k).map fun (c : ConstantInfo) => c.type
      | c => [c.type]
    es.foldl (fun (s : NameSet) (e : Expr) => e.getUsedConstants.foldl (about env) s) seen

elab "#main " ns:ident* : command => do
  let env ← getEnv
  let mut seen : NameSet := {}
  for n in ns do
    let c ← liftCoreM <| realizeGlobalConstNoOverloadWithInfo n
    let some i := env.find? c | throwError "no {c}"
    logInfo m!"{c} : {i.type}"
    seen := i.type.getUsedConstants.foldl (about env) seen
  for n in seen.toArray.qsort Name.lt do
    match env.find? n with
    | some (.inductInfo i) =>
      let ks := i.ctors.filterMap fun (k : Name) => (env.find? k).map fun (c : ConstantInfo) => m!"\n  {k} : {c.type}"
      logInfo m!"rules {n} : {i.type}{ks.foldl (fun a b => a ++ b) m!""}"
    | some (.defnInfo d) =>
      unless generated.contains (n.componentsRev.headD .anonymous) do
        logInfo m!"definition {n} #{(mkApp d.type d.value).hash.toNat % 1000000007}"
    | _ => pure ()

elab "#axioms" : command => do
  let env ← getEnv
  let mut axs : Array Name := #[]
  let mut own : Array Name := #[]
  for (n, c) in env.constants.map₁.toList do
    if isYUP env n then
      if c matches .axiomInfo _ then own := own.push n
      for a in ← liftCoreM (collectAxioms n) do
        unless axs.contains a do axs := axs.push a
  logInfo m!"axioms of all of YUP: {axs.qsort Name.lt}"
  logInfo m!"axioms added by YUP: {own.qsort Name.lt}"

#main
  sound
  checked_extends
  ranked
  file_sound
  falsity_from_assumptions
  conservative
  checked_file_consistent
  classical_true
  ext_true
  erase_eq
  found_types
  found_same
  found_prop
  Uni.solutions
  unify_iff
  unify_none_iff
  unify_types
  Inf.complete
  Chk.complete
  ChkP.complete
  con_typed_args
  check_iff
  checkP_iff
  check_decides
  checkP_decides
  types_found_iff
  types_instances
  types_most_general
  aeq_sound
  fib_checked
  sorted_checked
  last_checked
  same_unchecked
  larger_unchecked
  nil_unchecked
  cites_hyp
  annotated_hyp
  open_entry
  open_entry_example
  open_annotated
  open_annotation
  open_compare
  fixed_eq
  fixed_eval
  Nf.inst
  UHyp.sound
  USpine.sound
  UPf.sound
  we_know
  found_proof
  closed_hyp
  forall_left
  exists_right
  choose_found
  choose_example
  two_true
  two_false
  acc_sound
  std_ok
  pr_checked_file
  YUP.sound
  YUP.acc_sound
  aeq_iff
  aeq_iff_all
  new_iff
  newP_iff
  sub_tr
  sub_unique
  subP_tr
  subP_unique
  fv_tr
  fvP_tr
  alpha_rule
  alpha_hyp
  old_rule
  Pf.dv
  NFile.OK.tr
  written_sound
  written_falsity
  E_typed
  entails_iff
  Uni.sound
  solve_sat
  entry_fill
  indNat
  indList
  indBool
  indPair
  merge_unsound
  EvSteps.keeps
  EvSteps.val

#axioms
