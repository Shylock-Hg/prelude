;;; my-theme.el --- Personal theme configuration -*- lexical-binding: t; -*-
;;
;; Copyright © 2011-2025 Bozhidar Batsov
;;
;; Author: Bozhidar Batsov <bozhidar@batsov.com>
;; URL: https://github.com/bbatsov/prelude

;; This file is not part of GNU Emacs.

;;; Commentary:

;; Configure Modus before Prelude enables its theme and loads its modules.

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

;; A preload file can still choose a different theme or set this to nil.
(defvar prelude-theme 'modus-operandi-deuteranopia)

(defun prelude-modus-line-number-fonts (theme)
  "Use the text font for line numbers when enabling a Modus or Ef THEME."
  ;; A different baseline in the gutter can make numbered rows one pixel
  ;; taller and leave fragments of digits when scrolling past the last line.
  (when (memq (plist-get (get theme 'theme-properties) :family)
              '(modus-themes ef-themes))
    (dolist (face '(line-number line-number-major-tick line-number-minor-tick))
      (set-face-attribute face nil :inherit 'default))
    (set-face-attribute 'line-number-current-line nil :inherit '(bold default))))

(use-package modus-themes
  :ensure t
  :demand t
  :bind
  (("<f5>" . modus-themes-rotate)
   ("C-<f5>" . modus-themes-select)
   ("M-<f5>" . modus-themes-load-random))
  :config
  (setq modus-themes-mixed-fonts t)
  (setq modus-themes-italic-constructs t)
  (add-hook 'enable-theme-functions #'prelude-modus-line-number-fonts))

(provide 'my-theme)
;;; my-theme.el ends here
