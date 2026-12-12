;;; my-web-chat-test.el --- Tests for web chat commands -*- lexical-binding: t -*-

(require 'ert)
(require 'cl-lib)
(require 'my-web-chat)

(defvar evil-visual-beginning nil)
(defvar evil-visual-end nil)

(ert-deftest my-web-chat-copies-region-before-opening-chatgpt ()
  (with-temp-buffer
    (let ((transient-mark-mode t)
          (kill-ring nil)
          (kill-ring-yank-pointer nil)
          (interprogram-paste-function nil)
          (interprogram-cut-function nil)
          (prompt "中文 & ?\n  #example")
          opened)
      (insert "skip ")
      (push-mark (point) t t)
      (insert (propertize prompt 'face 'bold))
      (cl-letf (((symbol-function 'browse-url-default-browser)
                 (lambda (url)
                   (should (equal-including-properties (car kill-ring) prompt))
                   (setq opened url))))
        (call-interactively #'my/chatgpt-web)
        (should (equal opened "https://chatgpt.com/"))
        (should (equal (buffer-string) (concat "skip " prompt)))))))

(ert-deftest my-web-chat-gemini-uses-last-visual-selection ()
  (with-temp-buffer
    (insert "a prompt!")
    (let ((evil-visual-beginning (copy-marker 3))
          (evil-visual-end (copy-marker 9))
          copied opened)
      (cl-letf (((symbol-function 'kill-new) (lambda (text) (setq copied text)))
                ((symbol-function 'browse-url-default-browser)
                 (lambda (url) (setq opened url))))
        (call-interactively #'my/gemini-web)
        (should (equal copied "prompt"))
        (should (equal opened "https://gemini.google.com/app"))))))

(ert-deftest my-web-chat-reads-prompt-and-rejects-blank-input ()
  (with-temp-buffer
    (let ((input " \t\n") copied opened)
      (cl-letf (((symbol-function 'read-string) (lambda (_) input))
                ((symbol-function 'kill-new) (lambda (text) (setq copied text)))
                ((symbol-function 'browse-url-default-browser)
                 (lambda (url) (setq opened url))))
        (should-error (my/gemini-web) :type 'user-error)
        (should-not copied)
        (should-not opened)
        (setq input "Question?")
        (my/gemini-web)
        (should (equal copied input))
        (should opened)))))

;;; my-web-chat-test.el ends here
