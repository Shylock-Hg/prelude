;;; my-lean-test.el --- Lean mode and Eglot regressions -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'use-package)

(defvar lean4-syntax-table)
(defvar lean4-font-lock-defaults)
(defvar prelude-dir default-directory)
(defvar prelude-lsp-client 'eglot)
(let ((use-package-ensure-function #'ignore))
  ;; Prelude-compiled `use-package' forms call the ensure function directly.
  (cl-letf (((symbol-function 'prelude-use-package-ensure) #'ignore))
    (require 'my-lean)))

(defun my-lean-test--eglot-root (directory)
  "Open a Lean buffer in DIRECTORY and record the root at Eglot startup."
  (with-temp-buffer
    (setq default-directory directory
          buffer-file-name (expand-file-name "Example.lean" directory))
    (let ((lean4-syntax-table (standard-syntax-table))
          (lean4-font-lock-defaults nil)
          root)
      (cl-letf (((symbol-function 'my-lean--load-libraries) #'ignore)
                ((symbol-function 'set-input-method) #'ignore)
                ((symbol-function 'executable-find) (lambda (name &rest _) name))
                ((symbol-function 'eglot-ensure)
                 (lambda () (setq root (project-root (eglot--current-project))))))
        (set-auto-mode))
      (should (eq major-mode 'my-lean-mode))
      (should root)
      root)))

(ert-deftest my-lean-file-starts-eglot-at-lake-root ()
  (dolist (marker '("lakefile.lean" "lakefile.toml"))
    (let* ((root (make-temp-file "lean-project-" t))
           (subdir (expand-file-name "Sub/" root)))
      (unwind-protect
          (progn
            (make-directory subdir)
            (write-region "" nil (expand-file-name marker root) nil 'silent)
            (should (file-equal-p root (my-lean-test--eglot-root subdir))))
        (delete-directory root t)))))

(ert-deftest my-lean-eglot-prefers-nearest-package-over-enclosing-project ()
  (let* ((repo (file-name-as-directory (make-temp-file "lean-repo-" t)))
         (default-directory repo)
         ;; Like Projectile, return the enclosing Git root before project-try-vc.
         (project-find-functions
          (cons (lambda (dir)
                  (when-let* ((root (locate-dominating-file dir ".git")))
                    (cons 'transient root)))
                project-find-functions)))
    (unwind-protect
        (progn
          (should (zerop (call-process "git" nil nil nil "init" "-q")))
          (dolist (marker '("A/lakefile.lean" "B/lakefile.toml" "A/Inner/lakefile.toml"))
            (make-directory (file-name-directory marker) t)
            (write-region "" nil marker nil 'silent))
          (dolist (case '(("A/Sub/" . "A/") ("B/Sub/" . "B/")
                          ("A/Inner/Sub/" . "A/Inner/") ("Other/" . "./")))
            (let ((subdir (expand-file-name (car case) repo))
                  (expected (expand-file-name (cdr case) repo)))
              (make-directory subdir t)
              (should (file-equal-p repo (project-root (project-current nil subdir))))
              (should (file-equal-p expected (my-lean-test--eglot-root subdir))))))
      (delete-directory repo t))))

(ert-deftest my-lean-server-prefers-lake-and-falls-back-to-lean ()
  (let ((contact (alist-get '(my-lean-mode :language-id "lean")
                            eglot-server-programs nil nil #'equal))
        (available '("lake" "lean")))
    (cl-letf (((symbol-function 'executable-find)
               (lambda (name &rest _) (and (member name available) name))))
      (should (equal (funcall contact nil) '("lake" "serve")))
      (pop available)
      (should (equal (funcall contact nil) '("lean" "--server")))
      (pop available)
      (should-error (funcall contact nil)))))

;;; my-lean-test.el ends here
