;;; my-tla.el --- TLA+ tree-sitter and LSP support -*- lexical-binding: t -*-

;;; Commentary:

;; Configure TLA+ support: the `tla-ts-mode' major mode backed by the
;; `tlaplus' tree-sitter grammar for syntax highlighting, and Eglot with
;; the official TLAPS language server.

;;; Code:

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

(add-hook 'tla-ts-mode-hook #'eglot-ensure)

(provide 'my-tla)
;;; my-tla.el ends here
