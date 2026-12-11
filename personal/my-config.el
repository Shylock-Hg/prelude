;;; -*- lexical-binding: t -*-

(set-face-attribute 'default nil :font "JetBrains Mono-20")

(with-eval-after-load 'transient
  (add-hook 'transient-setup-buffer-hook (lambda ()
                                           (buffer-face-set '(:family "JetBrains Mono" :height 100))
                                           )
    )
)

;;(with-eval-after-load 'transient
  ;;(set-face-attribute 'transient-key nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-key-stay nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-key-exit nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-key-noop nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-key-stack nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-key-return nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-nonstandard-key nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-mismatched-key nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-key-recurse nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-active-infix nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-heading nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-value nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-argument nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-inactive-argument nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-delimiter nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-higher-level nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-inapt-suffix nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-inapt-argument nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-unreachable nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-enabled-suffix nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-inactive-value nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-disabled-suffix nil :font "JetBrains Mono-12")
  ;;(set-face-attribute 'transient-unreachable-key nil :font "JetBrains Mono-12")
  ;;)

;; auto run emacs server
(require 'server)
(unless (server-running-p)
  (server-start))


;; key bind emacs command
(defvar my-extended-command-key "C-,"
  "Keybinding for `execute-extended-command'.")
(global-set-key (kbd my-extended-command-key) 'execute-extended-command)
(with-eval-after-load 'flyspell
  (define-key flyspell-mode-map (kbd my-extended-command-key) nil)
  )

(with-eval-after-load 'org
  (define-key org-mode-map (kbd my-extended-command-key) 'execute-extended-command))

(with-eval-after-load 'company
  (setq company-tooltip-flip-when-above nil)
  )


(defun my-c-mode-common-defaults ()
  (setq c-default-style "gnu"
        c-basic-offset 2)
  (c-set-offset 'substatement-open 0))

(setq my-c-mode-common-hook 'my-c-mode-common-defaults)

;; this will affect all modes derived from cc-mode, like
;; java-mode, php-mode, etc
(add-hook 'c-mode-common-hook (lambda ()
                                (run-hooks 'my-c-mode-common-hook)) 100)

;; `c-ts-mode' is not derived from cc-mode, so the settings above don't
;; reach it.  Mirror them: GNU style, two spaces, and braces of
;; substatements aligned with their introducing keyword.
(defvar my-c-ts-mode-indent-rules
  `(((and (node-is "compound_statement")
          (parent-is ,(rx (or "if_statement" "else_clause" "for_statement"
                              "while_statement" "do_statement" "switch_statement"
                              "for_range_loop" "catch_clause" "try_statement"))))
     parent-bol 0)
    ;; Class, struct, union and namespace bodies.
    ((node-is "field_declaration_list") parent-bol 0)
    ((node-is "declaration_list") parent-bol 0)
    ;; `catch' belongs at the indentation of its `try'.
    ((node-is "catch_clause") parent-bol 0))
  "Extra `treesit-simple-indent-rules' for `c-ts-mode' and `c++-ts-mode'.")

(defun my-c-ts-mode-defaults ()
  "Align `c-ts-mode' indentation with `my-c-mode-common-defaults'."
  (c-ts-mode-set-style 'gnu)
  (if (boundp 'c-ts-indent-offset)
      ;; Emacs 31 renamed the variable.
      (setq-local c-ts-indent-offset 2)
    (setq-local c-ts-mode-indent-offset 2))
  (setq-local treesit-simple-indent-rules
              (mapcar (lambda (entry)
                        (cons (car entry)
                              (append my-c-ts-mode-indent-rules (cdr entry))))
                      treesit-simple-indent-rules)))

(add-hook 'c-ts-mode-hook #'my-c-ts-mode-defaults)
(add-hook 'c++-ts-mode-hook #'my-c-ts-mode-defaults)

(with-eval-after-load 'my-vendor
  (write-region emacs-version nil (expand-file-name  ".emacsversion" my-init-dir))
  )

(defun my/open-buffer-below (buffer-name)
  "Open window below with chosen buffer"
  (interactive "BBuffer name: ")
  (let ((buffer (get-buffer-create buffer-name)))
    (display-buffer
     buffer
     '((display-buffer-below-selected)
       (window-height . 0.4)
       (reusable-frames . visible)
       (inhibit-same-window . t)))))

(provide 'my-config)
