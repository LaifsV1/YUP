{
  open Parser
  open StringFormats
  open Lexing

  let next_line lexbuf =
    let pos = lexbuf.Lexing.lex_curr_p in
    lexbuf.Lexing.lex_curr_p <-
      { pos with
        Lexing.pos_lnum = pos.Lexing.pos_lnum + 1;
        Lexing.pos_bol = pos.Lexing.pos_cnum;
      }

  (* a multi-word keyword can have line breaks between its words: count them, for line numbers *)
  let keyword_lines lexbuf =
    String.iteri (fun i c ->
        if c = '\n' then
          let pos = lexbuf.Lexing.lex_curr_p in
          lexbuf.Lexing.lex_curr_p <-
            { pos with
              Lexing.pos_lnum = pos.Lexing.pos_lnum + 1;
              Lexing.pos_bol = lexbuf.Lexing.lex_start_p.Lexing.pos_cnum + i + 1;
            })
      (Lexing.lexeme lexbuf)

  let lex_failure (msg : string) (pos1 : position) (pos2 : position) =
    SyntaxError (("error lexing "^ msg),(pos1,pos2))

}

let var = ['a'-'z']['A'-'Z' 'a'-'z' '0'-'9' '_' '\'']*
let hchar = ['A'-'Z' 'a'-'z' '0'-'9' '_' ' ' '(' ')' '\'']
let hvar = '[' hchar* ']'
let not_hchar = [^ 'A'-'Z' 'a'-'z' '0'-'9' '_' ' ' '(' ')' '\'' ']'] ['\128'-'\191']*      (* also a character of several bytes *)
let pvar = ['A'-'Z']['A'-'Z' 'a'-'z' '0'-'9' '_' '\'']*
let tpvar = '_'['a'-'z' '0'-'9' '_' '\'']*
let typaram = '\''['a'-'z']['A'-'Z' 'a'-'z' '0'-'9' '_' '\'']*
let open_comment = "(*"
let close_comment = "*)"
let white = [' ' '\t']+
let gap = [' ' '\t' '\r' '\n']+           (* between the words of a multi-word keyword *)
let newline = '\r' | '\n' | "\r\n"

rule read = parse
  | white           { read lexbuf }
  | newline         { next_line lexbuf; read lexbuf }
  | '{'             { OPEN_CURLY }
  | '}'             { CLOSE_CURLY }
  | '('             { OPEN_PAREN }
  | ')'             { CLOSE_PAREN }
  | "[]"            { Nil_TERM }
  | "nil"           { Nil_TERM }
  | ':'             { COLON }
  | ','             { COMMA }
  | ';'             { SEMICOLON }
  | '.'             { DOT }
  | "bool"          { Bool_TYPE }
  | "nat"           { Nat_TYPE }
  | "list"          { List_TYPE_OP }
  | "->"            { Arrow_TYPE_OP }
  | '*'             { Pair_TYPE_OP }
  | "prop"          { Prop_TYPE }
  | "of"            { Of_TYPE }
  | '|'             { BAR }
  | "true"          { True_TERM }
  | "false"         { False_TERM }
  | "zero"          { Zero_TERM }
  | "::"            { Cons_TERM_OP }
  | "suc"           { Suc_TERM_OP }
  | "Truth"         { Truth_PROP }
  | "Falsity"       { Falsity_PROP }
  | "and"           { And_PROP_OP }
  | "or"            { Or_PROP_OP }
  | "=>"            { Implies_PROP_OP }
  | "="             { Eq_OP }
  | "forall"        { Forall_PROP }
  | "exists"        { Exists_PROP }
  | "tt"            { TT_PROOF }
  | "by" gap "absurdity" gap "of" { keyword_lines lexbuf; Absurd_PROOF }
  | "since"         { Since_PROOF }    (*changed syntax*)
  | "then" gap "either" { keyword_lines lexbuf; Then_PROOF }     (*changed syntax*)
  | "with"          { With_PROOF }
  | "on" gap "the" gap "left" { keyword_lines lexbuf; Left_PROOF }     (*changed syntax*)
  | "on" gap "the" gap "right" { keyword_lines lexbuf; Right_PROOF }    (*changed syntax*)
  | "because"       { Because_PROOF }
  | "assume"        { Assume_PROOF }
  | "by" gap "distinctness" { keyword_lines lexbuf; Distinct_PROOF }
  | "by" gap "evaluation" { keyword_lines lexbuf; Eval_PROOF }
  | "by" gap "injectivity" { keyword_lines lexbuf; Inject_PROOF }
  | "by"            { By_PROOF }
  | "therefore"     { Therefore_PROOF }
  | "choose"        { Choose_PROOF }
  | "induction" gap "on" { keyword_lines lexbuf; Induction_PROOF }
  | "case"          { Case_PROOF }
  | "equality" gap "on" { keyword_lines lexbuf; Equality_PROOF }
  | "evaluation" gap "on" { keyword_lines lexbuf; EvalOn_PROOF }
  | "we" gap "know" { keyword_lines lexbuf; WeKnow_PROOF }
  | "we" gap "get" { keyword_lines lexbuf; WeGet_PROOF }
  | "instantiating" { Instan_PROOF }
  | "is"            { Is_PROOF }
  | "TODO"          { TODO_PROOF }
  | "Signatures"    { SIGNATURES }
  | "Definitions"   { DEFINITIONS }
  | "Types"         { TYPES }
  | "Imports"       { IMPORTS }
  | "Theorem"       { THEOREM }
  | "Statement"     { STATEMENT }
  | "Proof"         { PROOF }
  | "QED"           { QED }
  | "Qed"           { QED }
  | hvar as x       { HVAR x }
  | ('[' hchar*) as x (not_hchar as c)?
                    { let p = lexeme_start_p lexbuf in
                      let got = match c with
                        | None -> "the end of the file" | Some ("\n" | "\r") -> "the end of the line" | Some "\t" -> "a tab"
                        | Some c -> "'"^c^"'" in
                      raise (lex_failure ("'"^x^"': expected ']' but got "^got^", the name of a hypothesis can only have letters, "
                                          ^"digits, spaces, underscores, apostrophes and parentheses")
                               p { p with pos_cnum = p.pos_cnum + String.length x }) }
  | tpvar as x      { let n = String.sub x 1 (String.length x - 1) in
                      let n = if n <> "" && n.[0] >= 'a' && n.[0] <= 'z' then n else "t" in
                      raise (lex_failure ("'"^x^"' is not a type: declare it with 'Types: "^n^" ;' for one fixed type, "
                                          ^"or use a type parameter such as 'a for any type")
                               (lexeme_start_p lexbuf) (lexeme_end_p lexbuf)) }
  | typaram as x    { TYPARAM x }
  | pvar as x       { PVAR x }
  | var as x        { VAR x }
  | eof             { EOF }
  | "\239\187\191"  { if lexeme_start lexbuf > 0 then raise (lex_failure "unexpected byte order mark" (lexeme_start_p lexbuf) (lexeme_end_p lexbuf));
                      (* the byte order mark that some editors write at the start of a file; it is not a column *)
                      lexbuf.lex_curr_p <- { lexbuf.lex_curr_p with pos_bol = lexbuf.lex_curr_p.pos_cnum };
                      read lexbuf }
  | open_comment    { comment (lexeme_start_p lexbuf) (lexeme_end_p lexbuf) lexbuf }
  | _               { raise (lex_failure ("unknown symbol '"^(lexeme lexbuf)^"'") (lexeme_start_p lexbuf) (lexeme_end_p lexbuf)) }
(* p1 and p2 are where the comment starts *)
and comment p1 p2 = parse
  | close_comment   { read lexbuf }
  | newline         { next_line lexbuf; comment p1 p2 lexbuf }
  | eof             { raise (lex_failure "this comment is not closed, '*)' is missing" p1 p2) }
  | _               { comment p1 p2 lexbuf }
{
}
