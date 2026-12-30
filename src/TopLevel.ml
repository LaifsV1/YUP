(* Checker Top Level *)
(* author: Yu-Yang Lin *)
open AbstractSyntax
open StringFormats
open Format
open Lexing
open Checker

(* whether a warning was printed, so the end of the checking line is laid out as after a TODO warning *)
let warned = ref false

(* warns when a top-level name is reused for a different statement: later uses of the name mean the new one *)
let warn_redefined (axioms : hyps) (h : var) (a : prop) :(unit) =
  match (try Some (List.assoc h axioms) with Not_found -> None) with
  | Some old when h <> unused && AlphaEquivalence.alpha_equiv_prop old a = None ->
     let (p1,p2) = Helper.getpos a in
     warned := true;
     print_newline ();
     printf "%s @." (number_types (hypothesis_redefined h old a));
     printf "    @[%s @] @." (line_sprintf p1 p2)
  | _ -> ()

(* the entries of Definitions so far, whose checked definitions are used by evaluation *)
let definitions : hyps ref = ref []

(* whether definitions that cannot be checked are rejected rather than warned about *)
let strict = ref false

let warn_definition ((msg,(p1,p2)) : string * pos_range) :(unit) =
  warned := true;
  print_newline ();
  printf "[warning]: %s @." (number_types msg);
  printf "    @[%s @] @." (line_sprintf p1 p2)

(* [notes: section 15] after the file checks, the function definitions in it *)
let check_definitions_of (file : proof_file) :(unit result) =
  match Definitions.check_definitions !strict !signature !definitions with
  | ((msg,p) :: _ , _) when !strict -> Wrong (msg,p)
  | (ws , ms) -> List.iter warn_definition (ws @ ms); return ()

(* when the file does not check, the warnings about the definitions before the error; a case that is missing
   may be further on, so missing cases are only reported when all the definitions were read *)
let warn_definitions_before_error (file : proof_file) :(unit) =
  let all = List.length (List.concat (List.map (function Def ds -> ds | _ -> []) file)) in
  let (ws,ms) = Definitions.check_definitions !strict !signature !definitions in
  List.iter warn_definition (if List.length !definitions = all then ws @ ms else ws)

(* TopLevel Functions *)
(* each item is checked before the rest of the file, with >>= so that the rest is only checked afterwards:
   declared types must only be visible after their declaration *)
let rec check_file (((types,axioms),proof) : proof_pair) :(unit result) =
  match proof with
  | []        -> return ()
  | (x :: xs) -> (match x with
                  | Sig [] -> check_file ((types,axioms),xs)
                  | Def [] -> check_file ((types,axioms),xs)
                  | Types [] -> check_file ((types,axioms),xs)
                  | Types (d::ds) -> (declare_type types d) >>=
                                       (fun () -> check_file ((types,axioms),(Types ds :: xs)))
                  | Imports _ -> check_file ((types,axioms),xs)          (* already spliced in by load *)
                  | Sig ((p,v,y)::ys) -> ((not_constructor_result v p) >> (check_type (Types.params y) y p) >>
                                          (match (try Some (List.assoc v types) with Not_found -> None) with
                                           | Some old -> Wrong (signature_redeclared v old y,p)
                                           | None     -> return ())) >>=
                                           (fun () -> signature := (v,y)::types;
                                                      check_file ((((v,y)::types),axioms),(Sig ys :: xs)))
                  | Def ((h,y)::ys) -> (elab_prop true types y) >>=                       (* [notes: section 17] *)
                                         (fun y -> warn_redefined axioms h y;
                                                    definitions := !definitions @ [(h,y)];
                                                    let hs = !definitions in
                                                    rewrite_rules := lazy (Definitions.rules types hs);   (*only computed if used*)
                                                    unchecked_functions := lazy (Definitions.unchecked_functions types hs);
                                                    check_file ((types,((h,y)::axioms)),(Def ys :: xs)))
                  | Theorem (h,p,c) -> (elab_prop true types c) >>=
                                         (fun c -> (check_pf types axioms (Types.map_pf Types.rigid p) (Types.rigid_prop c)) >>=
                                                     (fun () -> warn_redefined axioms h c;
                                                                check_file ((types,((h,c)::axioms)),xs))))

(******************** IMPORTS ********************)
(* Imports are spliced into the file before checking: each imported file's items come first, so checking
   the result is checking the files one after the other. A file is included at most once (so a library
   imported twice, e.g. by two other libraries, is not declared twice), and a cycle is an error. *)

exception ImportError of string * pos_range                 (* a library that is missing or in a cycle *)
exception FileParseError of string * string * pos_range     (* last token matched, message, position *)

(* the file that a symbolic link leads to *)
let rec follow_links (path : string) :(string) =
  match (try Some (Unix.readlink path) with Unix.Unix_error _ -> None) with
  | Some p -> follow_links (if Filename.is_relative p then Filename.concat (Filename.dirname path) p else p)
  | None   -> path

(* libraries are looked for next to the importing file, then in the library folder of YUP *)
let library_dir = Filename.concat (Filename.concat (Filename.dirname (follow_links Sys.executable_name)) Filename.parent_dir_name)
                                  (Filename.concat "extra" "library")

(* an absolute path without '.' and '..', to tell whether two paths are the same file *)
let canonical (path : string) :(string) =
  let abs = if Filename.is_relative path then Filename.concat (Sys.getcwd ()) path else path in
  let parts = String.split_on_char '/' abs in
  let rec go acc ps =
    match ps with
    | [] -> List.rev acc
    | ("" | ".") :: ps' -> go acc ps'
    | ".." :: ps' -> go (match acc with [] -> [] | _ :: acc' -> acc') ps'
    | p :: ps' -> go (p :: acc) ps' in
  "/" ^ String.concat "/" (go [] parts)

let done_files : string list ref = ref []     (* files already included *)

(* parse a file; positions are given the file name shown (none for the file being checked) *)
let parse_from (path : string) (shown : string) :(proof_file) =
  let ch = open_in path in
  let lexbuf = Lexing.from_channel ch in
  lexbuf.lex_curr_p <- { lexbuf.lex_curr_p with pos_fname = shown };
  let close () = close_in_noerr ch in
  try let f = ParserDriver.parse_file lexbuf in close (); f
  with
  | ParseError (msg,p) ->
     close ();
     let tok = (match Lexing.lexeme lexbuf with "" -> "end of file" | s -> "\"" ^ s ^ "\"") in
     raise (FileParseError (tok,msg,p))
  | e -> close (); raise e

(* the items of a file with its imports spliced in front; in_progress is the chain of files importing it *)
let rec expand (path : string) (shown : string) (in_progress : string list) (shown_chain : string list) (items : proof_file) :(proof_file) =
  match items with
  | Imports names :: rest ->
     let imported =
       List.concat
         (List.map
            (fun (p,name) ->
             let file = name ^ ".proof" in
             let local = Filename.concat (Filename.dirname path) file in
             let lib = Filename.concat library_dir file in
             let found, found_shown =
               if Sys.file_exists local then local, Filename.concat (Filename.dirname (if shown = "" then path else shown)) file
               else if Sys.file_exists lib then lib, Filename.concat (Filename.concat "extra" "library") file
               else raise (ImportError (import_not_found name [local; lib],p)) in
             if Sys.is_directory found then raise (ImportError (import_folder name found_shown,p));
             let c = canonical found in
             if List.mem c in_progress then raise (ImportError (import_cycle (List.rev (found_shown :: shown_chain)),p))
             else if List.mem c !done_files then []
             else begin
               let f = expand found found_shown (c :: in_progress) (found_shown :: shown_chain) (parse_from found found_shown) in
               done_files := c :: !done_files;
               f
             end)
            names) in
     imported @ rest
  | _ -> items

(* the file being checked, with its imports *)
let load (path : string) :(proof_file) =
  let c = canonical path in
  done_files := [c];
  expand path "" [c] [path] (parse_from path "")

let from_file file = Lexing.from_channel (open_in file);;
let print_usage () =
  Printf.eprintf "    Usage: \n";
  Printf.eprintf "    Windows: .\\yup.exe <file path> \n";
  Printf.eprintf "    Unix:    ./yup.exe <file path> \n";
  Printf.eprintf "    to reject function definitions that cannot be checked: ./yup.exe --strict-definitions <file path> \n";
  Printf.eprintf "    for version number: ./yup.exe --version \n"
let _ =
  try
    (*exactly one param: a file path or --version*)
    let args = Array.to_list Sys.argv in
    let args = if List.length args = 3 && List.nth args 1 = "--strict-definitions"
               then (strict := true; [List.hd args; List.nth args 2]) else args in
    let argv = Array.of_list args in
    if Array.length argv <> 2
    then (Printf.eprintf "    [ARGUMENT ERROR]: expected one file path, got %d arguments \n" (Array.length argv - 1);
          print_usage ();
          exit 1)
    (*check for params other than file paths first*)
    else if argv.(1) = "--version" then (printf "    YUP version: %s \n" Version.version;exit 0)
    else (
      (*assume param is a file path*)
      print_newline ();
      let file = argv.(1) in
      printf "    @[***Opening file: %s" file;
      let _ = open_in file in                                   (* a missing file is reported here *)
      printf ".....[done]***";
      close_box ();
      print_newline ();
      try
        printf "    @[***Lexing and Parsing file.....";
        let new_proof = load file in
        printf ".....[done]*** @]";
        print_newline ();
        printf "    @[***Checking file...............";
        let result = check_file (([],[]),new_proof) in
        (match result with Ok () -> () | Wrong _ -> warn_definitions_before_error new_proof);
        (match result >>= (fun () -> check_definitions_of new_proof) with
         | Ok () -> let i = !success in
                    if i=0 && not !warned
                    then printf ".....[done]***@]"
                    else printf "    ***[done]***";
                    print_newline ();
                    if i=0
                    then printf "    @[***VALIDATION SUCCESSFUL****@]"
                    else printf "    @[***VALIDATION SUCCESSFUL---INCOMPLETE PROOF(S) FOUND****@]" ;
                    print_newline ();
                    print_newline ();
                    exit i
         | Wrong (msg,(p1,p2)) -> if !warned || !success > 0 then printf "    ***[error]***" else printf ".....[error]***@]";
                                  print_newline ();
                                  printf "    @[[VALIDATION FAILURE]:@] @.";
                                  printf "@[%s @] @." (number_types msg);
                                  printf "    @[%s @] @." (line_sprintf p1 p2);
                                  print_newline ();
                                  exit 1)
      with
      | FileParseError (tok_error,msg,(p1,p2)) ->
                                    printf ".....[error]***@]";
                                    print_newline ();
                                    printf "    @[[PARSE ERROR]:@] @.";
                                    printf "    @[(last token matched): %s@] @." tok_error;
                                    printf "@[%s@] @." msg;
                                    printf "    @[%s @] @." (line_sprintf p1 p2);
                                    print_newline ();
                                    exit 1
      | ImportError (msg,(p1,p2)) -> printf ".....[error]***@]";
                                     print_newline ();
                                     printf "    @[[IMPORT ERROR]:@] @.";
                                     printf "@[%s @] @." msg;
                                     printf "    @[%s @] @." (line_sprintf p1 p2);
                                     print_newline ();
                                     exit 1
      | SyntaxError (msg,(p1,p2)) -> printf ".....[error]***@]";
                                     print_newline ();
                                     printf "    @[[SYNTAX ERROR]:@] @. ";
                                     printf "@[%s @] @." msg;
                                     printf "    @[%s @] @." (line_sprintf p1 p2);
                                     print_newline ();
                                     exit 1)
  with
  | Sys_error msg -> printf ".....[error]!***@]";
                     print_newline ();
                     printf "    @[[SYSTEM ERROR]:@] @.";
                     printf "    @[%s @] @." msg;
                     print_newline ();
                     exit 1
  | Stack_overflow -> printf ".....[error]!***@]";
                      print_newline ();
                      printf "    @[[SYSTEM ERROR]:@] @.";
                      printf "    @[%s @] @." too_deep;
                      print_newline ();
                      exit 1
  | e -> Printf.eprintf "    [UNEXPECTED EXCEPTION] : %s \n" (Printexc.to_string e);
         print_usage ();
         Printexc.print_backtrace stderr;
         exit 1
