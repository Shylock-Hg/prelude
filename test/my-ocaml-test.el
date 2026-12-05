;;; my-ocaml-test.el --- Personal OCaml mode selection test -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'package)

(defvar prelude-dir)
(defvar prelude-override-package-user-dir)
(defvar prelude-packages)

(ert-deftest my-ocaml-selects-tuareg-after-package-activation ()
  (let* ((prelude-dir (make-temp-file "prelude-ocaml-test-" t))
         (package-user-dir (expand-file-name "elpa" prelude-dir))
         (prelude-override-package-user-dir t)
         (prelude-packages nil)
         (package-directory-list nil)
         (package-activated-list nil)
         (package--initialized nil)
         (auto-mode-alist nil)
         (setup-called nil))
    (unwind-protect
        (progn
          ;; Use package.el to activate the same associations as Tuareg.
          (dolist (name '("tuareg" "ocaml-eglot"))
            (let ((directory (expand-file-name (concat name "-1.0") package-user-dir)))
              (make-directory directory t)
              (with-temp-file (expand-file-name (concat name "-pkg.el") directory)
                (prin1 `(define-package ,name "1.0" "Test fixture" nil) (current-buffer)))
              (with-temp-file (expand-file-name (concat name "-autoloads.el") directory)
                (insert ";;; -*- lexical-binding: t; -*-\n"
                        "(add-to-list 'load-path (file-name-directory load-file-name))\n")
                (when (equal name "tuareg")
                  (prin1 '(add-to-list 'auto-mode-alist '("\\.ml[p]?\\'" . tuareg-mode)) (current-buffer))
                  (terpri (current-buffer))
                  (prin1 '(autoload 'tuareg-mode "tuareg") (current-buffer))))
              (with-temp-file (expand-file-name (concat name ".el") directory)
                (insert ";;; -*- lexical-binding: t; -*-\n")
                (when (equal name "tuareg")
                  (insert "(define-derived-mode tuareg-mode prog-mode \"Tuareg\")\n"))
                (prin1 `(provide ',(intern name)) (current-buffer)))))
          (package-initialize)
          (should (autoloadp (symbol-function 'tuareg-mode)))
          (should-not (package-installed-p 'neocaml))
          (require 'prelude-packages)
          (cl-letf (((symbol-function 'prelude-package-install)
                     (lambda (package) (ert-fail (list 'unexpected-package-install package))))
                    ((symbol-function 'ocaml-eglot) (lambda () (setq setup-called t))))
            (require 'my-ocaml)
            (with-temp-buffer
              (setq buffer-file-name (expand-file-name "main.ml" prelude-dir))
              (set-auto-mode)
              (should (eq major-mode 'tuareg-mode))
              (should setup-called))))
      (delete-directory prelude-dir t))))

;;; my-ocaml-test.el ends here
