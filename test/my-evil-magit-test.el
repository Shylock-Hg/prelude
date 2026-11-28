;;; my-evil-magit-test.el --- Magit Evil regressions -*- lexical-binding: t -*-
;;
;; Copyright © 2011-2025 Bozhidar Batsov
;;
;; Author: Bozhidar Batsov <bozhidar@batsov.com>
;; URL: https://github.com/bbatsov/prelude

;; This file is not part of GNU Emacs.

;;; Commentary:

;; Verify horizontal Evil movement in Magit buffers.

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
;; along with GNU Emacs.  If not, see <https://www.gnu.org/licenses/>.

;;; Code:

(require 'ert)
(require 'package)

(defconst my-evil-magit-test-root
  (file-name-directory
   (directory-file-name
    (file-name-directory (or load-file-name buffer-file-name))))
  "Prelude checkout root.")

(defvar my-evil-magit-test-package-dir
  (or (getenv "PRELUDE_ELPA_DIR")
      (expand-file-name "elpa" my-evil-magit-test-root))
  "Installed package directory used for the integration test.")

(when (file-directory-p my-evil-magit-test-package-dir)
  (setq package-user-dir my-evil-magit-test-package-dir)
  (package-initialize))

(defun my-evil-magit-test-prerequisites-p ()
  "Return non-nil when the integration-test packages are available."
  (and (locate-library "evil")
       (locate-library "evil-collection")
       (locate-library "magit")
       (locate-library "magit-diff")))

(defun my-evil-magit-test-load-config ()
  "Load the personal Magit Evil configuration with Prelude stubs."
  (setq evil-want-keybinding nil)
  (require 'evil)
  (require 'use-package)
  ;; `my-evil-magit' only needs these features to load the real evil-collection
  ;; setup without installing the rest of Prelude's package selection.
  (provide 'prelude-packages)
  (provide 'prelude-evil)
  (defalias 'prelude-require-package #'ignore)
  (load (expand-file-name "personal/my-evil-magit.el"
                          my-evil-magit-test-root)
        nil t)
  (require 'magit)
  (require 'magit-diff)
  (evil-mode 1))

(defun my-evil-magit-test-key (mode state key)
  "Return KEY's binding in MODE after entering Evil STATE."
  (with-temp-buffer
    (funcall mode)
    (evil-local-mode 1)
    (funcall state)
    (key-binding (kbd key))))

(ert-deftest my-evil-magit-horizontal-movement ()
  "Magit buffers use h/l for movement and keep help/log on H/L."
  (skip-unless (my-evil-magit-test-prerequisites-p))
  (my-evil-magit-test-load-config)
  (dolist (mode '(magit-diff-mode magit-status-mode magit-log-mode))
    (dolist (state '(evil-normal-state evil-visual-state))
      (should (eq (my-evil-magit-test-key mode state "h")
                  'evil-backward-char))
      (should (eq (my-evil-magit-test-key mode state "l")
                  'evil-forward-char))
      (should (eq (my-evil-magit-test-key mode state "H")
                  'magit-dispatch))
      (should (eq (my-evil-magit-test-key mode state "L")
                  'magit-log))
      (should (eq (my-evil-magit-test-key mode state "C-l")
                  'magit-log-refresh)))))

(provide 'my-evil-magit-test)
;;; my-evil-magit-test.el ends here
