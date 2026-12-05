;;; -*- lexical-binding: t -*-
(require 'prelude-packages)

(prelude-require-packages '(ocaml-eglot tuareg))

(require 'my-eglot)

(use-package tuareg
  :ensure t
  )

;; Prelude registers NeoCaml after package.el activates Tuareg's autoloads.
;; Give the personal mode precedence for .ml files.
(let ((association '("\\.ml\\'" . tuareg-mode)))
  (setq auto-mode-alist (cons association (delete association auto-mode-alist))))

(use-package ocaml-eglot
  :ensure t
  :after tuareg
)
(add-hook 'tuareg-mode-hook #'ocaml-eglot)
(add-hook 'ocaml-eglot-hook #'eglot-ensure)

(provide 'my-ocaml)
