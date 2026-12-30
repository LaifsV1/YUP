# The planted mistakes that no test noticed

To see how well the tests notice mistakes, 1276 small mistakes were planted in `src`, one at a time. In 0.12.2, 81 of them were not noticed by any test proof. Each was then reviewed: tried on all proofs and on thousands of changed ones, and with files written to show a difference. This is why each was not noticed.

| | Number | Noticed now |
|---|---|---|
| Something false is accepted | 0 found | |
| **It matters**: YUP crashes, or accepts or rejects a proof or file against the rules | 13 | all (3 were in code that was replaced) |
| Noticed only with a bug of YUP | 1 | the bug is fixed |
| Only a message, its lines, or the time changes | 15 | 10 |
| No difference | 52 | |

That a mistake makes no difference was shown by an argument and by many runs, not by a proof. The numbers are those of the mistakes in the review.

## Why they were not noticed

- **The tests stayed away from the limits.** A limit was tested far beyond it, and not exactly at it (65, 66, 764, 765).
- **Two features were not tested together**, e.g. an annotation that renames `P`, and `we get` (39, 40, 312, 820).
- **Each error was tested in one form only**, e.g. `[]` applied to an argument, but not `x :: xs` (926, 934 to 937, 839).
- **The test files are all in the same place**, so mistakes about folders are not seen (1239, 1240, 1272, 1273, 1243).
- **Most cannot be noticed**: the mistake is in a check that always holds, since something before it has checked the same, or in code that is not used.

## The ones that matter

| | Where | The mistake | Why no test noticed it | Noticed now |
|---|---|---|---|---|
| 39 | Checker, `lookup_hyp` | after checking an annotation `[H] : A`, the hypothesis is used as it was stored, not as `A` is written | No proof used `we get` on a hypothesis whose annotation renames the `P` of `forall P : prop`. Only there do the two differ. What is accepted is true, but against the rule. | yes, `valid/weget_annotation_name` |
| 40 | Checker, `lookup_closed` | types that are still unknown in a cited, annotated hypothesis are not fixed | No proof cited an annotated polymorphic equation of unknown type next to another equation that could decide the type. | yes, `checker/cite_annotated_type_unknown` |
| 65 | Checker, evaluation | evaluation stops after 200000 steps, not 100000 | The only test of the limit needs far more than 200000 steps. | yes, `checker/eval_limit_steps_over` |
| 66 | Checker, evaluation | exactly 100000 steps is already too many | No proof took exactly 100000 steps. | yes, `valid/eval_limit_steps_exact` |
| 312 | Types, `unify` | an unknown type is not equal to itself | It needs the same unknown type on both sides, as in `twice id` with `twice : ('a -> 'a) -> nat`. No proof had one. | yes, `valid/unknown_type_twice` |
| 764 | Checker, evaluation | in the size of a result, an application, `::` or pair counts twice | The test of the limit has a result of about 2^40 symbols. No result was just below 100000. | yes, `valid/eval_limit_size_tree` |
| 765 | Checker, evaluation | in the size of a result, `suc` counts twice | The same. | yes, `valid/eval_limit_size_nat` |
| 820 | Checker, `cited_equations` | a cited polymorphic equation is also used at one more unknown type | No proof cited two such equations that share a name with each other, but not with the goal. What is accepted is true, but against the rule. | yes, `checker/cite_chain_other_types` |
| 926 | Checker, `infer_term` | no case for `x :: xs` where a type is inferred: YUP crashes | `[]` was applied like a function in a test, but never `x :: xs`. The file is wrong in any case, so only the message is lost. | yes, `checker/cons_applied` |
| 1214 | Definitions, `check_function` | after a variable that is not used, the next variable of the same entry crashes YUP | In all proofs, the variable that is not used was the last one. The random test `soundness` does notice it. | yes, `valid/def_unused_variable_first` |
| 1239 | TopLevel, imports | the current folder is put in front of a path that is already absolute | Two libraries are taken for one only if folders below the current one repeat the full path of YUP. | gone: the code was replaced |
| 1240 | TopLevel, imports | a relative path is not made absolute | It needs a folder `extra/library` of one's own. No test had one. | gone: the code was replaced |
| 1272 | TopLevel, imports | `.` in a path is kept | It needs YUP to be started as `./yup.exe`, and a folder `extra/library` there. | gone: the code was replaced |

## The one that showed a bug

| | Where | The mistake | Why no test noticed it | Noticed now |
|---|---|---|---|---|
| 1273 | TopLevel, imports | `..` in a path is kept | It is only noticed if YUP is started through a link to its folder. There the mistake is right and YUP was wrong: this is how the bug was found. | gone: the code was replaced |

## Only messages, line breaks or time

| | Where | The mistake | Why no test noticed it | Noticed now |
|---|---|---|---|---|
| 125 | Checker, distinctness | the two terms are not typed again | They were typed before, with the goal. Only the number of an unknown type changes, which can move a line break in a message. | no |
| 167 | Types, `map_pf` | `'a` in the annotation of `by absurdity of [H] : A` is not a fixed type | `A` has to be `Falsity`, which has no types. Only the message for a wrong `A` changes. | yes, `checker/absurd_annotation_type` |
| 282 | Types, `tags_of_term` | variables count as uses of a polymorphic name | They have no type of their own there, so nothing is found for them. Only numbers of unknown types change, which can move a line break. | no |
| 284 | Types, `close` | a number is used up each time that an unknown type occurs | Numbers are not shown, but can move a line break. | no |
| 291 | Types, `params` | unknown types count as type parameters | It needs an unknown type in a hypothesis, which there is only in a proof after `because` that is not simple, and is rejected. Only the message changes. | yes, `checker/we_know_not_simple_open_type` |
| 294 | Types, `metas_of` | `'a` counts as an unknown type | It cannot be solved, and stays as it is. Only numbers are used up. | no |
| 438 | AlphaEquivalence, `subs_prop` | substitution under `forall` always renames the variable | The result is the same up to the name. Only a message shows another name. | yes, `checker/alpha_name_kept` |
| 444 | AlphaEquivalence, `subs_propvar` | the same for `we get` | The same. | yes, `checker/alpha_name_kept_prop` |
| 731 | Checker, evaluation | the size of a result is counted a little too far | The answer is the same. It takes longer for a very large, nested result. | no |
| 839 | Checker, evaluation | the message says `by evaluation` for `evaluation on` | No test had this error with `evaluation on`. | yes, `checker/evaluation_on_not_equation` |
| 934 | Checker, `check_term` | no case of its own for `x :: xs` where the type is not a list | It is still rejected, with a worse message. No test had this error. | yes, `checker/cons_as_nat` |
| 936 | Checker, `check_term` | the same for `[]` | The same. | yes, `checker/nil_as_nat` |
| 937 | Checker, `check_term` | the same for a pair | The same. | yes, `checker/pair_as_nat` |
| 1060 | Definitions, `cycles` | two cycles of functions count as one if one calls the other | The same functions are rejected, but with one warning in place of two. No test had two cycles. | yes, `valid/def_two_cycles` |
| 1243 | TopLevel, imports | a message shows the full path of a library that a library imports | No test had an error in such a library. | yes, `imports/nested_error_name` |

## No difference

| | Where | The mistake | Why no test noticed it |
|---|---|---|---|
| 33 | Checker, `check_prop` | a proposition `P` of another type than `prop` is accepted | The parser only accepts names with a capital letter of type `prop`. |
| 57 | Checker, `constructor_app` | a constructor with too few arguments is accepted | The term was typed before, which fails for too few arguments. |
| 58 | Checker, `constructor_app` | a constructor of another type is accepted | The term was typed before, so it is a constructor of this type. |
| 60 | Checker, `match_term` | variables are put at the end of the list, not at the front | The order matters only if a variable is there twice, and such definitions are not used. |
| 132 | AlphaEquivalence, `swap_term` | `(x z)` does not turn `z` into `x` | `z` is always a new name, so it does not occur. The random test does notice it. |
| 170 | Types, `map_pf` | annotations in (⊃L) are not handled | The rule is not used: there is no syntax for it. |
| 241 | Helper, `remove_all_assoc` | removes everything | Nothing uses this function. |
| 242 | Helper, `remove_all_assoc` | removes nothing | Nothing uses this function. |
| 264 | Types, `close` | a name gets a new entry although its type is the same | Names are compared by name and type, which are the same. |
| 266 | Types, `is_meta` | also looks at the first letter of an empty name | No name is empty. |
| 288 | Types, `resolve` | `'a` is also looked for among the solved types | Only unknown types are ever solved. |
| 292 | Types, `map_params` | also replaces unknown types | It is only used where there are none. |
| 293 | Types, `instance` | a name gets a new entry although its type has no parameters | As 264. |
| 295 | Types, `close` | as 264, always | As 264. |
| 345 | Types, `map_pf` | no case for (⊃L) | There is no syntax for it. |
| 352 | Types, `map_pf` | no case for (∀L) | There is no syntax for it. |
| 396 | Types, `instance` | no case of its own for a proposition without type parameters | The general case then replaces nothing. |
| 419 | AlphaEquivalence, `swap_term` | as 132 | As 132. |
| 423 | AlphaEquivalence, `swap_prop` | as 132, for `forall` | As 132. |
| 427 | AlphaEquivalence, `swap_prop` | as 132, for `exists` | As 132. |
| 431 | AlphaEquivalence, `swap_propvar` | as 132, for `P` | The new name does not occur. |
| 435 | AlphaEquivalence, `swap_propvar` | as 132, for `forall P : prop` | The new name does not occur. |
| 577 | AlphaEquivalence, `lookup_hyps_result` | a case is deleted | Nothing uses this function. |
| 578 | AlphaEquivalence, `some_alpha_equiv_result` | the case without an annotation is deleted | It is only called with one. |
| 601 | CongruenceClosure, `fresh_c` | new constants are numbered 2, 4, 6, ... | They are still different, and never shown. |
| 702 | Checker, `match_type` | "the same name and as many parameters" becomes "or" | Only a type and an instance of it are ever compared, so both always hold. |
| 704 | Checker, `constructor_app` | as 58, with "or" | As 57 and 58: all conditions always hold. |
| 705 | Checker, `constructor_app` | as 704, for the parameters of the type | As 704. |
| 706 | Checker, `match_term` | an instance is also made when nothing is replaced | It is then the same name as before. |
| 746 | Checker, `is_sig` | a variable that is not found counts as a name of `Signatures` | It has just been found, in the line before. |
| 749 | Checker, `lookup_closed` | an unknown type becomes a type parameter, not a fixed type | The equation is only used for this step, where both only equal themselves. |
| 753 | Checker, `cited_equations` | the same, for a cited polymorphic equation | As 749. |
| 759 | Checker, (∀L) | the same | There is no syntax for it. |
| 769 | Checker, `match_type` | different types match | As 702: they are never different. |
| 790 | Checker, `infer_term` | a check for constructors is switched off | Constructors are always sent to another function before. |
| 810 | Checker, `instance_name` | an entry is written again if it is there | The same value is written. |
| 817 | Checker, `canon_name` | an entry is written again if it is there | The same value is written. |
| 847 | Checker, `infer_term` | `'a` applied to an argument is treated as an unknown type | `'a` is not a function type in any case, so it is rejected with the same message. |
| 848 | Checker, `check_term` | `'a` is treated as an unknown type for `[]`, `::` and pairs | The same: `'a` equals nothing else. |
| 851 | Checker, `match_term` | as 706, always | As 706. |
| 900 | Checker, `match_type` | no case for types that do not match | As 702: they always do. |
| 902 | Checker, `match_type` | the same, for the parameters of a type | As 702. |
| 916 | Checker, `is_sig` | no case for a variable that is not found | As 746. |
| 918 | Checker, `is_sig` | the same | As 746. |
| 941 | Checker, `check_constructor` | no case for a constructor that is not found | The caller has just found it. |
| 942 | Checker, `check_constructor` | no case for too many arguments | They are rejected before. |
| 1046 | Checker, induction | no case for a type that is not declared | The goal is about this type, and its types were checked. |
| 1089 | Definitions, `defining` | a use of `f` that does not fit the type of `f` counts as one that does | Every use gets its type from that of `f`. |
| 1111 | Definitions, `missing` | no case of its own for no equations | The general case gives the same. |
| 1136 | Definitions, `constructors_of` | the number of parameters of a type is not compared | It was checked when the type was read. |
| 1269 | TopLevel, `check_file` | no case for `Imports` | The imports were replaced by the files before. |
| 1274 | TopLevel, `parse_from` | a file is not closed after an error | YUP ends then. |

## Code that is not used

The review found code that nothing uses: `remove_all_assoc` in `Helper.ml`, `lookup_hyps_result` in `AlphaEquivalence.ml`, and the cases for (⊃L) and (∀L), which are kept on purpose. The cases that cannot happen are kept as well: they would give an error, and not a wrong result, if something before them changed.
