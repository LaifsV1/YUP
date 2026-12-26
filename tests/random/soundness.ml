(* Random test of the property the Lean proof is about: what the checker accepts is true.
   Random polymorphic definitions and theorems are checked, and what is accepted is evaluated in a model:
   functions with a checked definition run their equations, and the others have a fixed random value for
   each type and argument, so that g at nat list and g at bool list differ.
   1. every equation of accepted definitions is true, and running them stops
   2. every accepted theorem is true: at random types for its type parameters, for random values
   3. whether a theorem is accepted does not depend on an earlier theorem about the same names, or on
      what the type parameters of the definitions are called
   usage: soundness.exe [seed] [cases] *)
open AbstractSyntax

let count = ref 0
(* the checker finds the instance of a name by its position, so every node has its own *)
let pos () = incr count; let p = { Lexing.dummy_pos with Lexing.pos_cnum = !count } in (p,p)
let at (x : term') :(term) = (pos (),x)
let ap (x : prop') :(prop) = (pos (),x)
let aq (x : pf') :(pf) = (pos (),x)
let any a = List.nth a (Random.int (List.length a))
let chance n = Random.int n = 0

(******************** GENERATION ********************)
let a_ = TyParam "'a" and b_ = TyParam "'b"
let psi : ctx =
  [ ("f",Arrow (List a_,Nat)) ; ("h",Arrow (List a_,Arrow (b_,Nat))) ; ("r",Arrow (List a_,List a_)) ;
    ("k",Arrow (a_,Nat)) ; ("m",Arrow (Nat,Nat)) ; ("c",Nat) ; ("pre",Nat) ;
    ("g",Arrow (List a_,Nat)) ; ("j",Arrow (a_,Nat)) ; ("e",Arrow (List a_,List a_)) ]

let call f args = List.fold_left (fun h x -> at (App (h,x))) (at (Var f)) args

(* a term of type tau over the variables vs; tys: types to use for polymorphic arguments *)
let rec gen vs tys d tau :(term) =
  let vars = List.filter (fun (_,t) -> t = tau) vs in
  let arg () = gen vs tys (d-1) (any tys) and list () = gen vs tys (d-1) (List (any tys)) in
  let leaf () =
    if vars <> [] && not (chance 4) then at (Var (fst (any vars)))
    else match tau with
      | Nat -> at Zero
      | Bool -> at (Boolean (Random.bool ()))
      | List _ -> at Nil
      | PairType (a,b) -> let x = gen vs tys 0 a in at (Pair (x,gen vs tys 0 b))
      | _ -> if vars = [] then raise Not_found else at (Var (fst (any vars))) in
  if d <= 0 || chance 3 then leaf ()
  else match tau with
    | Nat -> (match Random.int 9 with
              | 0 -> at (Suc (gen vs tys (d-1) Nat))
              | 1 | 2 -> call "g" [list ()] | 3 | 4 -> call "f" [list ()]
              | 5 -> let l = list () in call "h" [l; arg ()]
              | 6 -> call (any ["k";"j"]) [arg ()]
              | 7 -> call "m" [gen vs tys (d-1) Nat]
              | _ -> at (Var "c"))
    | List a -> (match Random.int 4 with
                 | 0 | 1 -> let x = gen vs tys (d-1) a in at (Cons (x,gen vs tys (d-1) tau))
                 | n -> call (if n = 2 then "r" else "e") [gen vs tys (d-1) tau])
    | PairType (a,b) -> let x = gen vs tys (d-1) a in at (Pair (x,gen vs tys (d-1) b))
    | _ -> leaf ()

let foralls vs a = List.fold_right (fun (x,t) a -> ap (Forall (x,t,a))) vs a

(* a pattern, with its variables *)
let pattern i tau =
  let v s = s ^ string_of_int i in
  match tau with
  | List a -> (match Random.int 5 with
               | 0 | 1 -> (at Nil,[])
               | 2 | 3 -> (at (Cons (at (Var (v "x")),at (Var (v "l")))),[(v "x",a);(v "l",tau)])
               | _ -> (at (Var (v "l")),[(v "l",tau)]))
  | Nat -> (match Random.int 5 with
            | 0 | 1 -> (at Zero,[])
            | 2 | 3 -> (at (Suc (at (Var (v "n")))),[(v "n",Nat)])
            | _ -> (at (Var (v "n")),[(v "n",Nat)]))
  | _ -> (at (Var (v "y")),[(v "y",tau)])

let rec split tau = match tau with Arrow (a,b) -> let (xs,r) = split b in (a::xs,r) | _ -> ([],tau)

let entry f =
  let (args,res) = split (List.assoc f psi) in
  let ps = List.mapi pattern args in
  let vs = List.concat (List.map snd ps) in
  let tys = Nat :: Bool :: List.map snd (List.filter (fun (_,t) -> match t with Arrow _ -> false | _ -> true) vs) in
  let tys = if chance 3 then a_ :: tys else tys in
  let rhs = gen vs tys 3 res in
  let vs = if chance 25 then (any ["x0";"l0";"z"],any [Nat;b_]) :: vs else vs in
  foralls vs (ap (Eq (call f (List.map fst ps),rhs,res)))

(* definitions of f *)
let definitions f =
  if f = "f" && chance 5 then                            (* f l = g l: f at two types uses g at two types *)
    let l () = at (Var "l0") in
    let arg = if chance 2 then call "e" [l ()] else l () in
    [ap (Forall ("l0",List a_,ap (Eq (call "f" [l ()],call "g" [arg],Nat))))]
  else List.init (1 + Random.int 2) (fun _ -> entry f)

(******************** CHECKING ********************)
let reset () =
  Types.metas := []; Hashtbl.reset Types.tags; Checker.pending := []; Checker.datatypes := [];
  Checker.signature := psi; Checker.rewrite_rules := lazy []

let ok r = match r with Ok _ -> true | Wrong _ -> false
let hyps_of es = List.map (fun (h,a) -> match Checker.elab_prop true psi a with Ok a -> (h,a) | _ -> raise Not_found) es

(* as in TopLevel.check_file *)
let prove gamma (q,a) =
  try (match Checker.elab_prop true psi a with
       | Wrong _ -> None
       | Ok a -> if ok (Checker.check_pf psi gamma (Types.map_pf Types.rigid q) (Types.rigid_prop a)) then Some a else None)
  with Checker.EvalTooLong _ | Checker.EvalTooLarge _ -> None

(* only the equations that --strict-definitions accepts *)
let accepted es =
  ok (try Ok (hyps_of es) with Not_found -> Wrong ("",Helper.somepos)) &&
  fst (Definitions.check_definitions true psi (hyps_of es)) = []

(* the verdict on a file: an earlier theorem (or none), the definitions, a theorem *)
let verdict first defs thm =
  reset ();
  (match first with Some t -> ignore (prove [] t) | None -> ());
  let gamma = hyps_of defs in
  Checker.rewrite_rules := lazy (Definitions.rules psi gamma);
  (gamma,prove (List.rev gamma) thm)

(******************** THE MODEL ********************)
type value = B of bool | N of int | L of value list | P of value * value
exception Fuel
exception Large
let fuel = ref 0
let rec size v = match v with
  | B _ -> 1 | N n -> n + 1 | L vs -> List.fold_left (fun n v -> n + size v) 1 vs | P (a,b) -> size a + size b

let rec random_value next tau = match tau with
  | Nat | TyParam _ -> N (next 4)              (* a type that nothing fixes: any one will do *)
  | Bool -> B (next 2 = 0)
  | List a -> let n = next 3 in L (List.init n (fun _ -> random_value next a))
  | PairType (a,b) -> let x = random_value next a in P (x,random_value next b)
  | _ -> raise Not_found

(* the value of a name without an equation for these arguments: random, but always the same *)
let base salt f tau args res =
  let s = ref (Hashtbl.hash (salt,f,StringFormats.to_string_tp tau)) in
  let rec mix v = s := Hashtbl.hash (!s,match v with B b -> if b then 1 else 2 | N n -> n + 3
                                                    | L vs -> List.iter mix vs; List.length vs + 1000
                                                    | P (a,b) -> mix a; mix b; 2000) in
  List.iter mix args;
  random_value (fun n -> s := Hashtbl.hash (!s,7); (!s / 64) mod n) res

let rec spine ((_,t) : term) args = match t with App (a,b) -> spine a (b::args) | _ -> (t,args)

(* the equations: name, its type there, patterns, right side *)
let equations gamma =
  let rec strip (_,a) = match a with Forall (_,_,b) -> strip b | Eq (l,r,_) -> (l,r) | _ -> raise Not_found in
  List.concat (List.map (fun (_,a) -> match (try Some (strip a) with Not_found -> None) with
                         | None -> []
                         | Some (l,r) -> (match spine l [] with
                                          | Var x , ps -> (match Types.tag_of x with
                                                           | Some (f,t) -> [(f,Types.resolve t,ps,r)]
                                                           | None -> if List.mem_assoc x psi then [(x,List.assoc x psi,ps,r)] else [])
                                          | _ -> [])) gamma)

let rec matches ((_,p) : term) v env = match p , v with
  | Var x , _ -> Some ((x,v)::env)
  | Zero , N 0 | Nil , L [] -> Some env
  | Suc p , N n when n > 0 -> matches p (N (n-1)) env
  | Cons (p,q) , L (v::vs) -> (match matches p v env with Some env -> matches q (L vs) env | None -> None)
  | _ -> None

let rec eval salt eqs th env (t : term) =
  decr fuel; if !fuel < 0 then raise Fuel;
  let ev = eval salt eqs th env in
  let v = (match snd t with
    | Zero -> N 0 | Boolean b -> B b | Nil -> L []
    | Suc a -> (match ev a with N n -> N (n+1) | _ -> raise Not_found)
    | Cons (a,b) -> let x = ev a in (match ev b with L vs -> L (x::vs) | _ -> raise Not_found)
    | Pair (a,b) -> let x = ev a in P (x,ev b)
    | Var x when List.mem_assoc x env -> List.assoc x env
    | _ -> (match spine t [] with
            | Var x , args ->
               let (f,tau) = (match Types.tag_of x with
                              | Some (f,tau) -> (f,Checker.subst_type th (Types.resolve tau))
                              | None -> (x,List.assoc x psi)) in
               apply salt eqs f tau (List.map ev args)
            | _ -> raise Not_found)) in
  if size v > 300 then raise Large else v
(* every equation that applies must give the same value *)
and apply salt eqs f tau args =
  let results = List.concat (List.map (fun (g,t,ps,r) ->
    if g <> f then []
    else match Checker.match_type t tau [] with
      | None -> []
      | Some th -> (match List.fold_left2 (fun env p v -> match env with None -> None | Some env -> matches p v env) (Some []) ps args with
                    | None -> []
                    | Some env -> [eval salt eqs th env r])) eqs) in
  match results with
  | [] -> base salt f tau args (snd (split tau))
  | v :: vs -> if List.for_all ((=) v) vs then v else failwith ("two equations for " ^ f ^ " disagree")

(* whether a is true at the types th; hypotheses x = t fix the values of variables *)
let rec truth salt eqs th env ((_,a) : prop) = match a with
  | Eq (t,u,_) -> eval salt eqs th env t = eval salt eqs th env u
  | Implies (a,b) -> not (truth salt eqs th env a) || truth salt eqs th env b
  | Forall (x,tau,b) ->
     let tau = Checker.subst_type th tau in
     let small = (match (tau : tp) with Nat -> [N 0] | List _ -> [L []] | _ -> []) in
     let v = if small <> [] && Random.bool () then any small else random_value Random.int tau in
     truth salt eqs th ((x,v)::env) b
  | _ -> raise Not_found

let random_types a =
  let ps = List.sort_uniq compare (Types.prop_params a) in
  List.map (fun p -> (p,any [Nat;Bool;List Nat;PairType (Bool,Nat)])) ps

let fails = ref 0
let show (h,a) = Printf.sprintf "    [%s] : %s" h (StringFormats.to_string_prop a)
let report what gamma a =
  incr fails;
  if !fails <= 5 then Printf.printf "FAIL: %s\n%s\n  %s\n" what (String.concat "\n" (List.map show gamma)) (StringFormats.to_string_prop a)

(* tries to make a false, in different models *)
let refute what gamma a tries =
  let eqs = equations gamma in
  let rec go n =
    if n > 0 then
      (fuel := 20000;
       match (try if truth (Random.bits ()) eqs (random_types a) [] a then None else Some what with
              | Large -> None
              | Fuel -> Some "an accepted definition does not stop"
              | Failure s -> Some s) with
       | Some s -> report s gamma a
       | None -> go (n-1)) in
  go tries

(******************** THEOREMS ********************)
let theorem_vars = [("ns",List Nat);("bs",List Bool);("xs",List a_);("n",Nat);("y",a_)]

(* a term with some variables and [] exchanged for others of any list type, to get near misses *)
let rec vary ((_,t) : term) :(term) = match t with
  | Var x when List.mem x ["ns";"bs";"xs"] && chance 2 -> at (any ([Var "ns";Var "bs";Var "xs";Nil] : term' list))
  | Nil when chance 3 -> at (Var (any ["ns";"bs";"xs"]))
  | Var _ | Zero | Nil | Boolean _ -> at t
  | App (a,b) -> let a = vary a in at (App (a,vary b))
  | Suc a -> at (Suc (vary a))
  | Cons (a,b) -> let a = vary a in at (Cons (a,vary b))
  | Pair (a,b) -> let a = vary a in at (Pair (a,vary b))

(* one step of an equation, written by hand: the checker must find its instance again *)
let rec theorem defs = if chance 4 then two_types () else theorem_step defs

(* the same function at two types, on empty lists: equal only if its definition says so *)
and two_types () =
  let f = any ["f";"g"] in
  let vars = [("ns",List Nat);("bs",List Bool)] in
  let is x tau = ap (Eq (at (Var x),at Nil,tau)) in
  let eq = ap (Eq (call f [at (Var "ns")],call f [at (Var "bs")],Nat)) in
  let q = aq (ByEval [("n",None);("b",None)]) in
  (List.fold_right (fun (x,tau) q -> aq (ForallR ((x,tau),q))) vars
     (aq (ImpliesR (("n",None),aq (ImpliesR (("b",None),q))))),
   foralls vars (ap (Implies (is "ns" (List Nat),ap (Implies (is "bs" (List Bool),eq))))))

and theorem_step defs =
  let t = gen theorem_vars [Nat;Bool;a_] 3 Nat in
  let unfold ((_,t') as t : term) = match spine t [] with
    | Var f , args when not (chance 3) ->
       let bodies = List.concat (List.map (fun (_,d) ->
         let rec strip (_,a) = match a with Forall (_,_,b) -> strip b | Eq (l,r,_) -> (l,r) | _ -> raise Not_found in
         match (try Some (strip d) with Not_found -> None) with
         | None -> []
         | Some (l,r) ->
         match spine l [] with
         | Var f' , ps when f' = f && List.for_all (fun ((_,p) : term) -> match p with Var _ -> true | _ -> false) ps ->
            let sub = List.map2 (fun ((_,p) : term) a -> match p with Var x -> (x,a) | _ -> assert false) ps args in
            let rec go ((_,t) : term) :(term) = match t with
              | Var x when List.mem_assoc x sub -> List.assoc x sub
              | App (a,b) -> let a = go a in at (App (a,go b))
              | Suc a -> at (Suc (go a))
              | Cons (a,b) -> let a = go a in at (Cons (a,go b))
              | Pair (a,b) -> let a = go a in at (Pair (a,go b))
              | _ -> at t in [go r]
         | _ -> []) defs) in
       if bodies = [] then at t' else any bodies
    | _ -> at t' in
  let u = vary (if chance 3 then gen theorem_vars [Nat;Bool;a_] 3 Nat else unfold t) in
  let given = List.filter (fun _ -> chance 2) [("ns",(Nil : term'),List Nat);("bs",Nil,List Bool);("xs",Nil,List a_);("n",Zero,Nat)] in
  let label x = "is " ^ x in
  let eq (x,(v : term'),tau) = ap (Eq (at (Var x),at v,tau)) in
  let goal = List.fold_right (fun h a -> ap (Implies (eq h,a))) given (ap (Eq (t,u,Nat))) in
  let cited = List.map (fun (x,_,_) -> (label x,None)) given in
  let step = if chance 4 then aq (ByEq (cited @ List.filter (fun _ -> chance 2) (List.map (fun (h,_) -> (h,None)) defs)))
             else aq (ByEval cited) in
  let q = List.fold_right (fun ((x,_,_)) q -> aq (ImpliesR ((label x,None),q))) given step in
  (List.fold_right (fun (x,tau) q -> aq (ForallR ((x,tau),q))) theorem_vars q, foralls theorem_vars goal)

(* xs : 'a list, so that the names of the definitions are used at the fixed 'a before they are defined *)
let earlier () =
  let vs = [("xs",List a_);("y",a_)] in
  let t = List.fold_left (fun t u -> at (App (at (App (at (Var "h"),at (Cons (at (Var "y"),at Nil)))),at (Pair (t,u)))))
            (at Zero) (List.map (fun f -> call f [at (Var (if f = "j" || f = "k" then "y" else "xs"))]) ["f";"g";"r";"e";"k";"j"]) in
  let rec copy ((_,t) : term) = match t with
    | App (a,b) -> let a = copy a in at (App (a,copy b)) | Pair (a,b) -> let a = copy a in at (Pair (a,copy b))
    | Cons (a,b) -> let a = copy a in at (Cons (a,copy b)) | _ -> at t in
  (List.fold_right (fun (x,tau) q -> aq (ForallR ((x,tau),q))) vs (aq (ByEval [])), foralls vs (ap (Eq (t,copy t,Nat))))

let rename = Types.map_prop (Types.map_params (fun a -> TyParam (a ^ "0")))

let () =
  let arg i d = if Array.length Sys.argv > i then int_of_string Sys.argv.(i) else d in
  Random.init (arg 1 2026);
  let n = arg 2 1000 in
  let kept = ref 0 and rejected = ref 0 and yes = ref 0 and no = ref 0 in
  for _ = 1 to n do
    reset ();
    (* definitions, one function at a time, leaving out those that are rejected *)
    let defs = List.fold_left (fun ds f ->
      let es = (try List.mapi (fun i a -> (f ^ " " ^ string_of_int i,a)) (definitions f) with Not_found -> []) in
      if es <> [] && accepted (ds @ es) then (incr kept; ds @ es) else (incr rejected; ds)) [] ["f";"h";"r";"k";"m";"c"] in
    reset ();
    let gamma = hyps_of defs in
    List.iter (fun (_,a) -> refute "an equation of an accepted definition is false" gamma a 5) gamma;
    for _ = 1 to 4 do
      let thm = theorem defs in
      let (gamma,v) = verdict (Some (earlier ())) defs thm in
      (match v with
       | Some a -> incr yes; refute "an accepted theorem is false" gamma a 12
       | None -> incr no);
      let same what ds first = let (gamma,v') = verdict first ds thm in
        if (v = None) <> (v' = None) then report ("accepting a theorem depends on " ^ what) gamma (snd thm) in
      same "an earlier theorem" defs None;
      same "the names of type parameters" (List.map (fun (h,a) -> (h,rename a)) defs) (Some (earlier ()))
    done
  done;
  Printf.printf "%d cases, functions defined: %d (rejected: %d), theorems accepted: %d (rejected: %d), failures: %d\n"
    n !kept !rejected !yes !no !fails;
  if !fails > 0 then exit 1
