;;; my-web-chat.el --- Forward prompts to web chats -*- lexical-binding: t -*-

;;; Commentary:

;; Use the existing browser session and paste the prompt into the chat.
;; Keep prompt contents out of URLs and browser history.

;;; Code:

(require 'browse-url)
(require 'my-utils)
(require 'subr-x)

(defun my-web-chat--forward (service url)
  "Copy a prompt and open SERVICE at URL in the external browser."
  (let* ((prompt (or (my--selected-text)
                     (read-string (format "%s prompt: " service))))
         (select-enable-clipboard t))
    (when (string-blank-p prompt)
      (user-error "The prompt is empty"))
    (kill-new (substring-no-properties prompt))
    (browse-url-default-browser url)
    (message "Paste the prompt into %s and review before sending" service)))

(defun my/chatgpt-web ()
  "Copy the region, last Evil selection or typed prompt and open ChatGPT."
  (interactive)
  (my-web-chat--forward "ChatGPT" "https://chatgpt.com/"))

(defun my/gemini-web ()
  "Copy the region, last Evil selection or typed prompt and open Gemini."
  (interactive)
  (my-web-chat--forward "Gemini" "https://gemini.google.com/app"))

(provide 'my-web-chat)
;;; my-web-chat.el ends here
