;;; -*- lexical-binding: t -*-

(require 'subr-x)

;; Defined by Evil when it is available; declared here to keep the byte
;; compiler quiet.
(defvar evil-visual-beginning)
(defvar evil-visual-end)

(defun my--selected-text ()
  "Return the text selected in the current buffer, or nil.
Prefer the active region (which covers an expanded Evil visual
selection).  When there is no active region, fall back to the last Evil
visual selection so that the command still works when it is invoked
through the `C-,' minibuffer and the region is no longer active.  An
invalid last Evil selection, such as one from another buffer or outside
the accessible part of a narrowed buffer, returns nil."
  (let* ((range
          (cond
           ((use-region-p)
            (cons (region-beginning) (region-end)))
           ((and (boundp 'evil-visual-beginning)
                 (boundp 'evil-visual-end)
                 (markerp evil-visual-beginning)
                 (markerp evil-visual-end)
                 (eq (marker-buffer evil-visual-beginning) (current-buffer))
                 (eq (marker-buffer evil-visual-end) (current-buffer)))
            (let ((beginning (marker-position evil-visual-beginning))
                  (end (marker-position evil-visual-end)))
              (when (and beginning end
                         (<= (point-min) beginning)
                         (< beginning end)
                         (<= end (point-max)))
                (cons beginning end))))))
         (beginning (car-safe range))
         (end (cdr-safe range)))
    (when (and (integerp beginning)
               (integerp end)
               (<= (point-min) beginning)
               (< beginning end)
               (<= end (point-max)))
      (buffer-substring-no-properties beginning end))))

(defun my--selected-file-directory ()
  "Return the base directory for a selected file path.
In a local Eat buffer on Linux, use the live shell process's working
directory, even without Eat shell integration.  Otherwise use
`default-directory', which Eat shell integration also updates."
  (or (when (and (derived-mode-p 'eat-mode)
                 (not (file-remote-p default-directory)))
        (let ((process (get-buffer-process (current-buffer))))
          (when (and process (process-live-p process)
                     (integerp (process-id process)))
            (let ((cwd (format "/proc/%d/cwd" (process-id process))))
              (condition-case nil
                  (when (file-directory-p cwd)
                    (file-name-as-directory (file-truename cwd)))
                (file-error nil))))))
      default-directory))

(defun my--open-selected-path (selected-text)
  "Open the file in SELECTED-TEXT and jump to its optional line number."
  (let (file line)
    (when (string-match "\\`\\(.+\\):\\([0-9]+\\)\\'" selected-text)
      (let ((line-number (string-to-number (match-string 2 selected-text))))
        (when (> line-number 0)
          (setq file (match-string 1 selected-text)
                line line-number))))
    (unless file
      (setq file selected-text))
    (setq file (expand-file-name file (my--selected-file-directory)))
    (unless (file-regular-p file)
      (user-error "Selected path is not a file: %s" file))
    (let ((buffer (find-file file)))
      (when line
        (with-current-buffer buffer
          (goto-char (point-min))
          (forward-line (1- line))))
      buffer)))

(defun my/open-file-selected ()
  "Open a selected HTTP(S) URL or file path with an optional line number.
Use the active region or the most recent Evil visual selection.
Open URLs with `browse-url'.  Resolve relative paths against the
current Eat shell directory, or `default-directory' in other buffers."
  (interactive)
  (let* ((selection (my--selected-text))
         (selected-text (and selection (string-trim selection))))
    (unless selection
      (user-error "No active region or Evil visual selection"))
    (when (string-empty-p selected-text)
      (user-error "The selected text is empty"))
    (if (let ((case-fold-search t))
          (string-match-p (rx string-start "http" (? "s") "://"
                              (not (any "/?#" blank cntrl))
                              (* (not (any blank cntrl))) string-end)
                          selected-text))
        (browse-url selected-text)
      (my--open-selected-path selected-text))))

(provide 'my-utils)
