(* Well-Formnedness Checker Functions *)
(* author: Yu-Yang Lin *)
(* Read notes for specification of each function *)
open AbstractSyntax
open StringFormats
open Helper
open AlphaEquivalence
open CongruenceClosure
open Format
open Lexing

(******** MODULE-SPECIFIC HELPER FUNCTIONS ********)
(* entails function for By rule, can become more powerful this way *)
(* an error at another position than that of the proposition it is about *)
let error_at (p : pos_range) (r : 'a result) :('a result) =
  match r with
  | Ok x -> Ok x
  | Wrong (msg,_) -> Wrong (msg,p)


(******************** DECLARED TYPES ********************)
(* the types declared so far in 'Types' sections, in order (one file per run) *)
let datatypes : datatype list ref = ref []

let find_datatype (n : var) :(datatype option) =
  try Some (List.find (fun d -> d.dname = n) !datatypes) with Not_found -> None

(* the declared type of a constructor, and its argument types (which may use the type's parameters) *)
let find_constructor (c : var) :((datatype * tp list) option) =
  let rec go ds =
    match ds with
    | [] -> None
    | d :: ds' -> (match d.dctors with
                   | Some cs when List.mem_assoc c cs -> Some (d, List.assoc c cs)
                   | _ -> go ds')
  in go !datatypes

let is_constructor (c : var) :(bool) = find_constructor c <> None

(* the declared type itself, e.g. 'a tree *)
let self_type (d : datatype) :(tp) = Data (d.dname, List.map (fun a -> TyParam a) d.dparams)

(* the type of a constructor: its arguments, curried, then the declared type *)
let constructor_type (d : datatype) (args : tp list) :(tp) =
  List.fold_right (fun a b -> Arrow (a,b)) args (self_type d)

(* replaces the type parameters *)
let rec subst_type (sub : (var * tp) list) (tau : tp) :(tp) =
  match tau with
  | TyParam a       -> (try List.assoc a sub with Not_found -> tau)
  | List t          -> List (subst_type sub t)
  | Arrow (a,b)     -> Arrow (subst_type sub a, subst_type sub b)
  | PairType (a,b)  -> PairType (subst_type sub a, subst_type sub b)
  | Data (n,ps)     -> Data (n, List.map (subst_type sub) ps)
  | Bool | Nat | Prop | TypeVar _ -> tau

(* finds the parameters that make pattern equal to tau *)
let rec match_type (pat : tp) (tau : tp) (sub : (var * tp) list) :((var * tp) list option) =
  match pat , tau with
  | TyParam a , t -> (try if List.assoc a sub = t then Some sub else None
                      with Not_found -> Some ((a,t)::sub))
  | List a , List b -> match_type a b sub
  | Arrow (a,b) , Arrow (c,d)
  | PairType (a,b) , PairType (c,d) -> (match match_type a c sub with
                                        | None -> None
                                        | Some sub' -> match_type b d sub')
  | Data (n,ps) , Data (m,qs) -> if n = m && List.length ps = List.length qs
                                 then List.fold_left2 (fun s p q -> match s with
                                                                    | None -> None
                                                                    | Some s' -> match_type p q s')
                                                      (Some sub) ps qs
                                 else None
  | a , b -> if a = b then Some sub else None

let rec occurs_type (n : var) (tau : tp) :(bool) =
  match tau with
  | Data (m,ps)    -> m = n || List.exists (occurs_type n) ps
  | List t         -> occurs_type n t
  | Arrow (a,b)
  | PairType (a,b) -> occurs_type n a || occurs_type n b
  | Bool | Nat | Prop | TypeVar _ | TyParam _ -> false

(* well-formed types: declared names with the right number of parameters, and
   type parameters only from params (the parameters of the declaration being checked) *)
let rec check_type (params : var list) (tau : tp) (p : pos_range) :(unit result) =
  match tau with
  | Bool | Nat | Prop | TypeVar _ -> return ()
  | List t         -> check_type params t p
  | Arrow (a,b)
  | PairType (a,b) -> (check_type params a p) >> (check_type params b p)
  | TyParam a      -> if List.mem a params then return () else Wrong (type_param_not_allowed a,p)
  | Data (n,ps)    -> (match find_datatype n with
                       | None   -> Wrong (type_not_declared n,p)
                       | Some d -> if List.length ps <> List.length d.dparams
                                   then Wrong (type_wrong_arity n (List.length d.dparams) (List.length ps),p)
                                   else List.fold_left (fun r t -> r >> (check_type params t p)) (return ()) ps)

(* constructor names can never be used as variables, so the terms built by induction keep their meaning *)
let not_constructor_result (x : var) (p : pos_range) :(unit result) =
  if is_constructor x then Wrong (constructor_as_variable x,p) else return ()

(* [notes: section 13] a declaration, checked against the variables psi declared so far *)
let declare_type (psi : ctx) ((p,d) : pos_range * datatype) :(unit result) =
  let self = self_type d in
  let rec distinct xs err =
    match xs with
    | [] -> return ()
    | x :: xs' -> if List.mem x xs' then Wrong (err x,p) else distinct xs' err in
  ((if find_datatype d.dname <> None then Wrong (type_already_declared d.dname,p) else return ()) >>
  (distinct d.dparams type_param_repeated) >>
  (match d.dctors with
   | None    -> return ()
   | Some cs ->
      (distinct (List.map fst cs) constructor_already_used) >>
      (List.fold_left
         (fun r (c,args) ->
          r >>
          (if is_constructor c || List.mem_assoc c psi then Wrong (constructor_already_used c,p) else return ()) >>
          (List.fold_left
             (fun r' arg ->
              r' >>
              (if arg = self then return ()                                     (*a recursive argument*)
               else if occurs_type d.dname arg then Wrong (type_recursive_not_direct d.dname arg self,p)
               else check_type d.dparams arg p))
             (return ()) args))
         (return ()) cs) >>
      (if List.exists (fun (_,args) -> not (List.mem self args)) cs then return ()
       else Wrong (type_no_base_case d.dname,p)))) >>=
  (fun () ->
  (* >>= so that the type is only declared once every check has passed *)
  datatypes := !datatypes @ [d]; return ())


(******************** POLYMORPHIC NAMES ********************)
(* [notes: section 17] the variables of Signatures, always the last entries of psi *)
let signature : ctx ref = ref []

(* x is the Signatures variable, not a local variable of the same name *)
let is_sig (psi : ctx) (x : var) :(bool) =
  let rec index i xs = match xs with
    | [] -> None
    | (y,_) :: xs' -> if y = x then Some i else index (i+1) xs' in
  match index 0 psi with
  | Some i -> i >= List.length psi - List.length !signature
  | None -> false

(* the instances made while checking a written term or proposition, by position *)
let pending : (pos_range * var) list ref = ref []


(******************** CHECK AND INFER TERM FUNCTIONS ********************)
(* term type inference [notes: section 2, 3 and 17.7], (psi |- t => tau); types are compared by unification *)
let rec infer_term (psi : ctx) ((p,t) : term) :(tp result) =
  match t with
  | Zero      -> return Nat                                                              (*nat-zero*)
  | Suc (t')  -> (check_term psi t' Nat) >> (return Nat)                                 (*nat-suc-n*)
  | Var x     -> if is_constructor x then Wrong (internal_error,p)     (*constructors are checked by check_term*)
                 else (match Types.tag_of x with
                       | Some (_,tau) -> return tau                                      (*an instance*)
                       | None ->
                          (lookup_ctx_result psi x p) >>=                                (*var*)
                            (fun tau -> if Types.params tau <> [] && is_sig psi x
                                        then (let tau' = Types.instantiate tau in
                                              pending := (p,Types.new_tag x tau') :: !pending;
                                              return tau')
                                        else return tau))
  | App (e,v) -> (infer_term psi e) >>=                                                  (*application*)
                   (fun te ->
                    match Types.resolve te with
                    | Arrow (a,b) -> (check_term psi v a) >> (return b)
                    | TyParam m when Types.is_meta m ->
                       let a = Types.fresh_meta () and b = Types.fresh_meta () in
                       if Types.unify te (Arrow (a,b)) then (check_term psi v a) >> (return b)
                       else Wrong (term_not_function e v,p)
                    | _           -> Wrong (term_not_function e v,p))
  | Boolean (true)  -> return Bool                                                       (*bool-true*)
  | Boolean (false) -> return Bool                                                       (*bool-false*)
  | Cons (v,v')     -> Wrong (cons_inference_error,p)                                    (*list-hd::tl*)
  | Nil             -> Wrong  (nil_inference_error,p)                                    (*list-empty*)
  | Pair (v,v')     -> Wrong (pair_inference_error,p)                                    (*pairs*)

(* term type checking [notes: section 2, 3 and 17.7], (psi |- t <= tau) *)
and check_term (psi : ctx) ((p,t) : term) (tau : tp) :(unit result) =
  match constructor_spine (p,t) [] with
  | Some (c,args) -> check_constructor psi c args (p,t) tau
  | None ->
  let shape s = (match Types.resolve tau with
                 | TyParam m when Types.is_meta m -> ignore (Types.unify tau s)
                 | _ -> ()) in
  (match t with
   | Cons _ -> shape (List (Types.fresh_meta ()))
   | Nil    -> shape (List (Types.fresh_meta ()))
   | Pair _ -> shape (PairType (Types.fresh_meta (),Types.fresh_meta ()))
   | _      -> ());
  match t , Types.resolve tau with
  | Cons (v,v') , List tau' -> (check_term psi v tau') >>                                (*list-hd::tl*)
                                 (check_term psi v' (List tau'))
  | Cons (v,v') , tau'      -> Wrong (term_not_of_type (p,t) tau',p)
  | Nil         , List tau' -> return ()                                                 (*list-empty*)
  | Nil         , tau'      -> Wrong (term_not_of_type (p,t) tau',p)
  | Pair (v,v') , PairType (t1,t2) -> (check_term psi v t1) >>                           (*pairs*)
                                        (check_term psi v' t2)
  | Pair (v,v') , tau'      -> Wrong (term_not_of_type (p,t) tau',p)
  | t'          , tau'      -> (infer_term psi (p,t')) >>=                               (*inference case*)
                                 (fun tau'' -> if Types.unify tau'' tau'
                                               then (return ())
                                               else Wrong (term_of_type (p,t) (Types.resolve tau'') (Types.resolve tau'),p))

(* c t_1 ... t_k where c is a constructor *)
and constructor_spine ((p,t) : term) (args : term list) :((var * term list) option) =
  match t with
  | App (e,v) -> constructor_spine e (v::args)
  | Var x     -> if is_constructor x then Some (x,args) else None
  | _         -> None

(* [notes: section 13] the parameters of the constructor's type are found from the expected type *)
and check_constructor (psi : ctx) (c : var) (args : term list) ((p,t) : term) (tau : tp) :(unit result) =
  match find_constructor c with
  | None -> Wrong (internal_error,p)
  | Some (d,cargs) ->
     let n = List.length cargs and k = List.length args in
     if k > n then Wrong (constructor_too_many_args c n,p)
     else
       let rec split i xs = if i = 0 then ([],xs) else (match xs with
                                                         | [] -> ([],[])
                                                         | x :: xs' -> let (l,r) = split (i-1) xs' in (x::l,r)) in
       let sub = List.map (fun a -> (a,Types.fresh_meta ())) d.dparams in
       let cargs' = List.map (subst_type sub) cargs in
       let (given,rest) = split k cargs' in
       let rest_type = List.fold_right (fun a b -> Arrow (a,b)) rest (subst_type sub (self_type d)) in
       if not (Types.unify rest_type tau) then Wrong (term_not_of_type (p,t) (Types.resolve tau),p)
       else List.fold_left2 (fun r arg a -> r >> (check_term psi arg a)) (return ()) args given

(* proposition type checking [notes: section 2 and 3] *)
let rec check_prop (psi : ctx) ((p,prop) : prop) :(unit result) =
  match prop with
  | Truth   -> return ()                                                                 (*top-prop*)
  | Falsity -> return ()                                                                 (*bot-prop*)
  | And (a,b)     -> (check_prop psi a) >> (check_prop psi b)                            (*and-prop*)
  | Or (a,b)      -> (check_prop psi a) >> (check_prop psi b)                            (*or-prop*)
  | Implies (a,b) -> (check_prop psi a) >> (check_prop psi b)                            (*implies-prop*)
  | Eq (t,t',tau) -> (check_type (Types.params tau) tau p) >>                             (*eq-prop*)
                       (check_term psi t tau) >> (check_term psi t' tau)
  | Forall (x,tau,a) -> (not_constructor_result x p) >> (check_type (Types.params tau) tau p) >>  (*forall-prop*)
                          (check_prop ((x,tau)::psi) a)
  | Exists (x,tau,a) -> (not_constructor_result x p) >> (check_type (Types.params tau) tau p) >>  (*exists-prop*)
                          (check_prop ((x,tau)::psi) a)
  | ForallProp (x,a) -> check_prop ((x,Prop)::psi) a                                    (*forallprop-prop*)
  | PropVar x     -> (lookup_ctx_result psi x p) >>=
                       (fun t -> (match t with
                                  | Prop -> return ()
                                  | t    -> Wrong (not_Prop x t,p)))
  | TermProp t    -> (check_term psi t Prop)


(******************** ELABORATION ********************)
(* [notes: section 17] a written term or proposition, checked, with each occurrence of a polymorphic
   name replaced by its instance; top: in a top-level entry, unknown types become type parameters *)
let retag ((p,t) : term) :(term) =
  let rec go ((p,t) : term) :(term) =
    (p,match t with
       | Var x -> (try Var (List.assoc p !pending) with Not_found -> t)
       | App (a,b) -> App (go a,go b)
       | Suc a -> Suc (go a)
       | Cons (a,b) -> Cons (go a,go b)
       | Pair (a,b) -> Pair (go a,go b)
       | Boolean _ | Zero | Nil -> t) in
  go (p,t)

let rec retag_prop ((p,a) : prop) :(prop) =
  let r = retag_prop in
  (p,match a with
     | And (b,c)        -> And (r b,r c)
     | Or (b,c)         -> Or (r b,r c)
     | Implies (b,c)    -> Implies (r b,r c)
     | Eq (t,u,tau)     -> Eq (retag t,retag u,tau)
     | Forall (x,tau,b) -> Forall (x,tau,r b)
     | Exists (x,tau,b) -> Exists (x,tau,r b)
     | ForallProp (x,b) -> ForallProp (x,r b)
     | TermProp t       -> TermProp (retag t)
     | Truth | Falsity | PropVar _ -> a)

let elab_prop (top : bool) (psi : ctx) (a : prop) :(prop result) =
  pending := [];
  (check_prop psi a) >>= (fun () -> return (Types.close top (retag_prop a)))

(* a written proposition inside a proof, which must be well formed; left open, so that the types it does not
   fix are fixed by what it is compared with *)
let elab_open (psi : ctx) (a : prop) :(prop result) =
  pending := [];
  (check_prop psi a) >>= (fun () -> return (retag_prop a))

(* without closing: the type may still have unification variables of the hypothesis it is used with *)
let elab_term_open (psi : ctx) (t : term) (tau : tp) :(term result) =
  pending := [];
  (check_term psi t tau) >>= (fun () -> return (retag t))

(* the name of a hypothesis that is not used: it can be given any number of times, and never cited *)
let unused = "[_]"

(* a hypothesis; a stored one with type parameters is a fresh instance, with unification variables
   that the use fixes; a written annotation [H] : A is elaborated, must match, and is what is used *)
let lookup_hyp (psi : ctx) (gamma : hyps) ((h,a) : hvar) (p : pos_range) :(prop result) =
  match (try Some (List.assoc h gamma) with Not_found -> None) with
  | _ when h = unused -> Wrong (hyp_unused,p)                                   (* [notes: section 17.3] *)
  | None -> Wrong (hyp_not_found (h,a),p)
  | Some stored ->
     let b = Types.instance stored in
     (match a with
      | None -> return b
      | Some a -> (elab_open psi a) >>=
                    (fun a' -> (error_at (Helper.getpos a) (alpha_equiv_prop_result a' b)) >> (return a')))

(* the same, with the types it does not fix made fresh: for hypotheses added to gamma *)
let lookup_closed (psi : ctx) (gamma : hyps) (h : hvar) (p : pos_range) :(prop result) =
  (lookup_hyp psi gamma h p) >>= (fun b -> return (Types.close false b))

(* an annotation, compared with the proposition it names *)
let some_alpha_elab (psi : ctx) (a : prop option) (b : prop) :(unit result) =
  match a with
  | None -> return ()
  | Some a -> (elab_open psi a) >>= (fun a' -> some_alpha_equiv_result (Some a') b)


(******************** APPLY SPINE FUNCTION ********************)
(* [notes: section 9.2] *)
let rec apply_spine (psi : ctx) (gamma : hyps) (s : spine) ((p,a) : prop) (spine_pos : pos_range) :(prop result) =
  match s , a with
  | []             , a                -> return (p,a)                                    (*id-spine-app*)
  | SpineH h :: s' , Implies (a,b)    -> (lookup_hyp psi gamma h spine_pos) >>=             (*implies-spine-app*)
                                           (fun a' -> (error_at (match h with (_,Some b) -> Helper.getpos b | _ -> spine_pos)
                                                          (alpha_equiv_prop_result a a')) >>
                                                        (apply_spine psi gamma s' b spine_pos))
  | SpineT t :: s' , Forall (x,tau,a) -> (elab_term_open psi t tau) >>=                   (*forall-spine-app*)
                                           (fun t' -> apply_spine psi gamma s' (subs_prop x t' a) spine_pos)
  | sarg     :: s' , c                ->  Wrong (apply_spine_error sarg (p,a),spine_pos)


(* only for the error message: whether a could be b when the variables in xs are replaced; types are not compared *)
let rec could_be_term (xs : var list) ((_,t) : term) ((_,u) : term) :(bool) =
  match t , u with
  | Var x , _ when List.mem x xs -> true
  | Var x , Var y -> Types.base x = Types.base y
  | App (a,b) , App (c,d) | Cons (a,b) , Cons (c,d) | Pair (a,b) , Pair (c,d) -> could_be_term xs a c && could_be_term xs b d
  | Suc a , Suc b -> could_be_term xs a b
  | _ -> t = u

let rec could_be (xs : var list) ((_,a) : prop) ((_,b) : prop) :(bool) =
  match a , b with
  | PropVar x , _ when List.mem x xs -> true
  | And (a,b) , And (c,d) | Or (a,b) , Or (c,d) | Implies (a,b) , Implies (c,d) -> could_be xs a c && could_be xs b d
  | Eq (t,u,_) , Eq (t',u',_) -> could_be_term xs t t' && could_be_term xs u u'
  | Forall (x,_,a) , Forall (_,_,b) | Exists (x,_,a) , Exists (_,_,b) | ForallProp (x,a) , ForallProp (_,b) -> could_be (x::xs) a b
  | TermProp t , TermProp u -> could_be_term xs t u
  | _ -> a = b

(* whether the goal could be proven by giving more arguments to a *)
let rec argument_missing (xs : var list) ((_,a) : prop) (goal : prop) :(bool) =
  match a with
  | Forall (x,_,b) -> could_be (x::xs) b goal || argument_missing (x::xs) b goal
  | Implies (_,b)  -> could_be xs b goal || argument_missing xs b goal
  | _              -> false


(******************** CHECK SIMPLE-PROOFS FUNCTION ********************)
(* [notes: section 9.1] *)
let rec check_spf ((pos,p) : pf) :(unit result) =
  match p with
  | TruthR         -> return ()
  | AndR (p,q)     -> (check_spf p) >> (check_spf q)
  | OrR1 p         -> check_spf p
  | ExistsR (_,p)  -> check_spf p                                                        (* [notes: section 17.7] *)
  | OrR2 q         -> check_spf q
  | ByEq hs        -> return ()
  | ByEval hs      -> return ()
  | Therefore (p,a)-> (check_spf p)
  | By h           -> return ()
  | SpineApp (h,s) -> return ()
  | Todo           -> return ()
  | Distinctness   -> return ()
  | Injectivity    -> return ()
  | _              -> (Wrong (not_simple_proof (pos,p),pos))


(******************** FRESH VARIABLES ********************)
(* a variable introduced by a rule must not be free in the goal or the hypotheses *)
let fresh_var_result (gamma : hyps) (goal : prop) (y : var) (p : pos_range) :(unit result) =
  let used a = List.exists (fun z -> Types.base z = y) (freevars a) in
  if is_constructor y then Wrong (constructor_as_variable y,p)
  else if used goal || List.exists (fun (_,a) -> used a) gamma
  then Wrong (var_not_fresh y,p)
  else return ()

(* the same for proposition variables *)
let fresh_propvar_result (gamma : hyps) (goal : prop) (y : var) (p : pos_range) :(unit result) =
  if List.mem y (freevars_propvar goal) || List.exists (fun (_,a) -> List.mem y (freevars_propvar a)) gamma
  then Wrong (var_not_fresh y,p)
  else return ()


(******************** INSTANTIATE PROP VARS ********************)
(* [notes: section 11.5] each 'P is B' removes the outermost 'forall P : prop', from left to right *)
(* the names are checked against the hypothesis first, as substituting may rename later quantifiers *)
let rec check_instance_names (xs : prop_instance) ((p,a) : prop) (pos : pos_range) :(unit result) =
  match xs , a with
  | []           , _                 -> return ()
  | (x,_) :: xs' , ForallProp (y,a') -> if x = y then check_instance_names xs' a' pos
                                        else Wrong (instantiate_wrong_name x y (p,a),pos)
  | (x,_) :: _   , _                 -> Wrong (instantiate_not_forall x (p,a),pos)

let rec instantiate (psi : ctx) (xs : prop_instance) ((p,a) : prop) (pos : pos_range) :(prop result) =
  match xs , a with
  | []           , _                 -> return (p,a)                                     (*id-ins*)
  | (_,b) :: xs' , ForallProp (y,a') -> (elab_prop false psi b) >>=                       (*forallprop-spine-app*)
                                          (fun b -> instantiate psi xs' (subs_propvar y b a') pos)
  | (x,_) :: _   , _                 -> Wrong (instantiate_not_forall x (p,a),pos)


(******************** FACTS ABOUT CONSTRUCTORS ********************)
(* [notes: section 14] t is a constructor of tau applied to all its arguments: the constructor,
   its arguments, and their types *)
let constructor_app (t : term) (tau : tp) :((var * term list * tp list) option) =
  match snd t , tau with
  | Zero          , Nat            -> Some ("zero",[],[])
  | Suc n         , Nat            -> Some ("suc",[n],[Nat])
  | Nil           , List _         -> Some ("[]",[],[])
  | Cons (x,xs)   , List a         -> Some ("::",[x;xs],[a;List a])
  | Boolean b     , Bool           -> Some ((if b then "true" else "false"),[],[])
  | Pair (x,y)    , PairType (a,b) -> Some (",",[x;y],[a;b])
  | _             , Data (n,ps)    ->
     (match constructor_spine t [] with
      | None -> None
      | Some (c,args) ->
         (match find_constructor c with
          | Some (d,cargs) when d.dname = n && List.length args = List.length cargs
                                && List.length d.dparams = List.length ps ->
             Some (c,args,List.map (subst_type (List.combine d.dparams ps)) cargs)
          | _ -> None))
  | _ -> None

(* the conjuncts of a conjunction, in order, with any brackets *)
let rec conjuncts ((p,a) : prop) :(prop list) =
  match a with
  | And (b,c) -> conjuncts b @ conjuncts c
  | _         -> [(p,a)]


(******************** EVALUATION ********************)
(* [notes: section 16] the equations of the checked definitions, forall vars . l = r, used from left to right *)
let rewrite_rules : (var list * npTerm * npTerm) list Lazy.t ref = ref (lazy [])
let eval_limit = 100000

(* the functions whose equations are unchecked, and so not used *)
let unchecked_functions : var list Lazy.t ref = ref (lazy [])
exception EvalLimit
exception EvalTooLong of npTerm
exception EvalTooLarge of npTerm

(* th: the type parameters of the rule's instances, matched with the term's instances *)
let rec match_term (th : (var * tp) list ref) (vars : var list) (p : npTerm) (t : npTerm) (sub : (var * npTerm) list) :((var * npTerm) list option) =
  match p , t with
  | Var x , _ when List.mem x vars -> Some ((x,t)::sub)
  | Var x , Var y -> if x = y then Some sub
                     else (match Types.tag_of x , Types.tag_of y with
                           | Some (b,tx) , Some (b',ty) when b = b' ->
                              (match match_type tx ty !th with
                               | Some th' -> th := th'; Some sub
                               | None -> None)
                           | _ -> None)
  | App (a,b) , App (c,d) | Cons (a,b) , Cons (c,d) | Pair (a,b) , Pair (c,d) ->
     (match match_term th vars a c sub with
      | Some sub' -> match_term th vars b d sub'
      | None -> None)
  | Suc a , Suc b -> match_term th vars a b sub
  | Boolean a , Boolean b -> if a = b then Some sub else None
  | Zero , Zero | Nil , Nil -> Some sub
  | _ -> None

(* the name of an instance: a type parameter ('a, any type) and a rigid type variable ('a, one fixed type)
   are printed alike, but must give different names *)
let instance_name (b : var) (tau : tp) :(var) =
  let rec mark tau = match tau with
    | TyParam a -> TyParam ("!" ^ a)
    | List t -> List (mark t)
    | Arrow (a,b) -> Arrow (mark a,mark b)
    | PairType (a,b) -> PairType (mark a,mark b)
    | Data (n,ps) -> Data (n,List.map mark ps)
    | Bool | Nat | Prop | TypeVar _ -> tau in
  b ^ "@" ^ to_string_tp (mark tau)

(* the right side of a rule at the instance th *)
let rec instance_of (th : (var * tp) list) (t : npTerm) :(npTerm) =
  match t with
  | Var x -> (match Types.tag_of x with
              | Some (b,tau) when th <> [] && Types.params tau <> [] ->
                 let tau' = subst_type th tau in
                 let n = instance_name b tau' in
                 if Types.tag_of n = None then Hashtbl.replace Types.tags n (b,tau');
                 Var n
              | _ -> t)
  | App (a,b) -> App (instance_of th a,instance_of th b)
  | Suc a -> Suc (instance_of th a)
  | Cons (a,b) -> Cons (instance_of th a,instance_of th b)
  | Pair (a,b) -> Pair (instance_of th a,instance_of th b)
  | Boolean _ | Zero | Nil -> t

(* the names in a term *)
let rec names_of (t : npTerm) :(var list) =
  match t with
  | Var x -> [Types.base x]
  | App (a,b) | Cons (a,b) | Pair (a,b) -> names_of a @ names_of b
  | Suc a -> names_of a
  | Boolean _ | Zero | Nil -> []

(* whether t has at most n symbols; stops counting after n, since parts of a result are shared, and a few steps
   can give a term that is too large to go through *)
let size_within (n : int) (t : npTerm) :(bool) =
  let rec count n t = if n <= 0 then 0 else match t with
    | App (a,b) | Cons (a,b) | Pair (a,b) -> count (count (n-1) a) b
    | Suc a -> count (n-1) a
    | Var _ | Boolean _ | Zero | Nil -> n-1 in
  count (n+1) t > 0

(* innermost first; raises EvalTooLong t after eval_limit steps, and EvalTooLarge t if the result has more symbols *)
let evaluate (t : npTerm) :(npTerm) =
  let steps = ref 0 in
  (* sub binds variables to evaluated terms, which are not evaluated again *)
  let rec ev sub t =
    let t' = match t with
      | Var x when List.mem_assoc x sub -> List.assoc x sub
      | App (a,b) -> top (App (ev sub a,ev sub b))
      | Suc a -> Suc (ev sub a)
      | Cons (a,b) -> Cons (ev sub a,ev sub b)
      | Pair (a,b) -> Pair (ev sub a,ev sub b)
      | _ -> top t in
    t'
  and top t =
    let rec apply rs =
      match rs with
      | [] -> t
      | (vars,l,r) :: rs' -> (let th = ref [] in
                              match match_term th vars l t [] with
                              | Some sub -> incr steps;
                                            if !steps > eval_limit then raise EvalLimit
                                            else ev sub (instance_of !th r)
                              | None -> apply rs') in
    apply (Lazy.force !rewrite_rules) in
  let result = (try ev [] t with EvalLimit -> raise (EvalTooLong t)) in
  if size_within eval_limit result then result else raise (EvalTooLarge t)


(******************** CITED EQUATIONS ********************)
(* [notes: section 17] an instance as one name for the congruence closure: the same name at the same type *)
let canon_name (x : var) :(var) =
  match Types.tag_of x with
  | Some (b,tau) -> let tau' = Types.resolve tau in
                    let n = instance_name b tau' in
                    if Types.tag_of n = None then Hashtbl.replace Types.tags n (b,tau');
                    n
  | None -> x

let canon (t : term) :(npTerm) = depos_term (Types.map_term canon_name t)

(* [notes: section 17.7, fixed] the types of t = t' that are not known yet are fixed types in equality on and
   evaluation on; the caller forgets this, so that they stay unknown *)
let fixed_types ((t,t') : term * term) (tau : tp) :(term * term) =
  match Types.close false (fst t,Eq (t,t',tau)) with
  | (_,Eq (u,u',_)) -> (u,u')
  | _ -> (t,t')

(* the names of polymorphic things in an equation or a cited hypothesis, with their types *)
let typed_names (a : prop) :((var * tp) list) =
  List.concat (List.map (fun x -> match Types.tag_of x with
                                  | Some (f,tau) -> [(f,Types.resolve tau)]
                                  | None -> []) (Types.tags_of_prop a))

let cited_names (gamma : hyps) (hs : hvar list) :((var * var * tp) list) =
  List.concat (List.map (fun (h,_) -> try List.map (fun (f,tau) -> (h,f,tau)) (typed_names (List.assoc h gamma))
                                      with Not_found -> []) hs)

(* a name in the goal has an unknown type, and a cited hypothesis is about that name at one type only *)
let goal_advice (gamma : hyps) (hs : hvar list) (goal : prop) :(string option) =
  let unknown = List.filter (fun (_,tau) -> Types.not_known tau) (typed_names goal) in
  match List.filter (fun (_,f,tau) -> List.mem_assoc f unknown && Types.params tau = [] && not (Types.not_known tau))
                    (cited_names gamma hs) with
  | (h,f,tau) :: _ -> Some (goal_type_unknown f h tau)
  | [] -> None

(* two cited hypotheses are about a name at every type, and the proof works if one type is chosen for it (nat) *)
let cited_advice (prove : hyps -> hvar list -> unit result) (gamma : hyps) (hs : hvar list) (p : pos_range) :(string option) =
  let every = List.filter (fun (_,_,tau) -> Types.params tau <> []) (cited_names gamma hs) in
  let (functions,others) = List.partition (fun (_,_,tau) -> match tau with Arrow _ -> true | _ -> false) every in
  let works f tau =
    let x : term = (p,Var (Types.new_tag f tau)) in
    prove (("[type]",(p,Eq (x,x,tau))) :: gamma) (("[type]",None) :: hs) = return () in
  let rec first cs = match cs with
    | [] -> None
    | (h,f,tau) :: cs' ->
       let tau = Types.map_params (fun _ -> Nat) tau in
       (match List.filter (fun (h',f',_) -> f' = f && h' <> h) cs' with
        | (h',_,_) :: _ when works f tau -> Some (cited_types_unknown h h' f tau)
        | _ -> first cs') in
  first (others @ functions)

(* proves goal with the hypotheses hs, and adds advice to the error if there is some *)
let prove_with_advice (prove : hyps -> hvar list -> unit result) (gamma : hyps) (hs : hvar list) (goal : prop) (p : pos_range)
                      :(unit result) =
  match prove gamma hs with
  | Wrong (msg,p') -> (match (match goal_advice gamma hs goal with
                              | None -> cited_advice prove gamma hs p
                              | advice -> advice) with
                       | Some advice -> Wrong (msg ^ " \n" ^ advice,p')
                       | None -> Wrong (msg,p'))
  | proven -> proven

(* [notes: section 17.7] the equations of equality on and evaluation on; a stored equation with type parameters is used at
   every instance of its names that the goal or the other cited equations use (once, not repeated) *)
let cited_equations (psi : ctx) (gamma : hyps) (hs : hvar list) ((t,t') : term * term) (tau : tp)
                    (pf_pos : pos_range) :((npTerm * npTerm) list result) =
  let generic ((h,a) : hvar) = a = None && h <> unused && (try Types.prop_params (List.assoc h gamma) <> [] with Not_found -> false) in
  let eq_of h b = (match b with
                   | (_,Eq (x,y,_)) -> return (x,y)
                   | d -> Wrong (hyp_not_eq h d tau,pf_pos)) in
  (List.fold_right (fun h r -> r >>= (fun es -> if generic h then return es
                                                else (lookup_closed psi gamma h pf_pos) >>= (eq_of h) >>=
                                                       (fun e -> return (e :: es)))) hs (return [])) >>=
    (fun fixed ->
     let targets = List.concat (List.map (fun (x,y) -> Types.tags_of_term x @ Types.tags_of_term y) ((t,t') :: fixed)) in
     (List.fold_right
        (fun h r -> r >>= (fun es ->
           if not (generic h) then return es
           else
             let stored = List.assoc (fst h) gamma in
             let n = List.length (Types.tags_of_prop (Types.instance stored)) in
             let insts = List.concat (List.map (fun y ->
                           List.concat (List.init n (fun i ->
                             let b = Types.instance stored in
                             let x = List.nth (Types.tags_of_prop b) i in
                             match Types.tag_of x , Types.tag_of y with
                             | Some (bx,tx) , Some (by,ty) when bx = by && Types.unify tx ty -> [Types.close false b]
                             | _ -> []))) targets) in
             let insts = if insts = [] then [Types.close false (Types.instance stored)] else insts in
             (List.fold_right (fun b r' -> r' >>= (fun es' -> (eq_of h b) >>= (fun e -> return (e :: es'))))
                              insts (return es))))
        hs (return fixed)) >>=
       (fun es -> return (List.map (fun (x,y) -> (canon x,canon y)) es)))


(******************** CHECK PROOF FUNCTION ********************)
(* [notes: section 13.5] pairs, as a declared type with one constructor *)
let pair_type : datatype = { dname = "pair" ; dparams = ["'a";"'b"] ; dctors = Some [(",",[TyParam "'a";TyParam "'b"])] }

(* the parameters of tau, if 'by induction on n' is for the type tau; 'pair' can also be the name of a declared type *)
let induction_type (n : var) (tau : tp) :(tp list option) =
  match tau with
  | Data (m,ps) when n = m -> Some ps
  | PairType (a,b) when n = "pair" -> Some [a;b]
  | _ -> None

(* a rule followed by the rest of the proof: an error in the rest did not happen while evaluating the rule *)
let step (caller : string) (rule : 'a result) (rest : 'a -> unit result) :(unit result) =
  (encountered_while caller rule) >>= rest

(* proof type checking [notes: section 4, 5.1, 7, 8, 9]; >>= before the parts of a proof, so that they are
   checked in order, and not after an error: the arguments of >> are both evaluated, the second one first *)
let rec check_pf (psi : ctx) (gamma : hyps) ((pf_pos,proof) : pf) ((prop_pos,prop) : prop) :(unit result) =
  match proof , prop with
  | TruthR , Truth -> return ()                                                          (*TruthR*)
  | TruthR , _     -> (encountered_while "evaluating 'Truth' introduction")
                        (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | FalsityL h , _ -> (encountered_while "evaluating 'Falsity' elimination")             (*FalsityL/Absurd*)
                        ((lookup_closed psi gamma h pf_pos) >>=
                           (function
                             | (pos,Falsity) -> return ()
                             | c             -> Wrong (hyp_of_type h c "Falsity",pf_pos)))
  | AndR (p,q) , And (a,b)  -> (encountered_while "evaluating 'and' introduction")       (*AndR*)
                                 ((check_pf psi gamma p a) >>=
                                    (fun () -> check_pf psi gamma q b))
  | AndR (p,q) , _          -> (encountered_while "evaluating 'and' introduction")
                                 (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | AndL (((h',a'),(h'',b')),h,p) , c -> step "evaluating 'and' elimination"
                                           ((lookup_hyp psi gamma h pf_pos) >>=          (*AndL*)
                                              (function
                                                | (pos,And (a,b)) ->
                                                   ((some_alpha_elab psi a' a) >> (some_alpha_elab psi b' b)) >>=
                                                     (fun () -> return ((h'',Types.close false b)::(h',Types.close false a)::gamma))
                                                | d -> Wrong (hyp_of_type h d "A and B",pf_pos)))
                                           (fun gamma -> check_pf psi gamma p (prop_pos,c))
  | OrR1 p  , Or (a,b)         -> (encountered_while "evaluating 'or-left' introduction")(*OrR_1*)
                                    (check_pf psi gamma p a)
  | OrR1 p  , _                -> (encountered_while "evaluating 'or-left' introduction")
                                    (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | OrR2 q  , Or (a,b)         -> (encountered_while "evaluating 'or-right' introduction")
                                    (check_pf psi gamma q b)                             (*OrR_2*)
  | OrR2 q  , _                -> (encountered_while "evaluating 'or-right' introduction")
                                    (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | OrL (h,((h',a'),p),((h'',b'),q)) , c -> (encountered_while "evaluating 'since' clause")
                                              ((lookup_hyp psi gamma h pf_pos) >>=       (*OrL*)
                                                 (function
                                                   | (pos,Or (a,b)) ->
                                                      ((some_alpha_elab psi a' a) >> (some_alpha_elab psi b' b)) >>=
                                                        (fun () ->
                                                         let a = Types.close false a and b = Types.close false b in
                                                         (check_pf psi ((h',a)::gamma) p (prop_pos,c)) >>=
                                                           (fun () -> check_pf psi ((h'',b)::gamma) q (prop_pos,c)))
                                                   | d -> Wrong (hyp_of_type h d "A or B",pf_pos)))
  | ImpliesR ((h,a'),p)   , Implies (a,b) -> (encountered_while "evaluating '=>' introduction")
                                               ((some_alpha_elab psi a' a) >>=           (*ImpliesR*)
                                                  (fun () -> check_pf psi ((h,a)::gamma) p b))
  | ImpliesR (h,p)        , _             -> (encountered_while "evaluating '=>' introduction")
                                               (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  (* ImpliesL is not used: there is no syntax for it *)
  | ImpliesL (p,((h',b'),h),q) , c        -> step "evaluating '=>' elimination"
                                               ((lookup_closed psi gamma h pf_pos) >>=   (*ImpliesL*)
                                                  (function
                                                    | (pos,Implies (a,b)) ->
                                                       (some_alpha_elab psi b' b) >>= (fun () -> check_pf psi gamma p a) >> (return b)
                                                    | d -> Wrong (hyp_of_type h d "A => B",pf_pos)))
                                               (fun b -> check_pf psi ((h',b)::gamma) q (prop_pos,c))
  | By h , b -> (encountered_while "evaluating 'by' clause")                             (*By*)
                  ((lookup_hyp psi gamma h pf_pos) >>=
                     (fun a -> error_at pf_pos (alpha_equiv_prop_result a (prop_pos,b))))
  | Therefore (p,a) , b -> (encountered_while "evaluating 'therefore' clause")           (*Therefore*)
                             (((elab_open psi a) >>= (fun a' -> error_at (Helper.getpos a) (alpha_equiv_prop_result a' (prop_pos,b)))) >>=
                                (fun () -> check_pf psi gamma p (prop_pos,b)))
  | ExistsR (t,p) , Exists (x,tau,a) -> (encountered_while "evaluating 'exists' introduction")
                                          ((elab_term_open psi t tau) >>=                (*ExistsR*)
                                             (fun t' ->                 (* [notes: section 17.7] closed, unless p is simple *)
                                              let a' = subs_prop x t' a in
                                              let simple = (match check_spf p with Ok _ -> true | _ -> false) in
                                              check_pf psi gamma p (if simple then a' else Types.close false a')))
  | ExistsR _     , _                -> (encountered_while "evaluating 'exists' introduction")
                                          (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ExistsL ((y,(h',a')),h,p) , c    -> step "evaluating 'exists' elimination"
                                          ((lookup_hyp psi gamma h pf_pos) >>=           (*ExistsL*)
                                             (function
                                               | (pos,Exists (x,tau,a)) ->
                                                  let a_y = subs_prop x (prop_pos,Var y) a in
                                                  (fresh_var_result gamma (prop_pos,c) y pf_pos) >>
                                                    (some_alpha_elab ((y,tau)::psi) a' a_y) >>=
                                                    (* closed together, since the type of y is in both *)
                                                    (fun () -> match Types.close false (prop_pos,Exists (y,tau,a_y)) with
                                                               | (_,Exists (_,tau,a_y)) -> return (tau,a_y)
                                                               | _ -> Wrong (internal_error,pf_pos))
                                               | d -> Wrong (hyp_of_type h d "exists x : t . A",pf_pos)))
                                          (fun (tau,a_y) -> check_pf ((y,tau)::psi) ((h',a_y)::gamma) p (prop_pos,c))
  | ForallR ((y,tau),p) , Forall (x,tau',a) -> (encountered_while "evaluating 'forall' introduction")
                                                 ((if tau <> tau' then Wrong (forall_type_mismatch y tau tau',pf_pos)
                                                   else return ()) >>
                                                  (fresh_var_result gamma (prop_pos,prop) y pf_pos) >>=
                                                    (fun () -> check_pf ((y,tau)::psi) gamma p     (*ForallR*)
                                                                        (subs_prop x (prop_pos,Var y) a)))
  | ForallR _           , _ -> (encountered_while "evaluating 'forall' introduction")
                                 (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ForallPropR (y,p) , ForallProp (x,a) -> (encountered_while "evaluating 'forall P : prop' introduction")
                                              ((fresh_propvar_result gamma (prop_pos,prop) y pf_pos) >>=
                                                 (fun () -> check_pf ((y,Prop)::psi) gamma p       (*ForallPropR*)
                                                                     (subs_propvar x (prop_pos,PropVar y) a)))
  | ForallPropR _     , _                -> (encountered_while "evaluating 'forall P : prop' introduction")
                                              (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  (* ForallL is not used: there is no syntax for it *)
  | ForallL ((h',a'),h,t,p)  , c -> step "evaluating 'forall' elimination"
                                      ((lookup_hyp psi gamma h pf_pos) >>=
                                         (function
                                           | (pos,Forall (x,tau,a)) ->
                                              (some_alpha_elab psi a' a) >>= (fun () ->
                                                (elab_term_open psi t tau) >>=
                                                   (fun t' -> return (Types.close false (subs_prop x t' a))))
                                           | d -> Wrong (hyp_of_type h d "forall x : t . A",pf_pos)))
                                      (fun a -> check_pf psi ((h',a)::gamma) p (prop_pos,c))
  | ByIndNat  (p,(n,(h,a'),q)) , Forall (m,Nat,pred) ->                                  (*ByInd-Nat*)
     let pred_0     = subs_prop m (prop_pos,Zero)                 pred in
     let pred_n     = subs_prop m (prop_pos,Var n)                pred in
     let pred_suc_n = subs_prop m (prop_pos,Suc (prop_pos,Var n)) pred in
     (encountered_while "evaluating 'by induction on nat'")
       ((fresh_var_result gamma (prop_pos,prop) n pf_pos) >>
        (some_alpha_elab ((n,Nat)::psi) a' pred_n) >>=
          (fun () -> check_cases (psi,gamma,p,pred_0) ((n,Nat)::psi,(h,pred_n)::gamma,q,pred_suc_n)))
  | ByIndNat _ , _ -> (encountered_while "evaluating 'by induction on nat'")
                        (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ByIndList (p,((x,xs),(h,a'),q)) , Forall (ys,List tau,pred) ->                       (*ByInd-List*)
     let pred_nil  = subs_prop ys (prop_pos,Nil)                                       pred in
     let pred_xs   = subs_prop ys (prop_pos,Var xs)                                    pred in (*IH*)
     let pred_x_xs = subs_prop ys (prop_pos,Cons ((prop_pos,Var x),(prop_pos,Var xs))) pred in
     (encountered_while "evaluating 'by induction on list'")
       ((fresh_var_result gamma (prop_pos,prop) x pf_pos) >>
        (fresh_var_result gamma (prop_pos,prop) xs pf_pos) >>
        (if x = xs then Wrong (var_not_fresh xs,pf_pos) else return ()) >>
        (some_alpha_elab ((x,tau)::(xs,List tau)::psi) a' pred_xs) >>=
          (fun () -> check_cases (psi,gamma,p,pred_nil) ((x,tau)::(xs,List tau)::psi,(h,pred_xs)::gamma,q,pred_x_xs)))
  | ByIndList _ , _ -> (encountered_while "evaluating 'by induction on list'")
                         (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ByIndBool (p,q)     , Forall (b,Bool,pred) ->                                        (*ByInd-Bool*)
     (encountered_while "evaluating 'by induction on bool'")
       (check_cases (psi,gamma,p,subs_prop b (prop_pos,Boolean true) pred)
                    (psi,gamma,q,subs_prop b (prop_pos,Boolean false) pred))
  | ByIndBool _ , _ -> (encountered_while "evaluating 'by induction on bool'")
                         (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ByIndData (n,cases) , Forall (x,tau,pred) when induction_type n tau <> None ->        (*ByInd-Data, ByInd-Pair*)
     let ps = (match induction_type n tau with Some ps -> ps | None -> []) in
     (encountered_while ("evaluating 'by induction on "^n^"'"))
       (match (match tau with PairType _ -> Some pair_type | _ -> find_datatype n) with
        | None -> Wrong (type_not_declared n,pf_pos)
        | Some { dctors = None ; _ } -> Wrong (induction_on_abstract n,pf_pos)
        | Some ({ dctors = Some cs ; _ } as d) ->
           let sub  = (try List.combine d.dparams ps with Invalid_argument _ -> []) in  (*same length: the goal is checked*)
           let self = self_type d in
           let names = List.map (fun (_,c,_,_,_) -> c) cases in
           let rec cases_once cs' =
             match cs' with
             | [] -> return ()
             | (cp,c,_,_,_) :: cs'' ->
                (if not (List.mem_assoc c cs) then Wrong (induction_unknown_case c n,cp)
                 else if List.exists (fun (_,c',_,_,_) -> c' = c) cs'' then Wrong (induction_duplicate_case c,cp)
                 else return ()) >> (cases_once cs'') in
           let rec distinct ys cp =
             match ys with
             | [] -> return ()
             | y :: ys' -> if List.mem y ys' then Wrong (var_not_fresh y,cp) else distinct ys' cp in
           let check_case (cp,c,ys,ihs,q) =
             let args = List.assoc c cs in
             if List.length ys <> List.length args
             then Wrong (induction_case_arity c (List.length args) (List.length ys),cp)
             else
               let rec_ys = List.map fst (List.filter (fun (_,a) -> a = self) (List.combine ys args)) in
               if List.length ihs <> List.length rec_ys
               then Wrong (induction_case_hyps c (List.length rec_ys) (List.length ihs),cp)
               else
                 let ih_props = List.map (fun y -> subs_prop x (prop_pos,Var y) pred) rec_ys in
                 let c_ys : term = (match c , ys with
                                    | "," , [y;z] -> (prop_pos,Pair ((prop_pos,Var y),(prop_pos,Var z)))
                                    | _ -> List.fold_left (fun (t : term) y -> ((prop_pos,App (t,(prop_pos,Var y))) : term)) (prop_pos,Var c) ys) in
                 (List.fold_left (fun r y -> r >> (fresh_var_result gamma (prop_pos,prop) y cp)) (return ()) ys) >>
                 (distinct ys cp) >>
                 (List.fold_left2 (fun r (_,a') ih -> r >> (some_alpha_elab ((List.combine ys (List.map (subst_type sub) args)) @ psi) a' ih))
                                  (return ()) ihs ih_props) >>=
                 (fun () -> check_pf ((List.combine ys (List.map (subst_type sub) args)) @ psi)
                                     ((List.rev (List.combine (List.map fst ihs) ih_props)) @ gamma)
                                     q (subs_prop x c_ys pred)) in
           (* >>= so that the cases are only checked once each is known to be a constructor *)
           ((cases_once cases) >>
            (List.fold_left (fun r (c,_) -> r >> (if List.mem c names then return ()
                                                  else Wrong (induction_missing_case c,pf_pos))) (return ()) cs)) >>=
           (fun () -> List.fold_left (fun r case -> r >>= (fun () -> check_case case)) (return ()) cases))
  | ByIndData (n,_) , _ -> (encountered_while ("evaluating 'by induction on "^n^"'"))
                             (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ByEq hs , Eq (t,t',tau) -> (encountered_while "evaluating 'equality on' clause")     (*ByEquality*)
                                 (Types.forget (fun () ->
                                    let (t,t') = fixed_types (t,t') tau in
                                    let prove gamma hs =
                                      (cited_equations psi gamma hs (t,t') tau pf_pos) >>=
                                        (fun e -> cong_entails_result e (canon t,canon t') pf_pos) in
                                    prove_with_advice prove gamma hs (prop_pos,Eq (t,t',tau)) pf_pos))
  | ByEval hs , Eq (t,t',tau) -> (encountered_while (if hs = [] then "evaluating 'by evaluation' clause"
                                                     else "evaluating 'evaluation on' clause"))   (*ByEvaluation*)
                                   (Types.forget (fun () ->
                                      let (t,t') = fixed_types (t,t') tau in
                                      let prove gamma hs =
                                      (cited_equations psi gamma hs (t,t') tau pf_pos) >>=
                                      (fun e ->
                                       try
                                         let e' = List.map (fun (x,y) -> (evaluate x,evaluate y)) e in
                                         let g = (evaluate (canon t),evaluate (canon t')) in
                                         (match CongruenceClosure.cong_entails e' g with
                                          | Some () -> return ()
                                          | None -> let ns = names_of (fst g) @ names_of (snd g) in
                                                    let us = List.filter (fun f -> List.mem f ns) (Lazy.force !unchecked_functions) in
                                                    Wrong (evaluation_not_equal g us,pf_pos))
                                       with EvalTooLong x -> Wrong (evaluation_limit x eval_limit,pf_pos)
                                          | EvalTooLarge x -> Wrong (evaluation_size x eval_limit,pf_pos)) in
                                      prove_with_advice prove gamma hs (prop_pos,Eq (t,t',tau)) pf_pos))
  | ByEval hs , _ -> (encountered_while (if hs = [] then "evaluating 'by evaluation' clause"
                                        else "evaluating 'evaluation on' clause"))
                       (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | ByEq hs , _ -> (encountered_while "evaluating 'equality on' clause")
                     (Wrong (proof_not_of_type (pf_pos,proof) (prop_pos,prop),pf_pos))
  | HypLabel (h,a,spf,p) , c -> step ("evaluating 'we know "^h^" because' clause")
                                  ((pending := []; check_prop psi a) >>=                 (*HypLabel*)
                                     (fun () ->
                                      let a = retag_prop a in               (*types it does not fix are fixed by spf*)
                                      ((check_pf psi gamma spf a) >> (check_spf spf)) >>=
                                        (fun () -> return (Types.close false a))))
                                  (fun a -> check_pf psi ((h,a)::gamma) p (prop_pos,c))
  | SpineApp (h,s)       , c -> (encountered_while "evaluating 'with' clause")           (*SpineApp*)
                                  ((lookup_hyp psi gamma h pf_pos) >>=
                                     (fun a ->
                                      (apply_spine psi gamma s a pf_pos) >>=
                                        (fun b -> match alpha_equiv_prop b (prop_pos,c) with
                                                  | Some () -> return ()
                                                  | None when argument_missing [] b (prop_pos,c) -> Wrong (argument_missing_error h b (prop_pos,c),pf_pos)
                                                  | None -> Wrong (alpha_equiv_error b (prop_pos,c),pf_pos))))
  | Instantiate (h',a,(h,d),xs,p) , c -> step ("evaluating 'we get "^h'^" instantiating "^h^"' clause")
                                           ((lookup_hyp psi gamma (h,d) pf_pos) >>=      (*Instantiate*)
                                              (fun a' ->
                                               (check_instance_names xs a' pf_pos) >>
                                               (instantiate psi xs a' pf_pos) >>=
                                                 (fun new_prop ->
                                                  ((elab_open psi a) >>= (fun a'' -> error_at (Helper.getpos a) (alpha_equiv_prop_result a'' new_prop))) >>=
                                                    (fun () -> return (Types.close false new_prop)))))
                                           (fun a -> check_pf psi ((h',a)::gamma) p (prop_pos,c))
  | Distinctness , Implies ((_,Eq (t,u,tau)),(_,Falsity)) ->                              (*Distinctness*)
     (encountered_while "evaluating 'by distinctness'")
       (((check_term psi t tau) >> (check_term psi u tau)) >>=
          (fun () ->
           match constructor_app t tau , constructor_app u tau with
           | None , _ -> Wrong (not_constructor_application t tau,pf_pos)
           | _ , None -> Wrong (not_constructor_application u tau,pf_pos)
           | Some (c,_,_) , Some (d,_,_) -> if c <> d then return ()
                                            else Wrong (distinct_same_constructor c,pf_pos)))
  | Distinctness , _ -> (encountered_while "evaluating 'by distinctness'")
                          (Wrong (distinct_not_shape (prop_pos,prop),pf_pos))
  | Injectivity , Implies ((_,Eq (t,u,tau)),b) ->                                          (*Injectivity*)
     (encountered_while "evaluating 'by injectivity'")
       (((check_term psi t tau) >> (check_term psi u tau)) >>=
          (fun () ->
           match constructor_app t tau , constructor_app u tau with
           | None , _ -> Wrong (not_constructor_application t tau,pf_pos)
           | _ , None -> Wrong (not_constructor_application u tau,pf_pos)
           | Some (c,ts,taus) , Some (d,us,_) ->
              if c <> d then Wrong (injective_different_constructors c d,pf_pos)
              else if ts = [] then Wrong (injective_no_arguments c,pf_pos)
              else
                let eqs = List.map2 (fun (t',u') ty -> ((prop_pos,Eq (t',u',ty)) : prop)) (List.combine ts us) taus in
                let same a a' = (alpha_equiv_prop a a' = Some ()) in
                let bs = conjuncts b in
                if List.exists (fun e -> same e b) eqs                                    (*one argument*)
                   || (List.length bs = List.length eqs && List.for_all2 same bs eqs)    (*all of them, in order*)
                then return ()
                else Wrong (injective_wrong_conclusion eqs b,pf_pos)))
  | Injectivity , _ -> (encountered_while "evaluating 'by injectivity'")
                         (Wrong (injective_not_shape (prop_pos,prop),pf_pos))
  | Todo , c -> print_newline ();                                                        (*TODO*)
                printf "%s @." (layout (incomplete_proof (prop_pos,c)));
                printf "    @[%s @] @." (line_sprintf (fst pf_pos) (snd pf_pos));
                success := 1;
                return ()

(* the two cases of an induction on a built-in type, in the order in which they are written *)
and check_cases ((_,_,((p1,_),_),_) as c) ((_,_,((p2,_),_),_) as d) :(unit result) =
  let check (psi,gamma,p,a) = check_pf psi gamma p a in
  let (c,d) = if p1.pos_cnum <= p2.pos_cnum then (c,d) else (d,c) in
  (check c) >>= (fun () -> check d)
