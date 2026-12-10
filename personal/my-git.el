;;; -*- lexical-binding: t -*-

(require 'prelude-packages)
(require 'my-vendor)

;; The released `forge' package does not support Forgejo, so vendor the
;; maintained fork instead of installing upstream Forge from ELPA.  The fork
;; still provides the `forge' feature, which keeps the configuration below and
;; the rest of the Magit integration unchanged.
(defvar my-forge-dir
  (expand-file-name "lisp" (my-vendor-dest "shylock" "forge-jo")))

(my-vendor-install-git "forgejo.shylockhg.me" "shylock" "forge-jo")

;; `prelude-add-subfolders-to-load-path' already added this directory during
;; startup, so `add-to-list' would be a no-op and the ELPA version of Forge
;; (whose Forgejo backend is a stub) would win.  Move it to the front so
;; `require' loads the vendored fork instead.
(setq load-path (cons my-forge-dir (delete my-forge-dir load-path)))

;; Installing the vendored source does not give package.el a chance to
;; resolve Forge's dependencies, so install them explicitly.
(prelude-require-packages
 '(magit ghub closql emacsql cond-let llama markdown-mode yaml))

(use-package magit :ensure t)
(with-eval-after-load 'magit
  (setq magit-diff-refine-hunk 'all)
  )
(use-package forge :after magit :demand t
  :custom
  (forge-add-default-bindings t)
  :config
  ;;(add-to-list 'forge-alist '("work-wsl:9000" "work-wsl:9000/api/v4" "work-wsl:9000"
                              ;;forge-gitlab-repository))
  (add-to-list 'forge-alist '("work-wsl:7070" "work-wsl:9000/api/v4" "work-wsl:9000"
                              forge-gitlab-repository))
  ;(add-to-list 'forge-alist '("shylock-server" "shylock-server/gitlab/api/v4" "shylock-server/gitlab"
  ;                            forge-gitlab-repository))
  (add-to-list 'forge-alist '("forgejo.shylockhg.me"
                              "forgejo.shylockhg.me/api/v1"
                              "forgejo.shylockhg.me"
                              forge-forgejo-repository))
  (add-to-list 'ghub-insecure-hosts "work-wsl:9000/api/v4")
  (add-to-list 'ghub-insecure-hosts "work-wsl:9000")
  )

(provide 'my-git)
