(* Parser Driver - runs the parser and reports parse errors *)
(* author: Yu-Yang Lin *)
(* Parse errors are looked up by the parser state the error happened in.
   The messages for each state are written in parser/Parser.messages. *)
open AbstractSyntax
open StringFormats
open Lexing

module I = Parser.MenhirInterpreter

let parse_failure (msg : string) (pos1 : position) (pos2 : position) =
  ParseError ((Printf.sprintf "error parsing %s" msg),(pos1,pos2))

(* message for the state the parser failed in *)
let error_message (env : 'a I.env) :(string) =
  let state = I.current_state_number env in
  try String.trim (ParserMessages.message state)
  with Not_found -> Printf.sprintf "syntax error (no message for parser state %d)" state

(* start of the error range: the end of the last thing parsed, or the offending token if nothing was parsed *)
let error_start (env : 'a I.env) (lexbuf : lexbuf) :(position) =
  match I.top env with
  | Some (I.Element (_,_,_,endp)) -> endp
  | None                          -> lexeme_start_p lexbuf

(* parse a whole proof file, raises ParseError on a parse error *)
let parse_file (lexbuf : lexbuf) :(proof_file) =
  let supplier = I.lexer_lexbuf_to_supplier Lexer.read lexbuf in
  let succeed v = v in
  let fail checkpoint =
    match checkpoint with
    | I.HandlingError env -> raise (parse_failure (error_message env) (error_start env lexbuf) (lexeme_end_p lexbuf))
    | _                   -> raise (parse_failure "syntax error" (lexeme_start_p lexbuf) (lexeme_end_p lexbuf)) in
  I.loop_handle succeed fail supplier (Parser.Incremental.file_toplevel lexbuf.lex_curr_p)
