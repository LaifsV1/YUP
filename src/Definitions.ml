(* Checked Function Definitions *)
(* author: Yu-Yang Lin *)
(* [notes: section 15] equations in Definitions that define a function are checked to have a solution *)
open AbstractSyntax
open StringFormats
open Checker

type pat = PVar of var | PCon of var * pat list

type entry = { name : var ; pos : pos_range ; head : var ; pats : pat list ; rhs : term ; bound : var list }

(* the constructors of a type with their argument types, None for a type without constructors *)
let constructors_of (tau : tp) :((var * tp list) list option) =
  match tau with
  | Nat            -> Some [("zero",[]);("suc",[Nat])]
  | Bool           -> Some [("true",[]);("false",[])]
  | List a         -> Some [("[]",[]);("::",[a;List a])]
  | PairType (a,b) -> Some [(",",[a;b])]
  | Data (n,ps)    -> (match find_datatype n with
                       | Some { dparams ; dctors = Some cs ; _ } when List.length dparams = List.length ps ->
                          Some (List.map (fun (c,args) -> (c,List.map (subst_type (List.combine dparams ps)) args)) cs)
                       | _ -> None)
  | _              -> None

let rec to_pattern (bound : var list) (t : term) (tau : tp) :(pat option) =
  match snd t with
  | Var x when List.mem x bound -> Some (PVar x)
  | _ -> (match constructor_app t tau with
          | None -> None
          | Some (c,args,tys) ->
             let ps = List.map2 (to_pattern bound) args tys in
             if List.mem None ps then None
             else Some (PCon (c,List.map (function Some p -> p | None -> PVar "_") ps)))

let rec pattern_term (p : pat) :(npTerm) =
  match p with
  | PVar x -> Var x
  | PCon ("zero",[]) -> Zero
  | PCon ("suc",[n]) -> Suc (pattern_term n)
  | PCon ("[]",[]) -> Nil
  | PCon ("::",[x;xs]) -> Cons (pattern_term x,pattern_term xs)
  | PCon ("true",[]) -> Boolean true
  | PCon ("false",[]) -> Boolean false
  | PCon (",",[x;y]) -> Pair (pattern_term x,pattern_term y)
  | PCon (c,ps) -> List.fold_left (fun f q -> App (f,pattern_term q)) (Var c) ps

let call_string (f : var) (ps : pat list) :(string) =
  to_string_npterm (List.fold_left (fun g q -> App (g,pattern_term q)) (Var f) ps)

let rec pattern_vars (p : pat) :(var list) =
  match p with
  | PVar x -> [x]
  | PCon (_,ps) -> List.concat (List.map pattern_vars ps)

let rec take n xs = if n = 0 then [] else match xs with [] -> [] | x :: xs' -> x :: take (n-1) xs'
let rec drop n xs = if n = 0 then xs else match xs with [] -> [] | _ :: xs' -> drop (n-1) xs'

let rec arg_types (tau : tp) :(tp list) =
  match tau with
  | Arrow (a,b) -> a :: arg_types b
  | _ -> []

let rec spine ((p,t) : term) (args : term list) :(term * term list) =
  match t with
  | App (e,v) -> spine e (v::args)
  | _ -> ((p,t),args)

(* an entry forall xs . f p_1 ... p_n = r : tau, with n the number of arguments of f *)
let defining (psi : ctx) ((h,a) : var * prop) :((var * entry) option) =
  let rec strip bound (_,a) =
    match a with
    | Forall (x,_,b) -> strip (x::bound) b
    | Eq (l,r,_) -> Some (List.rev bound,l,r)
    | _ -> None in
  match strip [] a with
  | None -> None
  | Some (bound,l,r) ->
     (match spine l [] with
      | ((_,Var g),args) when not (List.mem (Types.base g) bound) && List.mem_assoc (Types.base g) psi ->
         let f = Types.base g in
         let tys = arg_types (List.assoc f psi) in
         let own = (match Types.tag_of g with                     (* a polymorphic f: at its own type *)
                    | Some (_,tau) ->
                       (match match_type (List.assoc f psi) (Types.resolve tau) [] with
                        | Some sub -> let ys = List.map snd sub in
                                      List.for_all (function TyParam _ -> true | _ -> false) ys
                                      && List.length (List.sort_uniq compare ys) = List.length ys
                        | None -> false)
                    | None -> true) in
         if List.length args <> List.length tys || not own then None
         else
           let ps = List.map2 (to_pattern bound) args tys in
           if List.mem None ps then None
           else Some (f,{ name = h ; pos = fst a ; head = g ; rhs = r ; bound = bound ;
                          pats = List.map (function Some p -> p | None -> PVar "_") ps })
      | _ -> None)

(* an equation about one instance of a polymorphic f, e.g. forall x : nat . f x = r for f : 'a -> nat, with f
   applied to patterns: it is an assumption, not a definition of f; only its first n arguments are kept *)
let at_instance (psi : ctx) ((h,a) : var * prop) :((var * entry) option) =
  let rec strip bound (_,a) =
    match a with
    | Forall (x,_,b) -> strip (x::bound) b
    | Eq (l,r,_) -> Some (List.rev bound,l,r)
    | _ -> None in
  match defining psi (h,a) , strip [] a with
  | None , Some (bound,l,r) ->
     (match spine l [] with
      | ((_,Var g),args) when not (List.mem (Types.base g) bound) && List.mem_assoc (Types.base g) psi ->
         let f = Types.base g in
         let n = List.length (arg_types (List.assoc f psi)) in
         (match Types.tag_of g with
          | Some (_,tau) when List.length args >= n ->
             let ps = List.map2 (to_pattern bound) (take n args) (take n (arg_types (Types.resolve tau))) in
             if List.mem None ps then None
             else Some (f,{ name = h ; pos = fst a ; head = g ; rhs = r ; bound = bound ;
                            pats = List.map (function Some p -> p | None -> PVar "_") ps })
          | _ -> None)
      | _ -> None)
  | _ -> None

(* the function an equation is about, also under implications, e.g. forall n . p n => f n = r *)
let rec about ((_,a) : prop) :(var option) =
  match a with
  | Forall (_,_,b) | Implies (_,b) -> about b
  | Eq (l,_,_) -> (match spine l [] with ((_,Var f),_) -> Some (Types.base f) | _ -> None)
  | _ -> None

(* the arguments of every occurrence of f in t, None when f is not applied to all of its n arguments *)
let rec calls (f : var) (n : int) (t : term) :(term list list option) =
  let all rs = List.fold_left (fun r r' -> match r , r' with
                                           | Some xs , Some ys -> Some (xs @ ys)
                                           | _ -> None) (Some []) rs in
  let (h,args) = spine t [] in
  let inner = all (List.map (calls f n) args) in
  match snd h with
  | Var g when Types.base g = f -> if List.length args >= n
                        then (match inner with Some xs -> Some (args :: xs) | None -> None)
                        else None
  | Suc a -> all [inner; calls f n a]
  | Cons (a,b) | Pair (a,b) -> all [inner; calls f n a; calls f n b]
  | _ -> inner

let rec mentions (g : var) ((_,t) : term) :(bool) =
  match t with
  | Var x -> Types.base x = g
  | App (a,b) | Cons (a,b) | Pair (a,b) -> mentions g a || mentions g b
  | Suc a -> mentions g a
  | Boolean _ | Zero | Nil -> false

(* a polymorphic name in t used at a type parameter that is not in ps, if there is one *)
let rec open_use (ps : var list) ((_,t) : term) :(var option) =
  match t with
  | Var x -> (match Types.tag_of x with
              | Some (b,tau) when List.exists (fun a -> not (List.mem a ps)) (Types.params (Types.resolve tau)) -> Some b
              | _ -> None)
  | App (a,b) | Cons (a,b) | Pair (a,b) -> (match open_use ps a with Some g -> Some g | None -> open_use ps b)
  | Suc a -> open_use ps a
  | Boolean _ | Zero | Nil -> None

let rec overlap (p : pat) (q : pat) :(bool) =
  match p , q with
  | PVar _ , _ | _ , PVar _ -> true
  | PCon (c,ps) , PCon (d,qs) -> c = d && List.for_all2 overlap ps qs

let rec meet (p : pat) (q : pat) :(pat) =
  match p , q with
  | PVar _ , _ -> q
  | _ , PVar _ -> p
  | PCon (c,ps) , PCon (_,qs) -> PCon (c,List.map2 meet ps qs)

(* arguments matched by none of the rows, if there are any *)
let rec missing (rows : pat list list) (tys : tp list) :(pat list option) =
  match tys with
  | [] -> if rows = [] then Some [] else None
  | t :: ts ->
     if rows = [] then Some (List.map (fun _ -> PVar "_") tys)
     else
       let rest = List.map List.tl rows in
       let heads = List.map List.hd rows in
       match constructors_of t with
       | Some cs when List.exists (function PCon _ -> true | PVar _ -> false) heads ->
          let rec first cs =
            match cs with
            | [] -> None
            | (c,args) :: cs' ->
               let k = List.length args in
               let spec = List.concat (List.map2 (fun p r -> match p with
                                                          | PCon (d,ps) -> if d = c then [ps @ r] else []
                                                          | PVar _ -> [List.map (fun _ -> PVar "_") args @ r])
                                                 heads rest) in
               (match missing spec (args @ ts) with
                | Some w -> Some (PCon (c,take k w) :: drop k w)
                | None -> first cs') in
          first cs
       | _ -> (match missing rest ts with Some w -> Some (PVar "_" :: w) | None -> None)

(* the first problem with the equations of f, if there is one *)
let check_function (strict : bool) (f : var) (tys : tp list) (es : entry list) :((string * pos_range) option) =
  let n = List.length tys in
  let ending = definition_ending strict ("the equations for " ^ f) in
  let rec twice xs =
    match xs with
    | [] -> None
    | x :: xs' -> if List.mem x xs' then Some x else twice xs' in
  let variables e =
    match twice e.bound with                                      (* forall x . forall x : the first x is hidden *)
    | Some x -> Some (definition_repeated_binder e.name x ending,e.pos)
    | None ->
    List.fold_left (fun r x -> match r with
                               | Some _ -> r
                               | None -> let k = List.length (List.filter ((=) x) (List.concat (List.map pattern_vars e.pats))) in
                                         if k = 0 then Some (definition_unused_variable e.name x f ending,e.pos)
                                         else if k > 1 then Some (definition_repeated_variable e.name x f ending,e.pos)
                                         else None) None e.bound in
  let rec overlaps es =
    match es with
    | [] -> None
    | e :: es' -> (match List.filter (fun e' -> List.for_all2 overlap e.pats e'.pats) es' with
                   | e' :: _ -> Some (definition_overlap e.name e'.name (call_string f (List.map2 meet e.pats e'.pats)) ending,e'.pos)
                   | [] -> overlaps es') in
  let smaller k e args =
    match List.nth e.pats k , (snd (List.nth args k) : term') with
    | PCon _ as p , Var x -> List.mem x (pattern_vars p)
    | _ -> false in
  let first r f = List.fold_left (fun r x -> match r with Some _ -> r | None -> f x) r in
  let opened e =
    let ps = match Types.tag_of e.head with Some (_,tau) -> Types.params (Types.resolve tau) | None -> [] in
    match open_use ps e.rhs with
    | Some g -> Some (definition_open_type e.name g f ending,e.pos)
    | None -> None in
  match first None variables es with
  | Some w -> Some w
  | None ->
  match first None opened es with
  | Some w -> Some w
  | None ->
  match overlaps es with
  | Some w -> Some w
  | None ->
     let cs = List.map (fun e -> (e,calls f n e.rhs)) es in
     match List.filter (fun (_,c) -> c = None) cs with
     | (e,_) :: _ -> Some (definition_unapplied e.name f ending,e.pos)
     | [] ->
        let cs = List.concat (List.map (fun (e,c) -> match c with
                                                     | Some xs -> List.map (fun args -> (e,args)) xs
                                                     | None -> []) cs) in
        let failing k = List.filter (fun (e,args) -> not (smaller k e args)) cs in
        let ks = List.init n (fun k -> failing k) in
        if cs = [] || List.exists (fun l -> l = []) ks then None
        else
          let best = List.fold_left (fun a b -> if List.length b < List.length a then b else a) cs ks in
          let (e,args) = List.hd best in
          let call = List.fold_left (fun g a -> App (g,Helper.depos_term a)) (Var f) args in
          Some (definition_not_smaller e.name f (to_string_npterm call) ending,e.pos)

(* the functions defined in terms of each other, through other functions *)
let cycles (deps : (var * var list) list) :(var list list) =
  let rec reach seen x =
    if List.mem x seen then seen
    else List.fold_left reach (x::seen) (try List.assoc x deps with Not_found -> []) in
  let in_cycle f = List.exists (fun g -> List.mem f (reach [] g)) (try List.assoc f deps with Not_found -> []) in
  let fs = List.filter in_cycle (List.map fst deps) in
  List.fold_left (fun groups f ->
                  if List.exists (List.mem f) groups then groups
                  else groups @ [List.filter (fun g -> List.mem g (reach [] f) && List.mem f (reach [] g)) fs])
                 [] fs

(* the entries that define each function, the functions in cycles, and those also given by other entries *)
let analyse (psi : ctx) (hs : hyps) =
  let defs = List.fold_left (fun ds h -> match defining psi h with
                                         | None -> ds
                                         | Some (f,e) -> if List.mem_assoc f ds
                                                         then List.map (fun (g,es) -> if g = f then (g,es @ [e]) else (g,es)) ds
                                                         else ds @ [(f,[e])]) [] hs in
  let deps = List.map (fun (f,es) -> (f,List.filter (fun g -> g <> f && List.exists (fun e -> not (List.mem g e.bound) && mentions g e.rhs) es)
                                                  (List.map fst defs))) defs in
  let partly = List.filter (fun f -> List.exists (fun h -> defining psi h = None && about (snd h) = Some f) hs)
                           (List.map fst defs) in
  (defs,cycles deps,partly)

(* the definitions of a file that cannot be checked, and the cases they do not cover *)
let check_definitions (strict : bool) (psi : ctx) (hs : hyps) :((string * pos_range) list * (string * pos_range) list) =
  let (defs,cs,partly) = analyse psi hs in
  let cyclic = List.concat cs in
  let cycle_warnings = List.map (fun c -> let e = List.hd (List.assoc (List.hd c) defs) in
                                          (definition_cycle c (definition_ending strict "their equations"),e.pos)) cs in
  let checked = List.filter (fun (f,_) -> not (List.mem f cyclic)) defs in
  let failures = List.concat (List.map (fun (f,es) ->
                   match check_function strict f (arg_types (List.assoc f psi)) es with
                   | Some w -> [w]
                   | None -> []) checked) in
  let missing_cases = List.concat (List.map (fun (f,es) ->
                        if List.mem f partly || check_function strict f (arg_types (List.assoc f psi)) es <> None then []
                        else match missing (List.map (fun e -> e.pats) es) (arg_types (List.assoc f psi)) with
                             | Some w -> [(definition_not_exhaustive f (call_string f w),(List.hd es).pos)]
                             | None -> []) checked) in
  let clashes = List.concat (List.map (fun h ->
                  match at_instance psi h with
                  | None -> []
                  | Some (f,i) ->
                     (match List.filter (fun e -> List.for_all2 overlap e.pats i.pats) (try List.assoc f defs with Not_found -> []) with
                      | e :: _ -> [(definition_instance e.name i.name (call_string f (List.map2 meet e.pats i.pats)) f
                                      (definition_ending_one strict i.name),i.pos)]
                      | [] -> [])) hs) in
  (cycle_warnings @ failures @ clashes , missing_cases)

(* [notes: section 16] the equations of the checked definitions so far, for evaluation *)
let rules (psi : ctx) (hs : hyps) :((var list * npTerm * npTerm) list) =
  let (defs,cs,_) = analyse psi hs in
  List.concat (List.map (fun (f,es) ->
                 if List.mem f (List.concat cs) || check_function false f (arg_types (List.assoc f psi)) es <> None then []
                 else List.map (fun e -> (e.bound,
                                          List.fold_left (fun g p -> App (g,pattern_term p)) (Var (canon_name e.head)) e.pats,
                                          canon e.rhs)) es) defs)
