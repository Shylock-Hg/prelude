;;; my-tla.el --- TLA+ tree-sitter and LSP support -*- lexical-binding: t -*-

;;; Commentary:

;; Configure TLA+ support: the `tla-ts-mode' major mode backed by the
;; `tlaplus' tree-sitter grammar for syntax highlighting, and Eglot with
;; the official TLAPS language server.

;;; Code:

(require 'cl-lib)
(require 'xref)
(require 'my-eglot)
(require 'my-tree-sitter)
(require 'my-vendor)

;; `tla-ts-mode' is not available from an ELPA archive, so vendor it from
;; GitHub.  It provides tree-sitter font-lock, indentation, imenu and
;; navigation for TLA+ and PlusCal, and maps `.tla' to `tla-ts-mode'.
(defvar my-tla-ts-mode-dir (my-vendor-dest "dsociative" "tla-ts-mode"))

(my-vendor-install-git "github.com" "dsociative" "tla-ts-mode")

(add-to-list 'load-path my-tla-ts-mode-dir)
(require 'tla-ts-mode)

(my-tree-sitter-ensure-grammar 'tlaplus)

;; Install TLAPS with its language server and put `tlapm_lsp' and
;; `tlapm' on PATH.  See https://github.com/tlaplus/tlapm/tree/main/lsp
(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs
               '(tla-ts-mode . ("tlapm_lsp" "--stdio"))))

(defun my-tla--xref-backend ()
  "Use local TLA+ definitions when the server lacks definition lookup."
  (unless (and (eglot-managed-p) (eglot-server-capable :definitionProvider))
    'my-tla))

(defun my-tla--definition-nodes ()
  "Return named declarations and definitions in the current TLA+ buffer."
  (treesit-query-capture
   'tlaplus
   '((operator_definition name: (_) @name)
     (function_definition name: (_) @name)
     (module_definition name: (_) @name)
     (theorem name: (_) @name)
     (assumption name: (_) @name)
     (variable_declaration (identifier) @name)
     (constant_declaration (identifier) @name)
     (operator_declaration name: (_) @name))
   nil nil t))

(cl-defmethod xref-backend-definitions ((_backend (eql my-tla)) identifier)
  "Find definitions of IDENTIFIER in the current TLA+ buffer."
  (cl-loop for node in (my-tla--definition-nodes)
           when (equal identifier (treesit-node-text node t))
           collect (xref-make identifier
                              (xref-make-buffer-location
                               (current-buffer) (treesit-node-start node)))))

(cl-defmethod xref-backend-identifier-completion-table ((_backend (eql my-tla)))
  "Complete names from the current TLA+ buffer."
  (mapcar (lambda (node) (treesit-node-text node t))
          (my-tla--definition-nodes)))

(defun my-tla--setup-eglot ()
  "Try local definitions before asking a proof-only language server."
  (add-hook 'xref-backend-functions #'my-tla--xref-backend -50 t)
  (eglot-ensure))

(add-hook 'tla-ts-mode-hook #'my-tla--setup-eglot)

(provide 'my-tla)
;;; my-tla.el ends here
