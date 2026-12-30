/- The main theorems and the axioms they use, compared with theorems.expected by run_tests.sh.
   After an intended change: lake env lean ../tests/lean/theorems.lean > ../tests/lean/theorems.expected (in correctness) -/
import YUP
open YUP.Ext
#check @sound
#check @checked_extends
#check @ranked
#check @file_sound
#check @falsity_from_assumptions
#check @conservative
#check @checked_file_consistent
#check @classical_true
#check @ext_true
#check @erase_eq
#check @found_types
#check @found_same
#check @found_prop
#check @aeq_sound
#check @cites_hyp
#check @annotated_hyp
#check @open_entry
#check @open_entry_example
#check @acc_sound
#print axioms sound
#print axioms checked_extends
#print axioms ranked
#print axioms file_sound
#print axioms falsity_from_assumptions
#print axioms conservative
#print axioms checked_file_consistent
#print axioms classical_true
#print axioms ext_true
#print axioms std_ok
#print axioms erase_eq
#print axioms found_types
#print axioms found_same
#print axioms found_prop
#print axioms aeq_sound
#print axioms cites_hyp
#print axioms annotated_hyp
#print axioms open_entry
#print axioms open_entry_example
#print axioms acc_sound
#print axioms pr_checked_file
#print axioms YUP.sound
#print axioms YUP.acc_sound
