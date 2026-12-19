;;; -*- lexical-binding: t -*-


;; Prelude restores the pre-startup threshold on `emacs-startup-hook'.
(defun prelude-set-runtime-gc-threshold ()
  "Allow 128 MiB of allocation between automatic garbage collections."
  (setq gc-cons-threshold (* 128 1024 1024)))

(if (or noninteractive after-init-time)
    (prelude-set-runtime-gc-threshold)
  (add-hook 'emacs-startup-hook #'prelude-set-runtime-gc-threshold t))

;; set mirrors
;; Prefer the local ELPA mirror when it exists (the usual setup on the
;; personal machine); otherwise use the public Tsinghua ELPA mirror so a
;; fresh checkout such as CI can still install packages.
(let ((mirror (expand-file-name "~/.elpa-mirror")))
  (if (file-directory-p mirror)
      (setq package-archives
            `(("melpa"  . ,(expand-file-name "melpa/" mirror))
              ("nongnu" . ,(expand-file-name "nongnu/" mirror))
              ("org"    . ,(expand-file-name "org/" mirror))
              ("gnu"    . ,(expand-file-name "gnu/" mirror))))
    (setq package-archives
          '(("gnu"    . "https://mirrors.tuna.tsinghua.edu.cn/elpa/gnu/")
            ("nongnu" . "https://mirrors.tuna.tsinghua.edu.cn/elpa/nongnu/")
            ("melpa"  . "https://mirrors.tuna.tsinghua.edu.cn/elpa/melpa/"))
          ;; The local mirror ships the MELPA signing key; a fresh checkout
          ;; does not, so do not reject the downloaded packages.
          package-check-signature nil)))

;;(setq package-archives '(("gnu"    . "https://mirrors.tuna.tsinghua.edu.cn/elpa/gnu/")
                         ;;("nongnu" . "https://mirrors.tuna.tsinghua.edu.cn/elpa/nongnu/")
                         ;;("melpa"  . "https://mirrors.tuna.tsinghua.edu.cn/elpa/melpa/")))
;; ustc
;;(setq package-archives '(("gnu" . "https://mirrors.ustc.edu.cn/elpa/gnu/")
                         ;;("melpa" . "https://mirrors.ustc.edu.cn/elpa/melpa/")
                         ;;("nongnu" . "https://mirrors.ustc.edu.cn/elpa/nongnu/")))
;;(setq package-archives '(("gnu"    . "https://mirrors.zju.edu.cn/elpa/gnu/")
                         ;;("nongnu" . "https://mirrors.zju.edu.cn/elpa/nongnu/")
                         ;;("melpa"  . "https://mirrors.zju.edu.cn/elpa/melpa/")))
;;(setq package-archives nil)
;; Install compile-angel after Prelude has activated the selected package directory.
(with-eval-after-load 'prelude-packages
  (use-package compile-angel
    :ensure t
    :demand t
    :config
    (setq compile-angel-verbose t)
    (push "/init.el" compile-angel-excluded-files)
    (push "/early-init.el" compile-angel-excluded-files)
    (compile-angel-on-load-mode 1)))

;; preset for evil
;; require by evil-collection
(setq evil-want-keybinding nil)
