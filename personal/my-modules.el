;;; -*- lexical-binding: t -*-

(require 'my-utils)

;; custom config
(require 'custom)
(require 'my-config)
(require 'my-company)

;; misc
(require 'my-org)
(require 'my-scratch)

;; layout related
(require 'my-evil-magit)
;; `my-vterm' is disabled in favour of `my-eat' (issue #10) but kept in
;; personal/my-vterm.el.  Uncomment the next line to switch back.
;; (require 'my-vterm)
(require 'my-eat)
(require 'my-nerd-icons-dired)
(require 'my-treemacs)
(require 'my-modeline)

(require 'my-git)

(require 'my-multiple-cursors)

;; program related
(require 'my-eglot)
(require 'my-lsp-clangd)
(require 'my-rust)
(require 'my-typst)
(require 'my-cmake)
(require 'my-tla)
(require 'my-ocaml)
(require 'my-github-copilot)
(require 'my-gptel)
(require 'my-web-chat)
(require 'my-agent-shell)
(require 'my-pilish)
(require 'my-gptel-agent)
(require 'my-gptel-autocomplete)

;; tools
(require 'my-forge-bot)
(require 'my-translate)
(require 'my-sudo-edit)
(require 'my-reader)
(require 'my-gnus)
(require 'my-atomic-emacs)
