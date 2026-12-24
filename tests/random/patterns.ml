(* Random test of the functions behind checked definitions and polymorphism, compared with trying values:
   1. two patterns overlap exactly when some value matches both, and their meet is what both match
   2. the missing case of a list of patterns is matched by none of them; without one, every value is matched
   3. unification makes two types equal, and succeeds when they have a common instance; matching a type
      with an instance of it finds that instance
   4. two instances of a name have the same internal name exactly when their types are equal
   usage: patterns.exe [seed] [cases] *)
open AbstractSyntax
open Definitions

let any a = List.nth a (Random.int (List.length a))
let fails = ref 0
let report s = incr fails; if !fails <= 10 then Printf.printf "FAIL %s\n" s

let tree a = Data ("tree",[a])
let types = [Nat;Bool;List Nat;PairType (Nat,Bool);List (PairType (Bool,Bool));tree Bool;List (tree Nat)]
let cs tau = match constructors_of tau with Some cs -> cs | None -> []

(* linear patterns, without the names of variables; values are patterns without variables *)
let rec pattern d tau =
  if d = 0 || Random.int 3 = 0 then PVar "_"
  else let (c,args) = any (cs tau) in PCon (c,List.map (pattern (d-1)) args)
let rec value d tau =
  let ks = if d > 0 then cs tau else List.filter (fun (_,args) -> not (List.mem tau args)) (cs tau) in
  let (c,args) = any ks in PCon (c,List.map (value (d-1)) args)
let rec matches p v = match p , v with
  | PVar _ , _ -> true
  | PCon (c,ps) , PCon (d,vs) -> c = d && List.for_all2 matches ps vs
  | _ -> false
let rec fill tau p = match p with
  | PVar _ -> value 2 tau
  | PCon (c,ps) -> PCon (c,List.map2 fill (List.assoc c (cs tau)) ps)

let rec tp d =
  let s () = tp (d-1) in
  if d = 0 || Random.int 4 = 0
  then any [Nat;Bool;Prop;TyParam "'a";TyParam "'b";TypeVar "'a";TypeVar "'b";Data ("colour",[])]
  else match Random.int 5 with
    | 0 -> List (s ()) | 1 -> let a = s () in Arrow (a,s ()) | 2 -> let a = s () in PairType (a,s ())
    | 3 -> tree (s ()) | _ -> let a = s () in Data ("either",[a;s ()])

(* the same type, or with one part changed: types that are nearly equal *)
let rec near tau =
  if Random.int 4 = 0 then (match tau with
    | TyParam a -> TypeVar a | TypeVar a -> TyParam a
    | Arrow (a,b) -> PairType (a,b) | PairType (a,b) -> Data ("either",[a;b]) | t -> t)
  else match tau with
    | List a -> List (near a) | Arrow (a,b) -> Arrow (near a,b) | PairType (a,b) -> PairType (a,near b)
    | Data (n,ps) -> Data (n,List.map near ps) | t -> t

let () =
  let arg i d = if Array.length Sys.argv > i then int_of_string Sys.argv.(i) else d in
  Random.init (arg 1 2026);
  let n = arg 2 100000 in
  Checker.datatypes := [{ dname = "tree" ; dparams = ["'a"] ;
                          dctors = Some [("leaf",[]);("node",[tree (TyParam "'a");TyParam "'a";tree (TyParam "'a")])] }];
  let over = ref 0 and covered = ref 0 and unified = ref 0 and equal = ref 0 in
  for _ = 1 to n do
    (* 1 *)
    let tau = any types in
    let p = pattern 3 tau and q = pattern 3 tau in
    if overlap p q then
      (incr over;
       let m = meet p q in
       let v = fill tau m in
       if not (matches p v && matches q v) then report "overlap: no common value";
       let w = value 3 tau in
       if (matches p w && matches q w) <> matches m w then report "meet")
    else for _ = 1 to 5 do
      if matches q (fill tau p) || matches p (fill tau q) then report "overlap: missed a common value"
    done;
    (* 2 *)
    let tys = List.init (1 + Random.int 2) (fun _ -> any types) in
    let rows = List.init (1 + Random.int 5) (fun _ -> List.map (pattern 2) tys) in
    let matched vs = List.exists (fun r -> List.for_all2 matches r vs) rows in
    (match missing rows tys with
     | Some w -> if matched (List.map2 fill tys w) then report "missing: the case is covered"
     | None -> incr covered;
               for _ = 1 to 10 do if not (matched (List.map (value 3) tys)) then report "missing: a case was not found" done);
    (* 3 *)
    Types.metas := [];
    let a = tp 3 and b = tp 3 in
    let a' = Types.instantiate a and b' = Types.instantiate b in
    if Types.unify a' b' then (incr unified; if Types.resolve a' <> Types.resolve b' then report "unify: the types differ");
    let sub = [("'a",tp 2);("'b",tp 2)] in
    let inst = Checker.subst_type sub a in
    Types.metas := [];
    if not (Types.unify (Types.instantiate a) inst) then report "unify: an instance was rejected";
    (match Checker.match_type a inst [] with
     | Some s -> if Checker.subst_type s a <> inst then report "match_type: another instance"
     | None -> report "match_type: an instance was rejected");
    (* 4 *)
    let c = near a in
    if a = c then incr equal;
    if (a = c) <> (Checker.instance_name "f" a = Checker.instance_name "f" c)
    then report ("instance_name: " ^ Checker.instance_name "f" a ^ " and " ^ Checker.instance_name "f" c)
  done;
  Printf.printf "%d cases, overlapping: %d, covering: %d, unified: %d, equal types: %d, failures: %d\n"
    n !over !covered !unified !equal !fails;
  if !fails > 0 then exit 1
