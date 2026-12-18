;;; my-config.el --- Personal editor settings -*- lexical-binding: t; -*-
;;
;; Copyright © 2011-2025 Bozhidar Batsov
;;
;; Author: Bozhidar Batsov <bozhidar@batsov.com>
;; URL: https://github.com/bbatsov/prelude

;; This file is not part of GNU Emacs.

;;; Commentary:

;; Configure exit confirmation, fonts, key bindings and editing defaults.

;;; License:

;; This program is free software; you can redistribute it and/or
;; modify it under the terms of the GNU General Public License
;; as published by the Free Software Foundation; either version 3
;; of the License, or (at your option) any later version.
;;
;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;;
;; You should have received a copy of the GNU General Public License
;; along with GNU Emacs; see the file COPYING.  If not, write to the
;; Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
;; Boston, MA 02110-1301, USA.

;;; Code:

(require 'server)

(setq confirm-kill-emacs #'yes-or-no-p)

(set-face-attribute 'default nil :font "JetBrains Mono-28")

(with-eval-after-load 'transient
  (add-hook 'transient-setup-buffer-hook (lambda ()
                                           (buffer-face-set '(:family "JetBrains Mono" :height 200))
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
  "Use GNU style with two-space indentation in CC Mode buffers."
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
  "Display BUFFER-NAME in a window below the selected window."
  (interactive "BBuffer name: ")
  (let ((buffer (get-buffer-create buffer-name)))
    (display-buffer
     buffer
     '((display-buffer-below-selected)
       (window-height . 0.4)
       (reusable-frames . visible)
       (inhibit-same-window . t)))))

(provide 'my-config)
;;; my-config.el ends here
