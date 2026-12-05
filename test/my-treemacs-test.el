;;; my-treemacs-test.el --- Treemacs window layout regression -*- lexical-binding: t; -*-

;;; Commentary:
;; Verify the sidebar stays full-height when bottom popups appear.

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'package)
(require 'use-package)

(defvar my-eat-user-terminfo-directory nil)

(setq package-user-dir
      (or (getenv "PRELUDE_ELPA_DIR")
          (expand-file-name "../elpa" (file-name-directory load-file-name))))
(package-initialize)

(defun my-treemacs-test--assert-popup-beside-sidebar (popup sidebar sidebar-buffer)
  "Check POPUP sits beside a full-height SIDEBAR showing SIDEBAR-BUFFER."
  (should (window-live-p sidebar))
  (should (window-live-p popup))
  (let ((sidebar-edges (window-edges sidebar))
        (root-edges (window-edges (frame-root-window (window-frame sidebar)))))
    (should (>= (car (window-edges popup)) (nth 2 sidebar-edges)))
    (should (= (nth 1 sidebar-edges) (nth 1 root-edges)))
    (should (= (nth 3 sidebar-edges) (nth 3 root-edges))))
  (should (eq (window-buffer sidebar) sidebar-buffer))
  (should (eq (window-parameter sidebar 'window-side) 'left))
  (should (window-dedicated-p sidebar)))

(ert-deftest my-treemacs-keeps-sidebar-beside-bottom-popups ()
  "Eat, the Process List, and Transient use the area beside the sidebar."
  (skip-unless (and (locate-library "treemacs")
                    (locate-library "treemacs-nerd-icons")
                    (locate-library "eat")))
  (let ((user-emacs-directory (make-temp-file "prelude-treemacs-test-" t))
        (my-eat-user-terminfo-directory nil)
        (use-package-ensure-function #'ignore)
        (terminal-name "*Treemacs test Eat*"))
    (unwind-protect
        (save-window-excursion
          (provide 'prelude-packages)
          (cl-letf (((symbol-function 'prelude-require-package) #'ignore)
                    ((symbol-function 'prelude-require-packages) #'ignore)
                    ((symbol-function 'prelude-use-package-ensure) #'ignore))
            (require 'my-treemacs)
            (require 'my-eat))
          (require 'transient)
          (treemacs-do-add-project-to-workspace default-directory "Prelude")
          (treemacs-start-on-boot)
          (let* ((tree (treemacs-get-local-window))
                 (tree-buffer (window-buffer tree))
                 (eat-buffer-name terminal-name))
            (cl-letf (((symbol-function 'my-eat--shell) (lambda () "cat")))
              (my/eat-toggle))
            (should (derived-mode-p 'eat-mode))
            (should (process-live-p (get-buffer-process (current-buffer))))
            (my-treemacs-test--assert-popup-beside-sidebar
             (selected-window) tree tree-buffer)
            (my/eat-toggle)
            (should-not (get-buffer-window terminal-name))
            (dolist (process-list '(t nil))
              (with-temp-buffer
                (rename-buffer (if process-list "*Process List*" " *transient*"))
                (let ((popup (display-buffer (current-buffer)
                                             (unless process-list
                                               transient-display-buffer-action))))
                  (my-treemacs-test--assert-popup-beside-sidebar popup tree tree-buffer)
                  (should (eq (window-parameter popup 'window-side)
                              (when process-list 'bottom)))
                  (quit-window nil popup))))
            (should (eq (window-parameter tree 'window-side) 'left))
            (should (window-dedicated-p tree))))
      (when-let* ((terminal (get-buffer terminal-name)))
        (let ((kill-buffer-query-functions nil))
          (kill-buffer terminal)))
      (delete-directory user-emacs-directory t))))

;;; my-treemacs-test.el ends here
