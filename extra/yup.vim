" Vim syntax file
" Language: Yup
" Maintainer: Kelsey McKenna
" Latest Revision: 26 December 2015

if exists("b:current_syntax")
  finish
endif

syn region comment start="(\*" end="\*)" 
syn match emptyList '\[\]'
syn match cons '\:\:'
syn match equals '='
syn match implication '=>'
syn match hLabel '\[[a-zA-Z0-9_ ()\']\+\]'
syn match fixedType ' _[a-z][a-zA-Z0-9_\']*'
syn match typeParam "'[a-z][a-zA-Z0-9_']*"
syn match typeBar '|'

syn keyword todo TODO
syn keyword toplevel Imports Types Signatures Definitions Theorem Statement Proof QED Qed
" Looks like * doesn't really get matched ...
syn keyword types bool nat list prop of *
syn keyword terms nil true false zero suc
syn keyword props Truth Falsity and or forall exists
syn keyword proofs since with because assume therefore choose case instantiating is
" justifications: they close a goal, so each branch of a proof ends in one (or in TODO)
syn keyword justification tt

" Match multiple-word keywords. I've included the 'by' keyword here because
" `by absurdity of` won't work if placed anywhere else
syn match wordyJustification 'by\s\+absurdity\s\+of\|by\s\+distinctness\|by\s\+injectivity\|by\s\+evaluation\|evaluation\s\+on\|equality\s\+on\|\<by\>'
" defined after the justifications, so 'by induction on' is structure, not 'by'
syn match wordyProofs 'then\s\+either\|we\s\+know\|on\s\+the\s\+left\|on\s\+the\s\+right\|by\s\+induction\s\+on\|induction\s\+on\|we\s\+get'

let b:current_syntax = "yup"

hi def link toplevel StorageClass
hi def link types Type
hi def link terms Constant
hi def link props Function
hi def link proofs Keyword
hi def link wordyProofs Keyword
hi def link justification PreProc
hi def link wordyJustification PreProc

hi def link todo Todo
hi def link comment Comment
hi def link emptyList Constant
hi def link cons Operator
hi def link implication Operator
hi def link equals Operator
hi def link hLabel Special
hi def link fixedType Type
hi def link typeParam Type
hi def link typeBar Type
