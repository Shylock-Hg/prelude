;;; -*- lexical-binding: t -*-

(require 'prelude-packages)
(require 'prelude-evil)

;; There will be installation issue if install package by use-package
;; Maybe caused by mixing prelude and use-package installation methods
(prelude-require-package 'evil-collection)

(use-package evil-collection
  :after evil
  :ensure t
  :demand t
  :init
  ;; Use h/l for horizontal movement in Magit buffers.  Evil Collection moves
  ;; the original h/l help and log commands to H/L, keeping them available.
  (setq evil-collection-magit-want-horizontal-movement t)
  :config
  (evil-collection-init))

(provide 'my-evil-magit)
