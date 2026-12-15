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
  | Some old when AlphaEquivalence.alpha_equiv_prop old a = None ->
     let (p1,p2) = Helper.getpos a in
     warned := true;
     print_newline ();
     printf "%s @." (hypothesis_redefined h old a);
     printf "    @[%s @] @." (line_sprintf p1 p2)
  | _ -> ()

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
                  | Sig ((p,v,y)::ys) -> ((not_constructor_result v p) >> (check_type [] y p)) >>=
                                           (fun () -> check_file ((((v,y)::types),axioms),(Sig ys :: xs)))
                  | Def ((h,y)::ys) -> (check_prop types y) >>=
                                         (fun () -> warn_redefined axioms h y;
                                                    check_file ((types,((h,y)::axioms)),(Def ys :: xs)))
                  | Theorem (h,p,c) -> ((check_prop types c) >> (check_pf types axioms p c)) >>=
                                         (fun () -> warn_redefined axioms h c;
                                                    check_file ((types,((h,c)::axioms)),xs)))

let from_file file = Lexing.from_channel (open_in file);;
let print_usage () =
  Printf.eprintf "    Usage: \n";
  Printf.eprintf "    Windows: .\\yup.exe <file path> \n";
  Printf.eprintf "    Unix:    ./yup.exe <file path> \n";
  Printf.eprintf "    for version number: ./yup.exe --version \n"
let _ =
  try
    (*exactly one param: a file path or --version*)
    if Array.length Sys.argv <> 2
    then (Printf.eprintf "    [ARGUMENT ERROR]: expected one file path, got %d arguments \n" (Array.length Sys.argv - 1);
          print_usage ();
          exit 1)
    (*check for params other than file paths first*)
    else if Sys.argv.(1) = "--version" then (printf "    YUP version: %s \n" Version.version;exit 0)
    else (
      (*assume param is a file path*)
      print_newline ();
      let file = Sys.argv.(1) in
      printf "    @[***Opening file: %s" file;
      let lexbuf = from_file file in
      printf ".....[done]***";
      close_box ();
      print_newline ();
      try
        printf "    @[***Lexing and Parsing file.....";
        let new_proof = ParserDriver.parse_file lexbuf in
        printf ".....[done]*** @]";
        print_newline ();
        printf "    @[***Checking file...............";
        (match check_file (([],[]),new_proof) with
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
         | Wrong (msg,(p1,p2)) -> printf ".....[error]***@]";
                                  print_newline ();
                                  printf "    @[[VALIDATION FAILURE]:@] @.";
                                  printf "@[%s @] @." msg;
                                  printf "    @[%s @] @." (line_sprintf p1 p2);
                                  print_newline ();
                                  exit 1)
      with
      | ParseError (msg,(p1,p2)) -> let tok_error = (match Lexing.lexeme lexbuf with
                                                     | "" -> "end of file"
                                                     | s  -> "\""^s^"\"") in
                                    printf ".....[error]***@]";
                                    print_newline ();
                                    printf "    @[[PARSE ERROR]:@] @.";
                                    printf "    @[(last token matched): %s@] @." tok_error;
                                    printf "@[%s@] @." msg;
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
  | e -> Printf.eprintf "    [UNEXPECTED EXCEPTION] : %s \n" (Printexc.to_string e);
         print_usage ();
         Printexc.print_backtrace stderr;
         exit 1
