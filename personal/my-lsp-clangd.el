;;; -*- lexical-binding: t -*-

(require 'my-eglot)

(add-to-list 'eglot-server-programs
             '((c-mode c++-mode c-ts-mode c++-ts-mode) . ("clangd")))
;; The C module already starts Prelude's configured LSP client for these modes.
(unless (featurep 'prelude-c)
  (add-hook 'c-mode-hook #'prelude-lsp-enable)
  (add-hook 'c++-mode-hook #'prelude-lsp-enable))

(provide 'my-lsp-clangd)
