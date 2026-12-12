#Makefile for YUP

.DEFAULT_GOAL := all

OCAMLC = ocamlc -c
TARGET = yup.exe
ROOTS_CMO = AbstractSyntax.cmo StringFormats.cmo 
PARSER_CMO = parser/Parser.cmo parser/Lexer.cmo
OTHERS_ML = Version.ml Helper.ml AlphaEquivalence.ml CongruenceClosure.ml Checker.ml TopLevel.ml

all : $(TARGET)

$(TARGET) : $(ROOTS_CMO) $(PARSER_CMO) $(OTHERS_ML)
	ocamlc -I parser/ $(ROOTS_CMO) $(PARSER_CMO) $(OTHERS_ML) -o $(TARGET)
	
parser/Lexer.cmo : AbstractSyntax.cmo StringFormats.cmo parser/Parser.cmo parser/Lexer.ml
	$(OCAMLC) -I parser/ AbstractSyntax.cmo StringFormats.cmo parser/Parser.cmo parser/Lexer.ml

parser/Lexer.ml : parser/Lexer.mll
	ocamllex parser/Lexer.mll

parser/Parser.cmo : AbstractSyntax.cmo StringFormats.cmo parser/Parser.mli parser/Parser.ml
	$(OCAMLC) -I parser/ AbstractSyntax.cmo StringFormats.cmo parser/Parser.mli parser/Parser.ml

# NOTE: parser/Parser.ml and parser/Parser.mli are kept in the repository. They were generated with an
#       older Menhir; newer versions resolve the grammar's 'error' productions differently, so some of
#       the custom parse error messages are lost when regenerating. Only regenerate if Parser.mly changes,
#       by deleting parser/Parser.ml and parser/Parser.mli (or running 'make clean') and then running make.
#       To keep the error messages with a newer Menhir, use the table back-end instead:
#         menhir --table --strategy legacy --infer parser/Parser.mly
#       and add '-I $(shell ocamlfind query menhirLib) menhirLib.cma' to the compile and link lines.
parser/%.ml parser/%.mli : | parser/%.mly AbstractSyntax.cmo StringFormats.cmo
	menhir --infer --explain parser/$*.mly

StringFormats.cmo : AbstractSyntax.cmo StringFormats.ml
	$(OCAMLC) AbstractSyntax.cmo StringFormats.ml

AbstractSyntax.cmo : AbstractSyntax.ml
	$(OCAMLC) AbstractSyntax.ml
	
mostlyclean :
	rm -f *.exe *.cmo *.cmi *~ *#
	rm -f parser/*.cmo parser/*.cmi parser/*~ *# 
	
clean :
	rm -f *.exe *.cmo *.cmi *~ *#
	rm -f parser/*.cmo parser/*.cmi parser/Parser.ml parser/Lexer.ml parser/*~ *#