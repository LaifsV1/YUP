(* Random test of CongruenceClosure.ml: 'equality on' (cong_entails) is compared with a naive
   congruence closure on random equations between terms.
   usage: congruence_closure.exe [seed] [cases] [term depth] [max equations] *)
open AbstractSyntax

let atoms = [| Var "a"; Var "b"; Var "c"; Var "f"; Zero; Nil; Boolean true |]
let rec gt d : npTerm =
  if d = 0 || Random.int 3 = 0 then atoms.(Random.int (Array.length atoms))
  else match Random.int 4 with
    | 0 | 1 -> App (gt (d-1), gt (d-1)) | 2 -> Suc (gt (d-1))
    | _ -> (if Random.bool () then Cons (gt (d-1), gt (d-1)) else Pair (gt (d-1), gt (d-1)))

let rec subterms t = t :: (match t with
  | App (a,b) | Cons (a,b) | Pair (a,b) -> subterms a @ subterms b
  | Suc n -> subterms n | _ -> [])

(* naive congruence closure over the subterms of the equations and the goal *)
let reference e (t,t') =
  let terms = List.sort_uniq compare (List.concat (List.map (fun (x,y) -> subterms x @ subterms y) ((t,t')::e))) in
  let parent = Hashtbl.create 64 in
  let rec find x = match Hashtbl.find_opt parent x with None -> x | Some y -> find y in
  let union x y = let x = find x and y = find y in if x <> y then Hashtbl.replace parent x y in
  List.iter (fun (x,y) -> union x y) e;
  let changed = ref true in
  while !changed do
    changed := false;
    List.iter (fun s -> List.iter (fun u ->
      if find s <> find u then
        let cong = match s, u with
          | App (a,b), App (c,d) | Cons (a,b), Cons (c,d) | Pair (a,b), Pair (c,d) -> find a = find c && find b = find d
          | Suc a, Suc c -> find a = find c
          | _ -> false in
        if cong then (union s u; changed := true)) terms) terms
  done;
  find t = find t'

let () =
  let arg i d = if Array.length Sys.argv > i then int_of_string Sys.argv.(i) else d in
  Random.init (arg 1 2026);
  let depth = arg 3 3 and maxeqs = arg 4 3 in
  let n = arg 2 20000 and yes = ref 0 and unsound = ref 0 and incomplete = ref 0 in
  for _ = 1 to n do
    let e = List.init (Random.int (maxeqs + 1)) (fun _ -> (gt depth, gt depth)) in
    (* goals: random, or built from the equations to make entailed goals common *)
    let goal = match Random.int 3 with
      | 0 -> (gt depth, gt depth)
      | _ when e <> [] -> let (x,y) = List.nth e (Random.int (List.length e)) in
                          let g = gt 2 in
                          (match Random.int 3 with 0 -> (App (g,x), App (g,y)) | 1 -> (Suc x, Suc y) | _ -> (y, x))
      | _ -> (gt 2, gt 2) in
    let r = reference e goal in
    let c = (CongruenceClosure.cong_entails e goal = Some ()) in
    if r then incr yes;
    if c && not r then (incr unsound;
      if !unsound <= 5 then Printf.printf "UNSOUND: %s |- %s = %s\n"
        (String.concat " ; " (List.map (fun (x,y) -> StringFormats.to_string_npterm x ^ " = " ^ StringFormats.to_string_npterm y) e))
        (StringFormats.to_string_npterm (fst goal)) (StringFormats.to_string_npterm (snd goal)));
    if r && not c then (incr incomplete;
      if !incomplete <= 5 then Printf.printf "INCOMPLETE: %s |- %s = %s\n"
        (String.concat " ; " (List.map (fun (x,y) -> StringFormats.to_string_npterm x ^ " = " ^ StringFormats.to_string_npterm y) e))
        (StringFormats.to_string_npterm (fst goal)) (StringFormats.to_string_npterm (snd goal)))
  done;
  Printf.printf "%d cases, entailed: %d, accepted but not entailed: %d, entailed but rejected: %d\n" n !yes !unsound !incomplete;
  if !unsound + !incomplete > 0 then exit 1
