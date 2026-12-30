(* Abstract Congruence Closure *)
(* author: Yu-Yang Lin *)
(* algorithm from "Abstract Congruence Closure" by Leo Bachmair, Ashish Tiwari, Laurent Vigneron *)

(* The rules are those of section 8.1 of the notes, in a fixed order: the equations of E are taken one at a
   time, and each is applied everywhere before the next is taken. R is kept in hash tables, so that a rule is
   found by its left side. The rules that are used are named in comments. Three of them have no code:
     Ori1  both sides of an equation are given a constant (Ext, Sim) before it is made a rule
     Ded2  an equation is simplified first (Sim), so a constant never gets a second C-rule
     Com   the right side of a rule is only rewritten with the C-rules when it is used (normal) *)
open AbstractSyntax
open StringFormats


(******** TYPE DEFINITIONS ********)
(*notes: [section 8.1.1]*)
type rules = { cs   : (var , var) Hashtbl.t ;        (* C: c -> d *)
               ds   : (npTerm , var) Hashtbl.t ;     (* D: f(c_0, ... , c_k) -> c *)
               uses : (var , npTerm) Hashtbl.t }     (* the left sides of D that c is in; some may be gone *)

(*fresh function and global variable - this is a reserved string, users cannot have underscore variables.*)
(*notes: [section 8.1.2]*)
let var_c = ref 0
let fresh_c () = var_c := !var_c + 1; "_c_" ^ string_of_int (!var_c) ^ "_" (*format: _c_int_*)

(* applies f to the arguments of a term constructor *)
let map_args (f : npTerm -> npTerm) (t : npTerm) :(npTerm) =
  match t with
  | App (a,b)  -> App (f a,f b)
  | Cons (a,b) -> Cons (f a,f b)
  | Pair (a,b) -> Pair (f a,f b)
  | Suc a      -> Suc (f a)
  | Var _ | Boolean _ | Zero | Nil -> t


(**************** STATE TRANSITION RULES ****************)
(* rewrites a constant with the C-rules *)
let rec normal (r : rules) (c : var) :(var) =
  match Hashtbl.find_opt r.cs c with
  | Some d -> normal r d
  | None   -> c

(* rewrites t with the rules, from the inside out (Sim); ext: a subterm without a rule gets a new constant (Ext) *)
let rec reduce (r : rules) (ext : bool) (t : npTerm) :(npTerm) =
  let t = map_args (reduce r ext) t in
  match Hashtbl.find_opt r.ds t with
  | Some c      -> Var (normal r c)                                                      (*Simplification*)
  | None when ext -> let c = fresh_c () in add_drule r t c; Var c                        (*Extension*)
  | None        -> t

(* adds the D-rule t -> c *)
and add_drule (r : rules) (t : npTerm) (c : var) :(unit) =
  match Hashtbl.find_opt r.ds t with
  | Some d -> equate r c d                                                               (*Deduction1*)
  | None   -> Hashtbl.replace r.ds t c;
              ignore (map_args (function Var x as a -> Hashtbl.add r.uses x t; a | a -> a) t)

(* adds the equation c = d between two constants *)
and equate (r : rules) (c : var) (d : var) :(unit) =
  let c = normal r c and d = normal r d in                                               (*Simplification*)
  if c <> d then                                                                         (*Deletion, if equal*)
    let (c,d) = if c < d then (c,d) else (d,c) in
    Hashtbl.replace r.cs c d;                                                            (*Orientation2, Orientation3*)
    let collapse t =                                                                     (*Collapse*)
      match Hashtbl.find_opt r.ds t with
      | Some e -> Hashtbl.remove r.ds t;
                  add_drule r (map_args (function Var x -> Var (normal r x) | a -> a) t) e
      | None   -> () in
    List.iter collapse (Hashtbl.find_all r.uses c)


(******** BUILDING THE CLOSURE ********)
let build_closure (e : (npTerm * npTerm) list) :(rules) =
  let r = { cs = Hashtbl.create 64 ; ds = Hashtbl.create 64 ; uses = Hashtbl.create 64 } in
  List.iter (fun (t,t') -> match reduce r true t , reduce r true t' with
                           | Var c , Var d -> equate r c d
                           | _ -> ()) e;                                                 (*not reached: with Ext, both are constants*)
  r


(******** CONGRUENCE ENTAILS ********)
(* e : (t_i, t'_i) |= (t = t') *)
let cong_entails (e : (npTerm * npTerm) list) ((t,t') : (npTerm * npTerm)) :(unit option) =
  let r = build_closure e in
  if reduce r false t = reduce r false t' then Some () else None

let cong_entails_result (e : (npTerm * npTerm) list) (t : (npTerm * npTerm)) (p : pos_range) :(unit result) =
  match cong_entails e t with
  | Some () -> return ()
  | None    -> Wrong (etails_error t,p)
