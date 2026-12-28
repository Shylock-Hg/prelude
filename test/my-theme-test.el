;;; my-theme-test.el --- Theme startup regressions -*- lexical-binding: t; -*-
;;
;; Copyright © 2011-2025 Bozhidar Batsov
;;
;; Author: Bozhidar Batsov <bozhidar@batsov.com>
;; URL: https://github.com/bbatsov/prelude

;; This file is not part of GNU Emacs.

;;; Commentary:

;; Exercise the default theme and overrides through Prelude's startup entrypoint.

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

(require 'ert)
(require 'cl-lib)
(require 'seq)

(defconst my-theme-test--repo-root
  (expand-file-name ".."
                    (file-name-directory
                     (or load-file-name buffer-file-name)))
  "Repository root for this test file.")

(defconst my-theme-test--preload-dir
  (expand-file-name "personal/preload" my-theme-test--repo-root)
  "Prelude's personal preload directory.")

(defconst my-theme-test--modus-module
  (expand-file-name "personal/my-theme-modus.el.disabled" my-theme-test--repo-root)
  "Retained Modus configuration outside the automatic preload path.")

;; Keep the unrelated preload side effects isolated from these tests.
(defvar compile-angel-excluded-files nil)
(defun compile-angel-on-load-mode (&optional _argument)
  "Stub compile-angel's global mode for isolated startup.")
(provide 'compile-angel)

(defun my-theme-test--configure ()
  "Prepare a minimal startup environment for the theme tests."
  (dolist (directory '("core" "personal" "personal/preload"))
    (add-to-list 'load-path
                 (expand-file-name directory my-theme-test--repo-root)))
  (require 'use-package)
  (setq use-package-ensure-function (lambda (&rest _) t)
        use-package-verbose nil)
  ;; Isolate package installation from the preload itself.
  (fset 'package-initialize (lambda (&rest _) nil)))

(defvar prelude-theme)
(defvar prelude-vendor-dir)

(defun my-theme-test--load-auto-startup ()
  "Run Prelude startup with unrelated packages and modules stubbed."
  (my-theme-test--configure)
  (let* ((user-emacs-directory (make-temp-file "my-theme-test-" t))
         (prelude-vendor-dir user-emacs-directory)
         (real-require (symbol-function 'require))
         (real-load (symbol-function 'load)))
    (unwind-protect
        (cl-letf (((symbol-function 'require)
                   (lambda (feature &rest args)
                     (pcase feature
                       ('prelude-packages
                        (should-not (featurep 'my-theme))
                        (should-not (featurep 'modus-themes))
                        (should-not (featurep 'ef-themes))
                        (should-not custom-enabled-themes)
                        feature)
                       ('prelude-core
                        (should (equal custom-enabled-themes
                                       (and prelude-theme (list prelude-theme))))
                        feature)
                       ((or 'prelude-mode 'prelude-editor 'prelude-global-keybindings
                            'prelude-treesit 'prelude-welcome 'prelude-doctor
                            'prelude-linux 'prelude-macos 'prelude-wsl 'prelude-windows)
                        feature)
                       (_ (apply real-require feature args)))))
                  ((symbol-function 'load)
                   (lambda (file &rest args)
                     (unless (member (file-name-nondirectory file)
                                     '("prelude-modules.el" "my-modules.el"))
                       (apply real-load file args))))
                  ;; Compiled `use-package' forms call this function directly.
                  ((symbol-function 'prelude-use-package-ensure) #'ignore)
                  ((symbol-function 'prelude-check-module-conflicts) #'ignore)
                  ((symbol-function 'prelude-eval-after-init) #'ignore))
          (load (expand-file-name "init.el" my-theme-test--repo-root)))
      (delete-directory user-emacs-directory t))))

(defun my-theme-test--modus-theme-p (theme)
  "Return non-nil when THEME belongs to the Modus collection."
  (memq theme modus-themes-items))

(defun my-theme-test--check-line-numbers ()
  "Check that line numbers use the text font with mixed fonts enabled."
  (should modus-themes-mixed-fonts)
  (dolist (face '(line-number line-number-major-tick line-number-minor-tick))
    (should (eq (face-attribute face :inherit) 'default)))
  (should (equal (face-attribute 'line-number-current-line :inherit)
                 '(bold default))))

(ert-deftest my-theme-test-startup-enables-modus-operandi-deuteranopia ()
  (my-theme-test--load-auto-startup)
  (should (featurep 'my-theme))
  (should-not (directory-files-recursively my-theme-test--preload-dir
                                           "^my-theme-.*\\.el\\'"))
  (should (file-exists-p my-theme-test--modus-module))
  (should (equal custom-enabled-themes '(modus-operandi-deuteranopia)))
  (my-theme-test--check-line-numbers)
  (should (featurep 'modus-themes))
  (should-not (featurep 'ef-themes))
  (should modus-themes-italic-constructs)
  (should (eq (key-binding (kbd "<f5>")) 'modus-themes-rotate))
  (should (eq (key-binding (kbd "C-<f5>")) 'modus-themes-select))
  (should (eq (key-binding (kbd "M-<f5>")) 'modus-themes-load-random))
  ;; Batch frames report monochrome. Match color face specs while checking
  ;; that a face declared after startup receives the active theme's settings.
  (should-not (facep 'company-tooltip))
  (let ((display-type (frame-parameter nil 'display-type)))
    (unwind-protect
        (cl-letf (((symbol-function 'display-color-cells) (lambda (&rest _) 256))
                  ;; Keep the simulated color display when switching themes.
                  ((symbol-function 'frame-set-background-mode) #'ignore))
          (set-frame-parameter nil 'display-type 'color)
          (defface company-tooltip '((t :inherit default))
            "Stand-in for Company's late face declaration.")
          (should (eq (face-attribute 'company-tooltip :inherit)
                      'modus-themes-fixed-pitch))
          (modus-themes-load-theme 'modus-vivendi-deuteranopia)
          (my-theme-test--check-line-numbers)
          (should (face-foreground 'line-number))
          (should (face-foreground 'line-number-current-line)))
      (set-frame-parameter nil 'display-type display-type)))
  ;; <f5> rotates through the Modus collection.
  (let (loaded)
    (cl-letf (((symbol-function 'modus-themes-load-theme)
               (lambda (theme &optional _hook) (setq loaded theme))))
      (call-interactively (key-binding (kbd "<f5>")))
      (should (my-theme-test--modus-theme-p loaded))))
  ;; C-<f5> prompts with the Modus collection.
  (let (loaded prompted)
    (cl-letf (((symbol-function 'modus-themes-select-prompt)
               (lambda (&rest _)
                 (setq prompted (modus-themes-get-themes))
                 'modus-vivendi))
              ((symbol-function 'modus-themes-load-theme)
               (lambda (theme &optional _hook) (setq loaded theme))))
      (call-interactively (key-binding (kbd "C-<f5>")))
      (should (eq loaded 'modus-vivendi))
      (should (memq 'modus-vivendi prompted))
      (should (memq 'modus-operandi-deuteranopia prompted))
      (should (seq-every-p #'my-theme-test--modus-theme-p prompted))))
  ;; M-<f5> chooses at random from the Modus collection.
  (let (loaded)
    (cl-letf (((symbol-function 'modus-themes-load-theme)
               (lambda (theme &optional _hook) (setq loaded theme)))
              ((symbol-function 'random) (lambda (_limit) 0)))
      (call-interactively (key-binding (kbd "M-<f5>")))
      (should (my-theme-test--modus-theme-p loaded)))))

(ert-deftest my-theme-test-startup-honors-nil-theme-override ()
  (let ((prelude-theme nil))
    (my-theme-test--load-auto-startup)
    (should (featurep 'my-theme))
    (should-not custom-enabled-themes)))

(ert-deftest my-theme-test-startup-honors-named-theme-override ()
  (let ((prelude-theme 'modus-vivendi))
    (my-theme-test--load-auto-startup)
    (should (featurep 'my-theme))
    (should (equal custom-enabled-themes '(modus-vivendi)))))

(ert-deftest my-theme-test-startup-honors-installed-ef-theme-override ()
  ;; An installed Ef package adds its directory through its autoloads.
  (let ((custom-theme-load-path (cons (file-name-directory (locate-library "ef-themes"))
                                      custom-theme-load-path))
        (prelude-theme 'ef-melissa-light))
    (my-theme-test--load-auto-startup)
    (should (equal custom-enabled-themes '(ef-melissa-light)))
    (my-theme-test--check-line-numbers)))

(provide 'my-theme-test)
;;; my-theme-test.el ends here
