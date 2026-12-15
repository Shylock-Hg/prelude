;;; my-fcitx.el --- Use the Fcitx5 GTK input module -*- lexical-binding: t; -*-
;;
;; Copyright © 2011-2025 Bozhidar Batsov
;;
;; Author: Bozhidar Batsov <bozhidar@batsov.com>
;; URL: https://github.com/bbatsov/prelude

;; This file is not part of GNU Emacs.

;;; Commentary:

;; With fcitx5-gtk installed, use Fcitx5 through GTK on X11 and XWayland.
;; The XIM connection can stop delivering keys after a Git editor frame
;; closes.  Respect the desktop's choice of input method.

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

(when (and (boundp 'x-gtk-use-native-input)
           (member (getenv "GTK_IM_MODULE") '("fcitx" "fcitx5")))
  (setq x-gtk-use-native-input t))

(provide 'my-fcitx)
;;; my-fcitx.el ends here
