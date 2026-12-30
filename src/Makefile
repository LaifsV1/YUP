#Makefile for YUP

.DEFAULT_GOAL := all
.DELETE_ON_ERROR :

MENHIRLIB = $(shell menhir --suggest-menhirLib)
OCAMLC = ocamlc -c
TARGET = yup.exe
ROOTS_CMO = AbstractSyntax.cmo StringFormats.cmo
PARSER_CMO = parser/Parser.cmo parser/Lexer.cmo parser/ParserMessages.cmo parser/ParserDriver.cmo
OTHERS_ML = Version.ml Helper.ml Types.ml AlphaEquivalence.ml CongruenceClosure.ml Checker.ml Definitions.ml TopLevel.ml

all : $(TARGET)

$(TARGET) : $(ROOTS_CMO) $(PARSER_CMO) $(OTHERS_ML)
	ocamlc -I $(MENHIRLIB) -I +unix -I parser/ unix.cma menhirLib.cma $(ROOTS_CMO) $(PARSER_CMO) $(OTHERS_ML) -o $(TARGET)

parser/ParserDriver.cmo : $(ROOTS_CMO) parser/Parser.cmo parser/Lexer.cmo parser/ParserMessages.cmo parser/ParserDriver.ml
	$(OCAMLC) -I $(MENHIRLIB) -I parser/ parser/ParserDriver.ml

parser/ParserMessages.cmo : parser/ParserMessages.ml
	$(OCAMLC) -I parser/ parser/ParserMessages.ml

# parse error messages, one per error state of the parser, see the top of parser/Parser.messages
parser/ParserMessages.ml : parser/Parser.mly parser/Parser.messages
	menhir --compile-errors parser/Parser.messages parser/Parser.mly > parser/ParserMessages.ml

parser/Lexer.cmo : AbstractSyntax.cmo StringFormats.cmo parser/Parser.cmo parser/Lexer.ml
	$(OCAMLC) -I parser/ AbstractSyntax.cmo StringFormats.cmo parser/Parser.cmo parser/Lexer.ml

parser/Lexer.ml : parser/Lexer.mll
	ocamllex parser/Lexer.mll

parser/Parser.cmo : AbstractSyntax.cmo StringFormats.cmo parser/Parser.mli parser/Parser.ml
	$(OCAMLC) -I $(MENHIRLIB) -I parser/ parser/Parser.mli parser/Parser.ml

parser/%.ml parser/%.mli : parser/%.mly | AbstractSyntax.cmo StringFormats.cmo
	menhir --table --infer --explain parser/$*.mly

StringFormats.cmo : AbstractSyntax.cmo StringFormats.ml
	$(OCAMLC) AbstractSyntax.cmo StringFormats.ml

AbstractSyntax.cmo : AbstractSyntax.ml
	$(OCAMLC) AbstractSyntax.ml

# the one test to run to check that YUP works, see ../tests/run_tests.sh for what it does
test : $(TARGET)
	@SEED=$(SEED) sh ../tests/run_tests.sh

mostlyclean :
	rm -f *.exe *.cmo *.cmi *~ *#
	rm -f parser/*.cmo parser/*.cmi parser/*~ *#

clean :
	rm -f *.exe *.cmo *.cmi *~ *#
	rm -f parser/*.cmo parser/*.cmi parser/Parser.ml parser/Parser.mli parser/Parser.conflicts
	rm -f parser/Lexer.ml parser/ParserMessages.ml parser/*~ *#
