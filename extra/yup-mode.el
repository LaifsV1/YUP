;; PROOF-CHECKER-MODE
;; author: Yu-Yang Lin (August 2015)
;; ---------------------------------
;; To use, add to your .emacs the following:
;;    (load "<path>/yup-mode.el")
;;    (add-to-list 'auto-mode-alist '("\\.proof$" . yup-mode))

;; define categories of keywords
(setq proof-toplevel '("Imports" "Types" "Signatures" "Definitions" "Theorem" "Statement" "Proof" "QED" "Qed"))
(setq proof-types    '("bool" "nat" "list" "prop" "*" "of" "|"))
(setq proof-terms    '("nil" "true" "false" "zero" "suc"))
(setq proof-props    '("Truth" "Falsity" "and" "or" "forall" "exists"))
(setq proof-proofs   '("since" "then either" "with" "on the left" "on the right"
                       "because" "assume" "therefore" "choose" "by induction on" "induction on" "case"
                       "we know" "we get" "instantiating" "is"))
;; justifications: they close a goal, so each branch of a proof ends in one (or in TODO)
(setq proof-justify  '("tt" "by absurdity of" "by distinctness" "by injectivity" "by evaluation" "evaluation on" "equality on" "by"))

;; generate regex string for each category of keywords
(setq proof-toplevel-regexp (regexp-opt proof-toplevel 'words))
(setq proof-types-regexp    (regexp-opt proof-types    'words))
(setq proof-terms-regexp    (regexp-opt proof-terms    'words))
(setq proof-props-regexp    (regexp-opt proof-props    'words))
;; multi-word keywords can have any spaces or tabs between their words
(setq proof-proofs-regexp   (replace-regexp-in-string " " "[ \t]+" (regexp-opt proof-proofs   'words)))
(setq proof-justify-regexp  (replace-regexp-in-string " " "[ \t]+" (regexp-opt proof-justify  'words)))

;; create the list for font-lock.
;; each category of keyword is given a particular face
(setq proof-font-lock-keywords
      `(
        ;; adding regexp strings here.
        ("TODO"                            . font-lock-warning-face)
        ("(\\*[\0-\377[:nonascii:]]*?\\*)" . font-lock-comment-face)
        ("\\[\\]"                          . font-lock-constant-face)
        ("\\:\\:"                          . font-lock-constant-face)
        ("\\[[[:alnum:]_ ()']*?\\]"        . font-lock-function-name-face)
        ("=>"                              . font-lock-function-name-face)
        ("="                               . font-lock-function-name-face)
        (" _[a-z][[:alnum:]_']*"           . font-lock-type-face)
        ("'[a-z][[:alnum:]_']*"            . font-lock-type-face)
        ;; adding auto-generated regexp categories.
        (,proof-toplevel-regexp . font-lock-keyword-face)
        ;; proofs before types, so "by absurdity of" is not split by the type keyword "of"
        (,proof-proofs-regexp   . font-lock-builtin-face)        ;; before justifications, for "by induction on"
        (,proof-justify-regexp  . font-lock-preprocessor-face)
        (,proof-types-regexp    . font-lock-type-face)
        (,proof-terms-regexp    . font-lock-constant-face)
        (,proof-props-regexp    . font-lock-function-name-face)
        ;; note: order above matters, because once colored, that part won't change.
        ;; in general, longer words first
        ))

;;;###autoload
(define-derived-mode yup-mode fundamental-mode
  "yup-mode"
  "Major mode for editing proofs for my Proof Checker"

  ;; add comment variables
  (set (make-local-variable 'comment-start) "(* ")
  (set (make-local-variable 'comment-end) " *)")
  (set (make-local-variable 'comment-start-skip) "(\\*+[ \t]*")

  ;; set tab width and indent mode
  (setq tab-width 4)
  (setq indent-tabs-mode nil)
  (define-key yup-mode-map (kbd "TAB") 'tab-to-tab-stop)

  ;; set font-lock to multiline.
  ;; this is useful for comments, however, it's slower.
  ;; won't work fast on large files.
  (setq font-lock-multiline t)

  ;; code for syntax highlighting. sets all the font locks
  (setq font-lock-defaults '((proof-font-lock-keywords))))

;; clear memory. no longer needed
(setq proof-toplevel nil)
(setq proof-types nil)
(setq proof-terms nil)
(setq proof-props nil)
(setq proof-proofs nil)

;; add the mode to the `features' list
(provide 'yup-mode)

;; Local Variables:
;; coding: utf-8
;; End:

;;; yup-mode.el ends here
