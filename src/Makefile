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
	ocamlc -I $(MENHIRLIB) -I parser/ menhirLib.cma $(ROOTS_CMO) $(PARSER_CMO) $(OTHERS_ML) -o $(TARGET)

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

# runs every test in ../tests and compares the output with the expected output, see ../tests/run_tests.sh
test : $(TARGET)
	sh ../tests/run_tests.sh

# checks that parser/Parser.messages has a message for every error state of the parser,
# run this after changing parser/Parser.mly
check-messages : parser/Parser.mly parser/Parser.messages
	menhir --list-errors parser/Parser.mly > parser/Parser_all.messages
	menhir --compare-errors parser/Parser_all.messages --compare-errors parser/Parser.messages parser/Parser.mly ; \
	  status=$$? ; rm -f parser/Parser_all.messages ; exit $$status

mostlyclean :
	rm -f *.exe *.cmo *.cmi *~ *#
	rm -f parser/*.cmo parser/*.cmi parser/*~ *#

clean :
	rm -f *.exe *.cmo *.cmi *~ *#
	rm -f parser/*.cmo parser/*.cmi parser/Parser.ml parser/Parser.mli parser/Parser.conflicts
	rm -f parser/Lexer.ml parser/ParserMessages.ml parser/*~ *#
