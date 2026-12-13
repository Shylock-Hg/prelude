;;; my-lean.el --- Lean 4 editing with Eglot -*- lexical-binding: t; -*-

(require 'my-eglot)
(require 'my-vendor)
(require 'prelude-core)

(use-package dash :ensure t :defer t)

;; Upstream lean4-mode starts lsp-mode.  Load just its editing libraries
;; on first use so Eglot remains the only language client.
(defun my-lean--load-libraries ()
  (unless (and (featurep 'lean4-syntax) (featurep 'lean4-input))
    (my-vendor-install-git "github.com" "leanprover-community" "lean4-mode"
                           "32daa3e56120e6bfc88fcdfa297c4af04b3c08b0")
    (let ((load-path (cons (my-vendor-dest "leanprover-community" "lean4-mode")
                           load-path)))
      (require 'lean4-syntax)
      (require 'lean4-input))))

(defvar lean4-syntax-table)
(defvar lean4-font-lock-defaults)

(defun my-lean--find-project (dir)
  "Return the nearest Lake project containing DIR, or nil for other finders."
  (when-let* ((root (locate-dominating-file
                     dir (lambda (parent)
                           (or (file-exists-p (expand-file-name "lakefile.lean" parent))
                               (file-exists-p (expand-file-name "lakefile.toml" parent)))))))
    (cons 'transient (expand-file-name root))))

(define-derived-mode my-lean-mode prog-mode "Lean 4"
  "Edit Lean 4 files using the Lean toolchain on PATH."
  ;; Check Lake before Projectile can claim an enclosing repository.
  (add-hook 'project-find-functions #'my-lean--find-project nil t)
  (my-lean--load-libraries)
  (set-syntax-table lean4-syntax-table)
  (setq-local font-lock-defaults lean4-font-lock-defaults
              comment-start "-- "
              comment-end ""
              indent-tabs-mode nil)
  (set-input-method "Lean"))

(add-to-list 'auto-mode-alist '("\\.lean\\'" . my-lean-mode))
(add-to-list 'eglot-server-programs
             `((my-lean-mode :language-id "lean") .
               ,(eglot-alternatives '(("lake" "serve") ("lean" "--server")))))
(add-hook 'my-lean-mode-hook #'prelude-lsp-enable)

(provide 'my-lean)
;;; my-lean.el ends here
