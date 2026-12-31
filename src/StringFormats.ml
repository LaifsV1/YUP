(* String formats for printing proofs and errors *)
(* author: Yu-Yang Lin *)
open AbstractSyntax
open Printf
open Lexing

exception SyntaxError of string * pos_range
exception ParseError of string * pos_range

(**************************)
(*** LINES OF A MESSAGE ***)
(**************************)
(* a message is written with @, where a line can end, and @[ and @] around it. It is split into lines when it is
   printed (layout), since its types are numbered then; until then, each @, is the character line_end *)
let line_end = '\001'

let message (fmt : ('a,unit,string) format) :('a) =
  let marked s =
    let n = String.length s in
    let out = Buffer.create n in
    let rec go i =
      if i < n then
        if s.[i] = '@' && i+1 < n && List.mem s.[i+1] ['[';']';',']
        then ((if s.[i+1] = ',' then Buffer.add_char out line_end); go (i+2))
        else (Buffer.add_char out s.[i]; go (i+1)) in
    go 0; Buffer.contents out in
  sprintf (Scanf.format_from_string (marked (string_of_format fmt)) fmt)

(* a line ends where the next part does not fit any more *)
let split_lines (msg : string) :(string) =
  let width = 78 in
  let out = Buffer.create (String.length msg) in
  let add column part =                          (* column is where the last line ends *)
    let first = (try String.index part '\n' with Not_found -> String.length part) in
    let column = if column > 0 && column + first > width then (Buffer.add_char out '\n'; 0) else column in
    Buffer.add_string out part;
    (try String.length part - String.rindex part '\n' - 1 with Not_found -> column + String.length part) in
  ignore (List.fold_left add 0 (String.split_on_char line_end msg));
  Buffer.contents out

(***********************************)
(*** FORMATED STRING FROM INPUTS ***)
(***********************************)

(* positions in imported files name the file; the file being checked has no name in its positions *)
let line_sprintf p1 p2 = sprintf "(%sline %d , col %d) to (line %d , col %d)"
                            (if p1.pos_fname = "" then "" else "file " ^ p1.pos_fname ^ " , ")
                            (p1.pos_lnum) (p1.pos_cnum - p1.pos_bol) (p2.pos_lnum) (p2.pos_cnum - p2.pos_bol)

(*all proof sprintf formatted functions*)
let proof_sf_TruthR      = "tt"
let proof_sf_FalsityL    = message "@[by absurdity of %s @]"
let proof_sf_AndL        = message "@[we know ( %s , %s ) because %s . @,%s @]"
let proof_sf_AndR        = message "@[( %s , @,%s )@]"
let proof_sf_OrL         = message "@[since %s then either : @, case on the left : @[%s .@, %s @] @, case on the right : @[ %s .@, %s @] @]"
let proof_sf_OrR1        = message "@[%s @,on the left @]"
let proof_sf_OrR2        = message "@[%s @,on the right @]"
let proof_sf_ImpliesL    = message "@[%s .@, %s because %s .@, %s @]" (***NOT IN USE***)
let proof_sf_ImpliesR    = message "@[assume %s .@, %s @]"
let proof_sf_By          = message "@[by %s @]"
let proof_sf_Therefore   = message "@[%s @, therefore %s @]"
let proof_sf_ExistsR     = message "@[choose %s . @,%s @]"
let proof_sf_ExistsL     = message "@[we know %s with %s because %s . @,%s @]"
let proof_sf_ForallR     = message "@[assume %s : %s .@, %s @]"
let proof_sf_ForallL     = message "@[let %s = %s with %s in @,%s @]" (***NOT IN USE***)
let proof_sf_ByIndNat    = message "@[by induction on nat : @,case zero : %s @,case (suc %s) : %s .@, %s @]"
let proof_sf_ByIndList   = message "@[by induction on list : @,case [] : %s @,case (%s :: %s) : %s .@, %s @]"
let proof_sf_ByIndBool   = message "@[by induction on bool : @,case true : %s @,case false : %s @]"
let proof_sf_ByEq        = message "@[equality on ( %s ) @]"
let proof_sf_ByEval      = message "@[evaluation on ( %s ) @]"
let proof_sf_HypLabel    = message "@[we know %s : %s @,because %s .@, %s@]"
let proof_sf_SpineApp    = message "@[%s with ( %s )@]"
let proof_sf_Instantiate = message "@[we get %s : %s @,instantiating %s with ( %s ) .@, %s @]"
let proof_sf_Todo        = message "@[TODO@]"


(***************************)
(*** TO STRING FUNCTIONS ***)
(***************************)

let rec to_string_tp (tau : tp) :(string) =
  match tau with
  | Bool -> "bool"
  | Nat  -> "nat"
  | List  x -> sprintf "(%s list)" (to_string_tp x)
  | Prop -> "prop"
  | Arrow (a,b)->  sprintf "(%s -> %s)" (to_string_tp a) (to_string_tp b)
  | TypeVar x  -> x
  | PairType (a,b) -> sprintf "(%s * %s)" (to_string_tp a) (to_string_tp b)
  | Data (n,[])    -> n
  | Data (n,[a])   -> sprintf "(%s %s)" (to_string_tp a) n
  | Data (n,ps)    -> sprintf "((%s) %s)" (String.concat " , " (List.map to_string_tp ps)) n
  | TyParam x      -> x

(* an instance of a polymorphic name is printed as the name *)
let strip (x : var) :(var) = try String.sub x 0 (String.index x '@') with Not_found -> x

let rec to_string_term ((_,t) : term) :(string) =
  match t with
  | Var x     -> strip x
  | App (f,x) -> sprintf "(%s %s)" (to_string_term f) (to_string_term x)
  | Boolean true -> "true"
  | Boolean false -> "false"
  | Zero          -> "zero"
  | Suc n         -> sprintf "(suc %s)" (to_string_term n)
  | Nil           -> "nil"
  | Cons (x,xs)   -> sprintf "(%s :: %s)" (to_string_term x) (to_string_term xs)
  | Pair (v,v')   -> sprintf "(%s , %s)" (to_string_term v) (to_string_term v')

let rec to_string_npterm (t : npTerm) :(string) =
  match t with
  | Var x     -> strip x
  | App (f,x) -> sprintf "(%s %s)" (to_string_npterm f) (to_string_npterm x)
  | Boolean true -> "true"
  | Boolean false -> "false"
  | Zero          -> "zero"
  | Suc n         -> sprintf "(suc %s)" (to_string_npterm n)
  | Nil           -> "nil"
  | Cons (x,xs)   -> sprintf "(%s :: %s)" (to_string_npterm x) (to_string_npterm xs)
  | Pair (v,v')   -> sprintf "(%s , %s)" (to_string_npterm v) (to_string_npterm v')

(* applies f to each name in s *)
let map_names (f : string -> string) (s : string) :(string) =
  let name c = match c with 'A'..'Z' | 'a'..'z' | '0'..'9' | '_' | '\'' -> true | _ -> false in
  let n = String.length s in
  let rec stop i = if i < n && name s.[i] then stop (i+1) else i in
  let rec go i =
    if i >= n then []
    else if name s.[i] then let j = stop i in f (String.sub s i (j-i)) :: go j
    else String.make 1 s.[i] :: go (i+1) in
  String.concat "" (go 0)

(* a bound variable that YUP renamed (_var_n_) is printed as base, or base1 , base2 , ... : the first that
   is not in the printed proposition s after the quantifier *)
let readable (base : var) (x : var) (s : string) :(var * string) =
  if x.[0] <> '_' then (x,s)
  else
    let used = ref [] in
    let _ = map_names (fun y -> used := y :: !used; y) s in
    let rec first i = let y = if i = 0 then base else base ^ string_of_int i in
                      if List.mem y !used then first (i+1) else y in
    let y = first 0 in
    (y,map_names (fun z -> if z = x then y else z) s)

let rec to_string_prop ((p,a) : prop) :(string) =
  match a with
  |Truth -> "Truth"
  | Falsity -> "Falsity"
  | And (a,b) -> sprintf "(%s and %s)" (to_string_prop a) (to_string_prop b)
  | Or  (a,b) -> sprintf "(%s or %s)" (to_string_prop a) (to_string_prop b)
  | Implies (a,b) -> sprintf "(%s => %s)" (to_string_prop a) (to_string_prop b)
  | Eq   (t,e,tau) -> sprintf "(%s = %s : %s)" (to_string_term t) (to_string_term e) (to_string_tp tau)
  | Forall (x,tau,a) -> let (x,s) = readable "x" x (to_string_prop a) in sprintf "(forall %s : %s . %s)" x (to_string_tp tau) s
  | Exists (x,tau,a) -> let (x,s) = readable "x" x (to_string_prop a) in sprintf "(exists %s : %s . %s)" x (to_string_tp tau) s
  | PropVar x -> x
  | ForallProp (x,a) -> let (x,s) = readable "P" x (to_string_prop a) in sprintf "(forall %s : prop . %s)" x s
  | TermProp t -> sprintf "{%s}" (to_string_term t)

let to_string_hvar ((h,a) : hvar) :(string) =
  match a with
  | Some a -> sprintf "%s : %s" h (to_string_prop a)
  | None   -> h

let rec to_string_hs (hs : hvar list) :(string) =
  match hs with
  | []    -> ""
  | h::[] -> sprintf "%s" (to_string_hvar h)
  | h::hs -> sprintf "%s ; %s" (to_string_hvar h) (to_string_hs hs)

let rec to_string_spine (sp : spine) =
  match sp with
  | []    -> ""
  | s::[] -> (match s with
              | SpineT t -> sprintf "%s" (to_string_term t)
              | SpineH h -> sprintf "%s" (to_string_hvar h))
  | s::sp -> (match s with
              | SpineT t -> sprintf "%s ; %s" (to_string_term t) (to_string_spine sp)
              | SpineH h -> sprintf "%s ; %s" (to_string_hvar h) (to_string_spine sp))

let rec to_string_prop_instance (xs : prop_instance) :(string) =
  match xs with
  | []        -> ""
  | (x,a)::[] ->  sprintf "%s is %s" x (to_string_prop a)
  | (x,a)::xs ->  sprintf "%s is %s ; %s" x (to_string_prop a) (to_string_prop_instance xs)

(*highest number of inputs is 5 so I had to add empty arguments*)
let rec to_string_pf ((_,p) : pf) :(string) =
  match p with
  | TruthR                 -> proof_sf_TruthR
  | FalsityL h             -> proof_sf_FalsityL (to_string_hvar h)
  | AndL ((h1,h2),h,p)     -> proof_sf_AndL (to_string_hvar h1) (to_string_hvar h2)
                                            (to_string_hvar h) (to_string_pf p)
  | AndR (p,q)             -> proof_sf_AndR (to_string_pf p) (to_string_pf q)
  | OrL (h,(h1,p),(h2,q))  -> proof_sf_OrL (to_string_hvar h)
                                           (to_string_hvar h1) (to_string_case p)
                                           (to_string_hvar h2) (to_string_pf q)
  | OrR1 p                 -> proof_sf_OrR1 (to_string_pf_brackets p)
  | OrR2 q                 -> proof_sf_OrR2 (to_string_pf_brackets q)
  | ImpliesL (p,(h1,h2),q) -> proof_sf_ImpliesL (to_string_pf p)
                                                (to_string_hvar h1) (to_string_hvar h2)
                                                (to_string_pf q)
  | ImpliesR (h,p)         -> proof_sf_ImpliesR (to_string_hvar h) (to_string_pf p)
  | By h                   -> proof_sf_By (to_string_hvar h)
  | Therefore (p,a)        -> proof_sf_Therefore (to_string_pf_brackets p) (to_string_prop a)
  | ExistsR (t,p)          -> proof_sf_ExistsR (to_string_term t) (to_string_pf p)
  | ExistsL ((x,h'),h,p)   -> proof_sf_ExistsL (to_string_hvar h') x
                                               (to_string_hvar h)
                                               (to_string_pf p)
  | ForallR ((x,tau),p)    -> proof_sf_ForallR x (to_string_tp tau) (to_string_pf p)
  | ForallPropR (x,p)      -> proof_sf_ForallR x "prop" (to_string_pf p)
  | ForallL (h',h,t,p)     -> proof_sf_ForallL (to_string_hvar h')
                                               (to_string_hvar h)
                                               (to_string_term t)
                                               (to_string_pf p)
  | ByIndNat  (p,(n,h,q))      -> proof_sf_ByIndNat (to_string_case p)
                                                    n (to_string_hvar h) (to_string_pf q)
  | ByIndList (p,((x,xs),h,q)) -> proof_sf_ByIndList (to_string_case p)
                                                     x xs (to_string_hvar h) (to_string_pf q)
  | ByIndBool (p,q)            -> proof_sf_ByIndBool (to_string_case p) (to_string_pf q)
  | ByIndData (n,cases)        -> message "@[by induction on %s : %s@]" n
                                    (String.concat ""
                                       (List.map (fun (_,c,xs,hs,p) ->
                                            message "@,case (%s) : %s%s "
                                                    (if c = "," then String.concat " , " xs else String.concat " " (c::xs))
                                                    (if hs = [] then ""
                                                     else String.concat " , " (List.map to_string_hvar hs) ^ " . ")
                                                    (to_string_case p)) cases))
  | ByEq hs                    -> proof_sf_ByEq (to_string_hs hs)
  | ByEval []                  -> "by evaluation"
  | ByEval hs                  -> proof_sf_ByEval (to_string_hs hs)
  | HypLabel (h,a,p,q)         -> proof_sf_HypLabel h (to_string_prop a)
                                                    (to_string_pf p)
                                                    (to_string_pf q)
  | SpineApp (h,sp)            -> proof_sf_SpineApp (to_string_hvar h) (to_string_spine sp)
  | Instantiate (h',a,h,xs,p)  -> proof_sf_Instantiate h' (to_string_prop a)
                                                       (to_string_hvar h)
                                                       (to_string_prop_instance xs)
                                                       (to_string_pf p)
  | Distinctness -> "by distinctness"
  | Injectivity -> "by injectivity"
  | Todo -> proof_sf_Todo

(* in brackets if it ends with the rest of a proof or with a case, to which the text after it would belong *)
and to_string_pf_brackets (p : pf) :(string) =
  match snd p with
  | AndL _ | OrL _ | ImpliesL _ | ImpliesR _ | ExistsR _ | ExistsL _ | ForallR _ | ForallPropR _ | ForallL _
  | ByIndNat _ | ByIndList _ | ByIndBool _ | ByIndData _ | HypLabel _ | Instantiate _ -> sprintf "(%s)" (to_string_pf p)
  | _ -> to_string_pf p

and to_string_case (p : pf) :(string) =
  match snd p with
  | ByIndData _ -> to_string_pf_brackets p                        (*it would also take the cases after it*)
  | _ -> to_string_pf p


(**********************)
(*** ERROR MESSAGES ***)
(**********************)

let alpha_equiv_error (a : prop) (b : prop) :(string) =
  if to_string_prop a = to_string_prop b
  then message "@['%s' @, is not an equivalent proposition to @,'%s': @,they are written alike, @,but use a polymorphic name at different types.@]" (to_string_prop a) (to_string_prop b)
  else message "@['%s' @, is not an equivalent proposition to @,'%s'.@]" (to_string_prop a) (to_string_prop b)

let var_not_fresh (x : var) :(string) =
  message "@[Variable @,'%s' @,is already used in the goal or a hypothesis (variable not fresh), use a new name.@]" x

let ctx_not_found (x : var) :(string) =
  message "@[Variable @,'%s' @,is not in scope (missing variable).@]" x

let hyp_unused = "'[_]' is the name of a hypothesis that is not used: give it another name to use it."

let hyp_not_found (h : hvar) :(string) =
  message "@[Hypothesis @,'%s' @,is not in scope (missing hypothesis).@]" (to_string_hvar h)

let etails_error ((t,t') : (npTerm * npTerm)) :(string) =
  message "@[Could not prove that @,'%s' and @,'%s' are equal with 'equality on'.@]" (to_string_npterm t) (to_string_npterm t')

let evaluation_not_equal ((t,t') : (npTerm * npTerm)) (unchecked : var list) :(string) =
  let msg = if to_string_npterm t = to_string_npterm t'
            then message "@[Evaluation gives @,'%s' on both sides, @,but the two use a polymorphic name at different types, @,so they are not equal in proof by evaluation.@]" (to_string_npterm t)
            else message "@[Evaluation gives @,'%s' and @,'%s', @,which are not equal in proof by evaluation.@]" (to_string_npterm t) (to_string_npterm t') in
  if unchecked = [] then msg
  else message "%s \n@[The equations for %s were not used, @,since they are unchecked (see the warning).@]" msg (String.concat " and " unchecked)

(* the type of f in the goal is not known, and the hypothesis h is about f at the type tau only *)
let goal_type_unknown (f : var) (h : var) (tau : tp) :(string) =
  message "@[The type of '%s' in the goal is not known, @,so the goal has to hold for every type, @,but '%s' is only about '%s' of type '%s'. @,If you mean this type, use a variable of a known type in the goal, @,e.g. xs in place of [], with 'forall xs : nat list . xs = [] : nat list => ...'. @,If you mean every type, cite facts that hold for every type.@]" f h f (to_string_tp tau)

(* the hypotheses hs are about every type, and share the name f, which is not in the goal *)
let cited_types_unknown (h : var) (h' : var) (f : var) (tau : tp) :(string) =
  message "@['%s' and '%s' are both about '%s' at every type, @,and nothing says which one to use, @,so each is used at a type of its own. @,To choose one, e.g. nat, @,write before this @,'we know [type] : %s = %s : %s because by evaluation .' @,and cite '[type]' as well.@]" h h' f f f (to_string_tp tau)

let evaluation_limit (t : npTerm) (n : int) :(string) =
  message "@[Stopping because this term took more than %d steps: @,'%s'. @,The equation may still be true: @,prove smaller parts with @,'we know [A] : ... because by evaluation .' @,and combine them with 'equality on'.@]" n (to_string_npterm t)

let evaluation_size (t : npTerm) (n : int) :(string) =
  message "@[Stopping because the result of evaluating this term has more than %d symbols: @,'%s'. @,The equation may still be true: @,prove smaller parts with @,'we know [A] : ... because by evaluation .' @,and combine them with 'equality on'.@]" n (to_string_npterm t)

let too_deep = "The file has terms, propositions or proofs that are nested too deeply for YUP to check."

let term_not_function (e : term) (v : term) :(string) =
  let e_s = (to_string_term e) in
  message "@[Term @,'%s' is not of type 'a->b' in @,'%s %s', @,you can only apply to functions.@]" e_s e_s (to_string_term v)

let cons_inference_error = "Couldn't infer the type, did you try using a list as a function?"
let nil_inference_error = "Couldn't infer the type, did you try using a list as a function?"
let pair_inference_error = "Couldn't infer the type, did you try using a pair as a function?"

let internal_error = "Internal error, you shouldn't have reached this error. Attempted to infer non-inferable type, please contact the maintainer of the checker."

let term_not_of_type (t : term) (tau : tp) :(string) =
  message "@[Expected term of type @,'%s' but got term @,'%s' of different type.@]"
          (to_string_tp tau) (to_string_term t)

let term_of_type (t : term) (tau : tp) (tau' : tp) :(string) =
  message "@[Expected term of type @,'%s' but got term @,'%s' of type '%s'.@]"
          (to_string_tp tau') (to_string_term t) (to_string_tp tau)

let apply_spine_error (sarg : spine_arg) (a : prop) :(string) =
  match sarg with
  | SpineH h -> message "@[Expected implication proposition (=>) to use hypothesis '%s' but got proposition '%s'.@]"
                        (to_string_hvar h) (to_string_prop a)
  | SpineT t -> message "@[Expected universal quantifier (forall) to use term '%s' but got proposition '%s'.@]"
                        (to_string_term t) (to_string_prop a)


let argument_missing_error (h : hvar) (a : prop) (goal : prop) :(string) =
  let missing = match snd a with
    | Forall (x,tau,b) -> message "an argument for @,'forall %s : %s'" (fst (readable "x" x (to_string_prop b))) (to_string_tp tau)
    | Implies (b,_)    -> message "a hypothesis for @,'%s'" (to_string_prop b)
    | _                -> "an argument" in
  message "@['%s' @,still needs %s, @,so far it gives @,'%s', @,and the goal is @,'%s'.@]" (fst h) missing (to_string_prop a) (to_string_prop goal)

let not_simple_proof (p : pf) :(string) =
  message "@[Expected a simple proof: @,'tt', @,'(p , q)', @,'p on the left', @,'p on the right', @,'equality on ([A] ; [B])', @,'by evaluation', @,'evaluation on ([A] ; [B])', @,'by [H]', @,'[H] with (s)', @,'by distinctness', @,'by injectivity', @,'choose t . p', @,'p therefore A' @,or 'TODO'; @,but got '%s'.@]" (to_string_pf p)

let proof_not_of_type (p : pf) (a : prop) =
  message "@['%s' is not of type @,'%s', @,proofs must match the proposition being proven.@]" (to_string_pf p) (to_string_prop a)

let hyp_of_type (h : hvar) (a : prop) (c : string) :(string) =
  message "@[Expected hypothesis for @,'%s' but @,'%s' points to proposition @,'%s'.@]" c (to_string_hvar h) (to_string_prop a)

let hyp_not_eq (h : hvar) (a : prop) (tau : tp) :(string) =
  hyp_of_type h a (sprintf "t=t:%s" (to_string_tp tau))

let encountered_while (caller : string) (res : 'a result) :('a result) =
  match res with
  | Ok a          -> return a
  | Wrong (msg,p) -> let new_msg = sprintf "%s \nEncountered while %s." msg caller
                     in Wrong (new_msg,p)

let forall_type_mismatch (x : var) (tau : tp) (tau' : tp) :(string) =
  message "@[Variable @,'%s' @,is assumed of type '%s' but the proposition quantifies over type '%s'.@]"
          x (to_string_tp tau) (to_string_tp tau')

let instantiate_not_forall (x : var) (a : prop) :(string) =
  message "@[Expected a proposition of the form @,'forall %s : prop . ...' @,to instantiate '%s' but got @,'%s'. @,Only propositions that hold for every proposition (forall P : prop) can be instantiated.@]"
          x x (to_string_prop a)

let instantiate_wrong_name (x : var) (y : var) (a : prop) :(string) =
  message "@[Expected 'forall %s : prop' @,but the next quantifier in @,'%s' @,is 'forall %s : prop', @,write '%s is ...' instead.@]"
          x (to_string_prop a) y y

let constructor_too_many_args (c : var) (n : int) :(string) =
  message "@[Constructor @,'%s' @,takes %d argument(s), but is applied to more.@]" c n

let constructor_as_variable (x : var) :(string) =
  message "@['%s' @,is a constructor of a declared type, @,it cannot be used as a variable name.@]" x

let type_not_declared (n : var) :(string) =
  message "@[Type @,'%s' @,is not declared, @,declare it in a 'Types' section first.@]" n

let type_wrong_arity (n : var) (expected : int) (got : int) :(string) =
  message "@[Type @,'%s' @,takes %d type parameter(s), but is given %d.@]" n expected got

let type_param_not_allowed (a : var) :(string) =
  message "@[Type parameter @,'%s' @,is not a parameter of the type being declared; @,add it to its parameters, e.g. ('a , 'b) t.@]" a

let type_already_declared (n : var) :(string) =
  message "@[Type @,'%s' @,is already declared.@]" n

let type_param_repeated (a : var) :(string) =
  message "@[Type parameter @,'%s' @,is repeated.@]" a

let constructor_already_used (c : var) :(string) =
  message "@[Constructor @,'%s' @,is already a constructor or a variable, @,use a new name.@]" c

let type_recursive_not_direct (n : var) (arg : tp) (self : tp) :(string) =
  message "@[Type @,'%s' @,can only be used in its own constructors as a whole argument of type @,'%s', @,but it appears in @,'%s'.@]"
          n (to_string_tp self) (to_string_tp arg)

let type_no_base_case (n : var) :(string) =
  message "@[Every constructor of @,'%s' @,has an argument of type '%s', @,so it would have no values. @,Add a constructor without one, e.g. a leaf or an empty case.@]" n n

let induction_on_abstract (n : var) :(string) =
  message "@[Type @,'%s' @,is abstract (declared without constructors), @,so there is no induction on it.@]" n

(* the constructor of pairs is written (a , b) *)
let constructor_name (c : var) :(string) = if c = "," then "( , )" else c

let induction_unknown_case (c : var) (n : var) :(string) =
  message "@['%s' @,is not a constructor of '%s'.@]" (constructor_name c) n

let induction_duplicate_case (c : var) :(string) =
  message "@[There are two cases for constructor @,'%s'.@]" (constructor_name c)

let induction_missing_case (c : var) :(string) =
  message "@[Missing the case for constructor @,'%s'.@]" (constructor_name c)

let induction_case_arity (c : var) (n : int) (got : int) :(string) =
  message "@[Constructor @,'%s' @,takes %d argument(s), but the case names %d variable(s).@]" (constructor_name c) n got

let induction_case_hyps (c : var) (n : int) (got : int) :(string) =
  message "@[The case for @,'%s' @,has %d induction hypothesis(es), one for each argument of the type being proven, but names %d.@]" (constructor_name c) n got

let distinct_not_shape (a : prop) :(string) =
  message "@['by distinctness' proves that different constructors are never equal, @,'c ... = d ... : T => Falsity', @,e.g. 'leaf = node l x r : tree => Falsity', @,but the proposition is @,'%s'.@]" (to_string_prop a)

let injective_not_shape (a : prop) :(string) =
  message "@['by injectivity' proves that a constructor's arguments are equal when its values are, @,'c t_1 ... t_n = c u_1 ... u_n : T => t_i = u_i : T_i', @,or all of these joined by 'and', @,e.g. 'node l x r = node l2 x2 r2 : tree => x = x2 : nat', @,but the proposition is @,'%s'.@]" (to_string_prop a)

let not_constructor_application (t : term) (tau : tp) :(string) =
  message "@[Expected a constructor of @,'%s' @,applied to all its arguments, @,but got @,'%s'.@]" (to_string_tp tau) (to_string_term t)

let distinct_same_constructor (c : var) :(string) =
  message "@[Both sides are built by the same constructor @,'%s', @,'by distinctness' needs different constructors (for the same constructor, use 'by injectivity').@]" c

let injective_different_constructors (c : var) (d : var) :(string) =
  message "@[The sides are built by different constructors @,'%s' and '%s', @,'by injectivity' needs the same constructor (for different constructors, use 'by distinctness').@]" c d

let injective_no_arguments (c : var) :(string) =
  message "@[Constructor @,'%s' @,has no arguments, so there is nothing to conclude by injectivity.@]" c

let injective_wrong_conclusion (eqs : prop list) (b : prop) :(string) =
  message "@[Expected one of @,%s, @,or all of them joined by 'and' in this order, @,but got @,'%s'.@]"
          (String.concat ", " (List.map (fun e -> "'" ^ to_string_prop e ^ "'") eqs)) (to_string_prop b)

let not_Prop (x : var) (t : tp) :(string) =
  message "@[Expected type 'prop' but got variable @,'%s' of type '%s'.@]" x (to_string_tp t)


(************************)
(*** WARNING MESSAGES ***)
(************************)
(* the types that YUP names itself, ?n (not known yet) and '_n (one unknown type), numbered from 1 in each message;
   names of hypotheses, in square brackets, are left as they are *)
let number_types (msg : string) :(string) =
  let n = String.length msg in
  let out = Buffer.create n and seen = ref [] in
  let digit i = i < n && msg.[i] >= '0' && msg.[i] <= '9' in
  let rec go i brackets =
    if i < n then
      let start = if msg.[i] = '?' && digit (i+1) then i+1
                  else if msg.[i] = '\'' && i+1 < n && msg.[i+1] = '_' && digit (i+2) then i+2 else i in
      if start = i || brackets > 0
      then (Buffer.add_char out msg.[i];
            go (i+1) (match msg.[i] with '[' -> brackets+1 | ']' -> max 0 (brackets-1) | _ -> brackets))
      else
        let rec stop j = if digit j then stop (j+1) else j in
        let j = stop start in
        let kind = String.sub msg i (start-i) and name = String.sub msg i (j-i) in
        (if not (List.mem_assoc name !seen)
         then let k = List.length (List.filter (fun (m,_) -> m.[0] = name.[0]) !seen) in
              seen := (name,kind ^ string_of_int (k+1)) :: !seen);
        Buffer.add_string out (List.assoc name !seen);
        go j brackets in
  go 0 0;
  Buffer.contents out

(* the text of a message, as it is printed *)
let layout (msg : string) :(string) = split_lines (number_types msg)

let signature_capital (x : var) (tau : tp) :(string) =
  message "@['%s' @,starts with a capital letter, so it is a proposition, and its type must be 'prop'. @,A name of type @,'%s' @,starts with a lower case letter: @,write '%s'.@]" x (to_string_tp tau) (String.uncapitalize_ascii x)

let signature_redeclared (x : var) (old : tp) (tau : tp) :(string) =
  message "@[Variable @,'%s' @,is already declared, of type '%s', @,and cannot be declared again (here of type '%s'). @,If two libraries need the same function, declare it in one library that both import.@]"
          x (to_string_tp old) (to_string_tp tau)

let import_not_found (name : var) (places : string list) :(string) =
  message "@[Library @,'%s' @,not found, looked for @,%s.@]" name (String.concat " and " (List.map (fun p -> "'" ^ p ^ "'") places))

let import_folder (name : var) (place : string) :(string) =
  message "@[Library @,'%s' @,is not a file: @,'%s' is a folder.@]" name place

let import_cycle (chain : string list) :(string) =
  message "@[Libraries import each other in a cycle: @,%s.@]" (String.concat " imports " chain)

let hypothesis_redefined (h : var) (old : prop) (a : prop) :(string) =
  message "@[[warning]: hypothesis %s @,was already defined as @,'%s', @,from here on it means @,'%s'.@]" h (to_string_prop old) (to_string_prop a)

let incomplete_proof (c : prop) :(string) =
  message "@[[warning]: incomplete proof for @,%s@]" (to_string_prop c)

let definition_ending (strict : bool) (eqs : string) :(string) =
  if strict then sprintf "%s are rejected" eqs else sprintf "%s are accepted unchecked" eqs

let definition_repeated_binder (h : var) (x : var) (ending : string) :(string) =
  message "@[in %s, @,two forall use the name %s; @,%s.@]" h x ending

let definition_unused_variable (h : var) (x : var) (f : var) (ending : string) :(string) =
  message "@[in %s, @,%s is not in the arguments of %s; @,%s.@]" h x f ending

let definition_repeated_variable (h : var) (x : var) (f : var) (ending : string) :(string) =
  message "@[in %s, @,%s appears twice in the arguments of %s; @,%s.@]" h x f ending

let definition_open_type (h : var) (g : var) (f : var) (ending : string) :(string) =
  message "@[in %s, @,%s is used at a type that the type of %s does not fix, @,so %s could have a different value at each type; @,%s.@]" h g f f ending

let definition_overlap (h : var) (h' : var) (call : string) (ending : string) :(string) =
  if h = h' then message "@[two entries with the name %s both apply to %s; @,%s.@]" h call ending
  else message "@[%s and %s both apply to %s; @,%s.@]" h h' call ending

let definition_unapplied (h : var) (f : var) (ending : string) :(string) =
  message "@[in %s, @,%s is used without all its arguments, @,so the checker cannot tell that %s terminates; @,%s.@]" h f f ending

let definition_not_smaller (h : var) (f : var) (call : string) (ending : string) :(string) =
  message "@[in %s, @,the call %s is not on a smaller argument, @,so the checker cannot tell that %s terminates; @,%s.@]" h call f ending

let definition_cycle (fs : var list) (ending : string) :(string) =
  message "@[%s are defined in terms of each other; @,%s.@]" (String.concat " and " fs) ending

let definition_not_exhaustive (f : var) (call : string) :(string) =
  message "@[the equations for %s do not cover %s.@]" f call
