(* Random test of AlphaEquivalence.ml: substitution, free variables, swapping and alpha-equivalence
   are compared with a de Bruijn version, where bound variables are numbers and cannot clash.
   usage: alpha_equivalence.exe [seed] [cases] *)
open AbstractSyntax
open AlphaEquivalence

let p0 = Helper.somepos

type dt = DV of string | DB of int | DApp of dt*dt | DBool of bool | DZero | DSuc of dt
        | DNil | DCons of dt*dt | DPair of dt*dt
type dp = DTruth | DFalsity | DAnd of dp*dp | DOr of dp*dp | DImp of dp*dp
        | DEq of dt*dt*tp | DAll of tp*dp | DEx of tp*dp | DPV of string | DPB of int
        | DAllP of dp | DTP of dt

let rec idx x i = function [] -> None | y::ys -> if x = y then Some i else idx x (i+1) ys

let rec dbt env ((_,t) : term) = match t with
  | Var x -> (match idx x 0 env with Some i -> DB i | None -> DV x)
  | App (a,b) -> DApp (dbt env a, dbt env b)
  | Boolean b -> DBool b | Zero -> DZero | Suc n -> DSuc (dbt env n) | Nil -> DNil
  | Cons (a,b) -> DCons (dbt env a, dbt env b) | Pair (a,b) -> DPair (dbt env a, dbt env b)

let rec dbp te pe ((_,a) : prop) = match a with
  | Truth -> DTruth | Falsity -> DFalsity
  | And (a,b) -> DAnd (dbp te pe a, dbp te pe b)
  | Or (a,b) -> DOr (dbp te pe a, dbp te pe b)
  | Implies (a,b) -> DImp (dbp te pe a, dbp te pe b)
  | Eq (t,t',tau) -> DEq (dbt te t, dbt te t', tau)
  | Forall (y,tau,a) -> DAll (tau, dbp (y::te) pe a)
  | Exists (y,tau,a) -> DEx (tau, dbp (y::te) pe a)
  | PropVar x -> (match idx x 0 pe with Some i -> DPB i | None -> DPV x)
  | ForallProp (y,a) -> DAllP (dbp te (y::pe) a)
  | TermProp t -> DTP (dbt te t)

(* reference substitutions: free names only; the substituted thing has no dangling indices *)
let rec st x s = function
  | DV y when y = x -> s
  | DApp (a,b) -> DApp (st x s a, st x s b) | DSuc n -> DSuc (st x s n)
  | DCons (a,b) -> DCons (st x s a, st x s b) | DPair (a,b) -> DPair (st x s a, st x s b)
  | t -> t
let rec sp x s = function
  | DAnd (a,b) -> DAnd (sp x s a, sp x s b) | DOr (a,b) -> DOr (sp x s a, sp x s b)
  | DImp (a,b) -> DImp (sp x s a, sp x s b)
  | DEq (t,t',tau) -> DEq (st x s t, st x s t', tau)
  | DAll (tau,a) -> DAll (tau, sp x s a) | DEx (tau,a) -> DEx (tau, sp x s a)
  | DAllP a -> DAllP (sp x s a) | DTP t -> DTP (st x s t) | a -> a
(* substituting a proposition b (as a de Bruijn prop) for free P: b's term indices must be
   shifted by the number of term binders passed, and its prop indices by the prop binders passed *)
let rec shiftt k d = function
  | DB i when i >= k -> DB (i+d)
  | DApp (a,b) -> DApp (shiftt k d a, shiftt k d b) | DSuc n -> DSuc (shiftt k d n)
  | DCons (a,b) -> DCons (shiftt k d a, shiftt k d b) | DPair (a,b) -> DPair (shiftt k d a, shiftt k d b)
  | t -> t
let rec shiftp kt dt' kp dp' = function
  | DAnd (a,b) -> DAnd (shiftp kt dt' kp dp' a, shiftp kt dt' kp dp' b)
  | DOr (a,b) -> DOr (shiftp kt dt' kp dp' a, shiftp kt dt' kp dp' b)
  | DImp (a,b) -> DImp (shiftp kt dt' kp dp' a, shiftp kt dt' kp dp' b)
  | DEq (t,t',tau) -> DEq (shiftt kt dt' t, shiftt kt dt' t', tau)
  | DAll (tau,a) -> DAll (tau, shiftp (kt+1) dt' kp dp' a)
  | DEx (tau,a) -> DEx (tau, shiftp (kt+1) dt' kp dp' a)
  | DAllP a -> DAllP (shiftp kt dt' (kp+1) dp' a)
  | DPB i when i >= kp -> DPB (i+dp')
  | DTP t -> DTP (shiftt kt dt' t) | a -> a
let rec spv x b nt np = function
  | DPV y when y = x -> shiftp 0 nt 0 np b
  | DAnd (a,c) -> DAnd (spv x b nt np a, spv x b nt np c)
  | DOr (a,c) -> DOr (spv x b nt np a, spv x b nt np c)
  | DImp (a,c) -> DImp (spv x b nt np a, spv x b nt np c)
  | DAll (tau,a) -> DAll (tau, spv x b (nt+1) np a)
  | DEx (tau,a) -> DEx (tau, spv x b (nt+1) np a)
  | DAllP a -> DAllP (spv x b nt (np+1) a)
  | a -> a
let rec fvt = function DV x -> [x] | DApp (a,b) | DCons (a,b) | DPair (a,b) -> fvt a @ fvt b
  | DSuc n -> fvt n | _ -> []
let rec fvp = function
  | DAnd (a,b) | DOr (a,b) | DImp (a,b) -> fvp a @ fvp b
  | DEq (t,t',_) -> fvt t @ fvt t' | DAll (_,a) | DEx (_,a) | DAllP a -> fvp a
  | DTP t -> fvt t | _ -> []
let rec fpp = function
  | DAnd (a,b) | DOr (a,b) | DImp (a,b) -> fpp a @ fpp b
  | DAll (_,a) | DEx (_,a) | DAllP a -> fpp a | DPV x -> [x] | _ -> []
let set l = List.sort_uniq compare l

(* random generation with small name pools, so clashes are common *)
let tvars = [|"x";"y";"z"|] and pvars = [|"P";"Q";"R"|]
let pick a = a.(Random.int (Array.length a))
let tys = [|Nat; Bool; List Nat|]
let rec gt d : term = p0, (if d = 0 || Random.int 3 = 0 then
    (match Random.int 4 with 0 | 1 -> Var (pick tvars) | 2 -> Zero | _ -> Nil)
  else match Random.int 4 with
    | 0 -> App (gt (d-1), gt (d-1)) | 1 -> Suc (gt (d-1))
    | 2 -> Cons (gt (d-1), gt (d-1)) | _ -> Pair (gt (d-1), gt (d-1)))
let rec gp d : prop = p0, (if d = 0 || Random.int 4 = 0 then
    (match Random.int 5 with 0 -> Truth | 1 | 2 -> PropVar (pick pvars)
     | 3 -> Eq (gt 2, gt 2, pick tys) | _ -> TermProp (gt 2))
  else match Random.int 7 with
    | 0 -> And (gp (d-1), gp (d-1)) | 1 -> Or (gp (d-1), gp (d-1))
    | 2 -> Implies (gp (d-1), gp (d-1))
    | 3 -> Forall (pick tvars, pick tys, gp (d-1))
    | 4 -> Exists (pick tvars, pick tys, gp (d-1))
    | _ -> ForallProp (pick pvars, gp (d-1)))

(* rename bound variables at random, without capture checks: the result may or may not be alpha-equivalent *)
let rec rename ((p,a) : prop) : prop = p, (match a with
  | And (a,b) -> And (rename a, rename b) | Or (a,b) -> Or (rename a, rename b)
  | Implies (a,b) -> Implies (rename a, rename b)
  | Forall (y,tau,a) -> let z = pick tvars in Forall (z,tau, rename (subs_prop y (p0,Var z) a))
  | Exists (y,tau,a) -> let z = pick tvars in Exists (z,tau, rename (subs_prop y (p0,Var z) a))
  | ForallProp (y,a) -> let z = pick pvars in ForallProp (z, rename (subs_propvar y (p0,PropVar z) a))
  | a -> a)

let fails = ref 0
let report name a = incr fails;
  if !fails <= 10 then Printf.printf "FAIL %s: %s\n" name (StringFormats.to_string_prop a)

let () =
  let arg i d = if Array.length Sys.argv > i then int_of_string Sys.argv.(i) else d in
  Random.init (arg 1 2026);
  let n = arg 2 200000 in
  let alpha_yes = ref 0 and alpha_no = ref 0 in
  for _ = 1 to n do
    let a = gp 5 in
    let da = dbp [] [] a in
    (* free variables *)
    if set (freevars a) <> set (fvp da) then report "freevars" a;
    if set (freevars_propvar a) <> set (fpp da) then report "freevars_propvar" a;
    (* term substitution *)
    let x = pick tvars and t = gt 2 in
    if dbp [] [] (subs_prop x t a) <> sp x (dbt [] t) da then report ("subs_prop "^x) a;
    (* proposition substitution *)
    let pv = pick pvars and b = gp 2 in
    if dbp [] [] (subs_propvar pv b a) <> spv pv (dbp [] [] b) 0 0 da then report ("subs_propvar "^pv) a;
    (* alpha-equivalence agrees with de Bruijn equality *)
    let a' = if Random.bool () then rename a else gp 5 in
    let same = (dbp [] [] a' = da) in
    let ok = (alpha_equiv_prop a a' = Some ()) in
    if same then incr alpha_yes else incr alpha_no;
    if same <> ok then report "alpha_equiv" a;
    (* swap of two term names is a permutation of free names (z not necessarily fresh) *)
    let y = pick tvars and z = pick tvars in
    let perm v = if v = y then z else if v = z then y else v in
    let rec pt = function DV v -> DV (perm v) | DApp (a,b) -> DApp (pt a, pt b) | DSuc n -> DSuc (pt n)
      | DCons (a,b) -> DCons (pt a, pt b) | DPair (a,b) -> DPair (pt a, pt b) | t -> t in
    let rec pp = function DAnd (a,b) -> DAnd (pp a, pp b) | DOr (a,b) -> DOr (pp a, pp b)
      | DImp (a,b) -> DImp (pp a, pp b) | DEq (t,t',tau) -> DEq (pt t, pt t', tau)
      | DAll (tau,a) -> DAll (tau, pp a) | DEx (tau,a) -> DEx (tau, pp a) | DAllP a -> DAllP (pp a)
      | DTP t -> DTP (pt t) | a -> a in
    if dbp [] [] (swap_prop y z a) <> pp da then report ("swap_prop "^y^" "^z) a
  done;
  Printf.printf "%d cases, alpha-equivalent pairs: %d, non-equivalent: %d, failures: %d\n"
    n !alpha_yes !alpha_no !fails;
  if !fails > 0 then exit 1
