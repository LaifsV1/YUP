(* Type Variables and Unification *)
(* author: Yu-Yang Lin *)
(* [notes: section 17] 'a in a top-level signature, definition or theorem is a type parameter (TyParam);
   inside a proof it is rigid (TypeVar "'a"); unification variables are TyParam "?n" *)
open AbstractSyntax

let metas : (var * tp) list ref = ref []
let meta_count = ref 0

let is_meta (a : var) :(bool) = String.length a > 0 && a.[0] = '?'

let fresh_meta () :(tp) = incr meta_count; TyParam ("?" ^ string_of_int !meta_count)

let rec resolve (tau : tp) :(tp) =
  match tau with
  | TyParam a when is_meta a -> (try resolve (List.assoc a !metas) with Not_found -> tau)
  | List t          -> List (resolve t)
  | Arrow (a,b)     -> Arrow (resolve a,resolve b)
  | PairType (a,b)  -> PairType (resolve a,resolve b)
  | Data (n,ps)     -> Data (n,List.map resolve ps)
  | _               -> tau

let rec occurs (a : var) (tau : tp) :(bool) =
  match tau with
  | TyParam b       -> a = b
  | List t          -> occurs a t
  | Arrow (b,c)
  | PairType (b,c)  -> occurs a b || occurs a c
  | Data (_,ps)     -> List.exists (occurs a) ps
  | _               -> false

(* [notes: section 17.7, unification] binds unification variables so that a and b are equal; other type variables are rigid *)
let rec unify (a : tp) (b : tp) :(bool) =
  match resolve a , resolve b with
  | TyParam x , TyParam y when x = y -> true
  | TyParam x , t when is_meta x -> if occurs x t then false else (metas := (x,t) :: !metas; true)
  | t , TyParam y when is_meta y -> if occurs y t then false else (metas := (y,t) :: !metas; true)
  | List a , List b -> unify a b
  | Arrow (a,b) , Arrow (c,d)
  | PairType (a,b) , PairType (c,d) -> unify a c && unify b d
  | Data (n,ps) , Data (m,qs) -> n = m && List.length ps = List.length qs && List.for_all2 unify ps qs
  | a , b -> a = b

(* the type parameters of a type, other than unification variables *)
let rec params (tau : tp) :(var list) =
  match tau with
  | TyParam a when not (is_meta a) -> [a]
  | List t          -> params t
  | Arrow (a,b)
  | PairType (a,b)  -> params a @ params b
  | Data (_,ps)     -> List.concat (List.map params ps)
  | _               -> []

let rec map_params (f : var -> tp) (tau : tp) :(tp) =
  match tau with
  | TyParam a when not (is_meta a) -> f a
  | List t          -> List (map_params f t)
  | Arrow (a,b)     -> Arrow (map_params f a,map_params f b)
  | PairType (a,b)  -> PairType (map_params f a,map_params f b)
  | Data (n,ps)     -> Data (n,List.map (map_params f) ps)
  | _               -> tau

(* a fresh unification variable for each type parameter *)
let instantiate (tau : tp) :(tp) =
  let sub = List.map (fun a -> (a,fresh_meta ())) (List.sort_uniq compare (params tau)) in
  map_params (fun a -> List.assoc a sub) tau

(* the types written in a proposition *)
let rec map_prop (f : tp -> tp) ((p,a) : prop) :(prop) =
  match a with
  | And (b,c)        -> (p,And (map_prop f b,map_prop f c))
  | Or (b,c)         -> (p,Or (map_prop f b,map_prop f c))
  | Implies (b,c)    -> (p,Implies (map_prop f b,map_prop f c))
  | Eq (t,u,tau)     -> (p,Eq (t,u,f tau))
  | Forall (x,tau,b) -> (p,Forall (x,f tau,map_prop f b))
  | Exists (x,tau,b) -> (p,Exists (x,f tau,map_prop f b))
  | ForallProp (x,b) -> (p,ForallProp (x,map_prop f b))
  | Truth | Falsity | PropVar _ | TermProp _ -> (p,a)

(* the types written in a proof *)
let rec map_pf (f : tp -> tp) ((p,q) : pf) :(pf) =
  let h ((x,a) : hvar) :(hvar) = (x,(match a with Some a -> Some (map_prop f a) | None -> None)) in
  let r = map_pf f in
  (p,match q with
     | TruthR | Distinctness | Injectivity | Todo -> q
     | FalsityL x -> FalsityL (h x)
     | AndL ((x,y),z,q') -> AndL ((h x,h y),h z,r q')
     | AndR (q1,q2) -> AndR (r q1,r q2)
     | OrL (x,(y,q1),(z,q2)) -> OrL (h x,(h y,r q1),(h z,r q2))
     | OrR1 q' -> OrR1 (r q')
     | OrR2 q' -> OrR2 (r q')
     | ImpliesL (q1,(x,y),q2) -> ImpliesL (r q1,(h x,h y),r q2)
     | ImpliesR (x,q') -> ImpliesR (h x,r q')
     | By x -> By (h x)
     | Therefore (q',a) -> Therefore (r q',map_prop f a)
     | ExistsR (t,q') -> ExistsR (t,r q')
     | ExistsL ((y,x),z,q') -> ExistsL ((y,h x),h z,r q')
     | ForallR ((y,tau),q') -> ForallR ((y,f tau),r q')
     | ForallL (x,y,t,q') -> ForallL (h x,h y,t,r q')
     | ForallPropR (y,q') -> ForallPropR (y,r q')
     | ByIndNat (q1,(n,x,q2)) -> ByIndNat (r q1,(n,h x,r q2))
     | ByIndList (q1,(ys,x,q2)) -> ByIndList (r q1,(ys,h x,r q2))
     | ByIndBool (q1,q2) -> ByIndBool (r q1,r q2)
     | ByIndData (n,cs) -> ByIndData (n,List.map (fun (cp,c,ys,xs,q') -> (cp,c,ys,List.map h xs,r q')) cs)
     | ByEq xs -> ByEq (List.map h xs)
     | ByEval xs -> ByEval (List.map h xs)
     | HypLabel (x,a,q1,q2) -> HypLabel (x,map_prop f a,r q1,r q2)
     | SpineApp (x,s) -> SpineApp (h x,List.map (function SpineH y -> SpineH (h y) | a -> a) s)
     | Instantiate (x,a,y,xs,q') -> Instantiate (x,map_prop f a,h y,List.map (fun (z,b) -> (z,map_prop f b)) xs,r q'))

(* inside a proof, 'a is one fixed type *)
let rigid (tau : tp) :(tp) = map_params (fun a -> TypeVar a) tau

(******************** INSTANCES OF POLYMORPHIC NAMES ********************)
(* each occurrence of a polymorphic name f is a variable f@n, with its type at that occurrence;
   different instances are different symbols, as in the semantics *)
let tags : (var , var * tp) Hashtbl.t = Hashtbl.create 64
let tag_count = ref 0

let new_tag (base : var) (tau : tp) :(var) =
  incr tag_count;
  let x = base ^ "@" ^ string_of_int !tag_count in
  Hashtbl.replace tags x (base,tau); x

let tag_of (x : var) :((var * tp) option) = try Some (Hashtbl.find tags x) with Not_found -> None

let base (x : var) :(var) = match tag_of x with Some (b,_) -> b | None -> x

(* runs f and forgets what it solved *)
let forget (f : unit -> 'a) :('a) =
  let saved = !metas in
  let v = f () in
  metas := saved; v

let rec map_term (f : var -> var) ((p,t) : term) :(term) =
  (p,match t with
     | Var x       -> Var (f x)
     | App (a,b)   -> App (map_term f a,map_term f b)
     | Suc a       -> Suc (map_term f a)
     | Cons (a,b)  -> Cons (map_term f a,map_term f b)
     | Pair (a,b)  -> Pair (map_term f a,map_term f b)
     | Boolean _ | Zero | Nil -> t)

let rec map_prop_vars (f : var -> var) ((p,a) : prop) :(prop) =
  let r = map_prop_vars f in
  (p,match a with
     | And (b,c)        -> And (r b,r c)
     | Or (b,c)         -> Or (r b,r c)
     | Implies (b,c)    -> Implies (r b,r c)
     | Eq (t,u,tau)     -> Eq (map_term f t,map_term f u,tau)
     | Forall (x,tau,b) -> Forall (x,tau,r b)
     | Exists (x,tau,b) -> Exists (x,tau,r b)
     | ForallProp (x,b) -> ForallProp (x,r b)
     | TermProp t       -> TermProp (map_term f t)
     | Truth | Falsity | PropVar _ -> a)

(* the instance of a prop with its type parameters replaced by sub, as new instances of its names *)
let subst_prop (sub : var -> tp) (a : prop) :(prop) =
  let a' = map_prop (map_params sub) a in
  map_prop_vars (fun x -> match tag_of x with
                          | Some (b,tau) when params tau <> [] -> new_tag b (map_params sub tau)
                          | _ -> x) a'

let rec tags_of_term ((_,t) : term) :(var list) =
  match t with
  | Var x -> if tag_of x <> None then [x] else []
  | App (a,b) | Cons (a,b) | Pair (a,b) -> tags_of_term a @ tags_of_term b
  | Suc a -> tags_of_term a
  | Boolean _ | Zero | Nil -> []

let rec tags_of_prop ((_,a) : prop) :(var list) =
  match a with
  | And (b,c) | Or (b,c) | Implies (b,c) -> tags_of_prop b @ tags_of_prop c
  | Eq (t,u,_) -> tags_of_term t @ tags_of_term u
  | Forall (_,_,b) | Exists (_,_,b) | ForallProp (_,b) -> tags_of_prop b
  | TermProp t -> tags_of_term t
  | Truth | Falsity | PropVar _ -> []

let rec types_of_prop ((_,a) : prop) :(tp list) =
  match a with
  | And (b,c) | Or (b,c) | Implies (b,c) -> types_of_prop b @ types_of_prop c
  | Eq (_,_,tau) -> [tau]
  | Forall (_,tau,b) | Exists (_,tau,b) -> tau :: types_of_prop b
  | ForallProp (_,b) -> types_of_prop b
  | Truth | Falsity | PropVar _ | TermProp _ -> []

(* the type parameters of a stored proposition: it holds for every type in their place *)
let prop_params (a : prop) :(var list) =
  List.sort_uniq compare (List.concat (List.map params (types_of_prop a @
                                                          List.map (fun x -> match tag_of x with
                                                                             | Some (_,tau) -> tau
                                                                             | None -> Bool) (tags_of_prop a))))

(* a fresh instance of a stored proposition, with unification variables for its type parameters *)
let instance (a : prop) :(prop) =
  match prop_params a with
  | [] -> a
  | ps -> let sub = List.map (fun x -> (x,fresh_meta ())) ps in
          subst_prop (fun x -> List.assoc x sub) a

let rec metas_of (tau : tp) :(var list) =
  match resolve tau with
  | TyParam a when is_meta a -> [a]
  | List t -> metas_of t
  | Arrow (a,b) | PairType (a,b) -> metas_of a @ metas_of b
  | Data (_,ps) -> List.concat (List.map metas_of ps)
  | _ -> []

(* a type with a part that nothing fixes: a unification variable, or what close made of one ('_n) *)
let rec not_known (tau : tp) :(bool) =
  match resolve tau with
  | TyParam a | TypeVar a -> is_meta a || (String.length a > 1 && a.[1] = '_')
  | List t -> not_known t
  | Arrow (a,b) | PairType (a,b) -> not_known a || not_known b
  | Data (_,ps) -> List.exists not_known ps
  | _ -> false

let rigid_count = ref 0

(* [notes: section 17.7, close] the unification variables left in a prop become fresh types: rigid ones (TypeVar) inside a proof,
   type parameters (TyParam) in a top-level entry; then the types are resolved *)
let close (top : bool) (a : prop) :(prop) =
  let ms = List.concat (List.map metas_of (types_of_prop a @
                                             List.map (fun x -> match tag_of x with
                                                                | Some (_,tau) -> tau
                                                                | None -> Bool) (tags_of_prop a))) in
  List.iter (fun m -> if metas_of (TyParam m) <> [] then
                        (incr rigid_count;
                         let n = "'_" ^ string_of_int !rigid_count in
                         ignore (unify (TyParam m) (if top then TyParam n else TypeVar n)))) ms;
  let a' = map_prop resolve a in
  map_prop_vars (fun x -> match tag_of x with
                          | Some (b,tau) when metas_of tau <> [] || resolve tau <> tau -> new_tag b (resolve tau)
                          | _ -> x) a'

(* inside a proof of a statement, its type parameters are rigid *)
let rigid_prop (a : prop) :(prop) = subst_prop (fun x -> TypeVar x) a
