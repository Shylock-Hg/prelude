;;; -*- lexical-binding: t -*-

;; Extra Org mode keybindings.  In Org buffers, `evil-jump-to-tag' follows
;; links at point, while `org-mark-ring-goto' jumps back through the Evil
;; jump list.  The remaps are scoped to `org-mode-map', so they do not leak
;; into other major modes.
;;
;; Do NOT remap `org-open-at-point' itself: that turns every link-following
;; key (`C-c C-o', ...) into a tag jump.

(with-eval-after-load 'org
  (with-eval-after-load 'evil
    (define-key org-mode-map [remap evil-jump-to-tag] #'org-open-at-point))
  (define-key org-mode-map [remap evil-jump-backward] #'org-mark-ring-goto))

(with-eval-after-load 'org
  (setq org-agenda-show-all-dates nil)
  )

(defun my/org-generate-index (dir)
  (interactive "DDirectory: ")
  (let ((index (expand-file-name "index.org" dir))
        (entries nil))
    (dolist (file (directory-files dir t "^[^.]"))
      (let ((name (file-name-nondirectory file)))
        (cond
         ((file-symlink-p file) nil)

         ((file-directory-p file)
          (when (my/org-generate-index file)
            (push (format "* [[file:%s/index.org][%s]]\n"
                          name name)
                  entries)))

         ((and (file-regular-p file)
               (string-suffix-p ".org" name)
               (not (equal name "index.org")))
          (push (format "* [[file:%s][%s]]\n"
                        name
                        (file-name-base name))
                entries)))))

    (when entries
      (with-temp-file index
        (insert "#+TITLE: "
                (file-name-nondirectory
                 (directory-file-name dir))
                "\n\n")
        (apply #'insert (nreverse entries)))
      t)))

(provide 'my-org)
;;; my-org.el ends here
