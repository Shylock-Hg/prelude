;;; -*- lexical-binding: t; -*-

;; Focused tests for the Eat terminal configuration in personal/my-eat.el.

(require 'ert)
(require 'seq)
(require 'evil)
(require 'eat)
(require 'my-eat)

;; NonGNU ELPA's Eat 0.9.4 predates this variable.  Bind it dynamically
;; so `my-eat--shell' sees the shell selected by each test.
(defvar eat-shell)

;; Keep the real Evil state machine and its pre/post command hooks active.
(evil-mode 1)

(defvar my-eat-test-shadow-mode-map (make-sparse-keymap))
(define-minor-mode my-eat-test-shadow-mode
  "Minor mode used to test normal-state binding precedence."
  :keymap my-eat-test-shadow-mode-map)

(defconst my-eat-test--timeout 5.0
  "Seconds to wait for a terminal process to produce output.")

(defconst my-eat-test--bash-prompt
  (if (zerop (user-uid)) "# " "$ ")
  "Default Bash prompt suffix for the user running the tests.")

(defun my-eat-test--wait-for-text (buffer process text)
  "Wait up to `my-eat-test--timeout' for TEXT in BUFFER."
  (let ((deadline (+ (float-time) my-eat-test--timeout))
        found)
    (while (and (not found) (< (float-time) deadline))
      (with-current-buffer buffer
        (save-excursion
          (goto-char (point-min))
          (setq found (string-match-p
                       (regexp-quote text)
                       (let ((inhibit-read-only t))
                         (eat-term-filter-string (buffer-string)))))))
      (unless found
        (accept-process-output process 0.05)))
    found))

(defun my-eat-test--kill-terminal (name)
  "Kill the terminal buffer NAME and its process, if any."
  (let ((buffer (get-buffer name)))
    (when (buffer-live-p buffer)
      (let ((process (get-buffer-process buffer)))
        (when (process-live-p process)
          (delete-process process)))
      (kill-buffer buffer))))

(ert-deftest my-eat-provides-terminal-commands ()
  "The configuration exposes its terminal commands."
  (dolist (command '(my/eat-toggle my/eat-new my/eat-next my/eat-prev))
    (should (commandp command))))

(ert-deftest my-eat-disables-line-numbers-locally ()
  "Keep the full terminal width while ordinary buffers retain line numbers."
  (let ((was-enabled global-display-line-numbers-mode))
    (unwind-protect
        (progn
          (global-display-line-numbers-mode 1)
          (with-temp-buffer
            (eat-mode)
            (should-not display-line-numbers-mode)
            (should-not display-line-numbers))
          (with-temp-buffer
            (text-mode)
            (should display-line-numbers-mode)
            (should display-line-numbers)))
      (unless was-enabled
        (global-display-line-numbers-mode -1)))))

(defun my-eat-test--cancel-extended-command (output)
  "Check the PTY size with live OUTPUT while the command menu is open."
  (let* ((buffer (current-buffer))
         (process (get-buffer-process buffer))
         (size (eat-term-size eat-terminal))
         (expected (format "%s %d %d" output (cdr size) (car size)))
         received)
    (minibuffer-with-setup-hook
        (lambda ()
          ;; Simulate Vertico and the redisplay pass omitted in batch.
          (window-resize (active-minibuffer-window) 5)
          (window--adjust-process-windows)
          (with-current-buffer buffer
            (should (equal (eat-term-size eat-terminal) size))
            (eat-term-send-string eat-terminal (concat output "\r"))
            (setq received (my-eat-test--wait-for-text buffer process expected)))
          (keyboard-quit))
      (condition-case nil
          (execute-kbd-macro (kbd my-extended-command-key))
        (quit nil)))
    (should received)
    (window--adjust-process-windows)
    (should (equal (eat-term-size eat-terminal)
                   (window-adjust-process-window-size-smallest
                    process (get-buffer-window-list buffer))))))

(ert-deftest my-eat-extended-command-preserves-scrollback-and-cursor ()
  "Cancelling the command menu preserves scrollback and cursor tracking."
  (save-window-excursion
    (delete-other-windows)
    (let ((buffer (generate-new-buffer "*my-eat-resize-test*")))
      (unwind-protect
          (progn
            (switch-to-buffer buffer)
            (eat-mode)
            ;; Report the actual PTY dimensions with each new line of output.
            (eat-exec buffer "resize-test" "sh" nil
                      '("-c" "stty -echo
i=0
while [ $i -lt 100 ]; do echo history; i=$((i+1)); done
echo ready
while read line; do echo $line $(stty size); done"))
            (should (my-eat-test--wait-for-text
                     buffer (get-buffer-process buffer) "ready"))
            (evil-normal-state)
            (goto-char (point-min))
            (forward-line 3)
            (let ((reading (point)))
              (my-eat-test--cancel-extended-command "reading")
              (should (= (point) reading)))
            (goto-char (eat-term-display-cursor eat-terminal))
            (my-eat-test--cancel-extended-command "following")
            (should (= (point) (eat-term-display-cursor eat-terminal)))
            (let ((height (cdr (eat-term-size eat-terminal))))
              (split-window-below)
              (window--adjust-process-windows)
              (should (< (cdr (eat-term-size eat-terminal)) height))))
        (my-eat-test--kill-terminal (buffer-name buffer))))))

(ert-deftest my-eat-clear-erases-scrollback ()
  "The private terminfo makes ncurses `clear' emit CSI 3 J."
  (should (equal my-eat-terminfo-directory
                 (expand-file-name ".cache/eat-terminfo/"
                                   user-emacs-directory)))
  (skip-unless (and (executable-find "tic")
                    (executable-find "infocmp")
                    (executable-find "clear")))
  (let ((directory (make-temp-file "my-eat-terminfo-" t))
        (original eat-term-terminfo-directory)
        (global-terminfo (getenv "TERMINFO")))
    (unwind-protect
        (let ((my-eat-terminfo-directory directory))
          (my-eat--configure-terminfo)
          (should (equal eat-term-terminfo-directory directory))
          (should (equal (getenv "TERMINFO") global-terminfo))
          (dolist (term '("eat-mono" "eat-color"
                          "eat-256color" "eat-truecolor"))
            (let ((process-environment
                   (cons (concat "TERMINFO=" directory)
                         (cons (concat "TERM=" term) process-environment))))
              (with-temp-buffer
                (should (= 0 (call-process "infocmp" nil t nil "-x" "-1")))
                (goto-char (point-min))
                (should (search-forward "E3=\\E[3J," nil t)))
              (with-temp-buffer
                (should (= 0 (call-process "clear" nil t)))
                (should (string-match-p (regexp-quote "\e[2J\e[3J")
                                        (buffer-string))))))
          (let ((compiled (expand-file-name "e/eat-truecolor" directory)))
            (delete-file compiled)
            (my-eat--configure-terminfo)
            (should (file-exists-p compiled))))
      (setq eat-term-terminfo-directory original)
      (delete-directory directory t))))

(ert-deftest my-eat-terminfo-is-visible-outside-eat ()
  "External processes can find Eat terminfo through the user database."
  (skip-unless (and (executable-find "tic") (executable-find "infocmp")))
  (let* ((directory (make-temp-file "my-eat-user-terminfo-" t))
         (default-directory (file-name-as-directory
                             (expand-file-name default-directory)))
         (my-eat-terminfo-directory (expand-file-name "cache/" directory))
         (my-eat-user-terminfo-directory
          (expand-file-name ".terminfo/" directory))
         (existing (expand-file-name "e/eat-color"
                                    my-eat-user-terminfo-directory))
         (linked (expand-file-name "e/eat-truecolor"
                                  my-eat-user-terminfo-directory))
         (original eat-term-terminfo-directory)
         (process-environment (copy-sequence process-environment)))
    (unwind-protect
        (progn
          (setenv "HOME" directory)
          (setenv "TERMINFO" nil)
          (setenv "TERMINFO_DIRS" nil)
          (make-directory (file-name-directory existing) t)
          (with-temp-file existing (insert "existing entry"))
          (my-eat--configure-terminfo)
          (should (equal (file-symlink-p linked)
                         (expand-file-name "e/eat-truecolor"
                                           my-eat-terminfo-directory)))
          ;; A deleted link is restored even when the private compilation is
          ;; already current, for example after upgrading from an older
          ;; configuration that did not populate the user database.
          (delete-file linked)
          (my-eat--configure-terminfo)
          (should (equal (file-symlink-p linked)
                         (expand-file-name "e/eat-truecolor"
                                           my-eat-terminfo-directory)))
          (should (equal 0 (call-process "infocmp" nil nil nil "eat-truecolor")))
          (with-temp-buffer
            (insert-file-contents existing)
            (should (equal (buffer-string) "existing entry"))))
      (setq eat-term-terminfo-directory original)
      (delete-directory directory t))))

(ert-deftest my-eat-reserves-the-toggle-key ()
  "The toggle key is not swallowed by Eat and is bound to the toggle."
  (should (member (vconcat (kbd my-eat-toggle-key))
                  eat-semi-char-non-bound-keys))
  (should (eq (lookup-key eat-mode-map (kbd my-eat-toggle-key))
              #'my/eat-toggle)))

(ert-deftest my-eat-binds-evil-keys ()
  "The toggle and session keys are bound in Evil's normal/insert states."
  (should (eq (lookup-key evil-normal-state-map (kbd my-eat-toggle-key))
              #'my/eat-toggle))
  (with-temp-buffer
    (fundamental-mode)
    (evil-normal-state)
    (should (eq (key-binding (kbd my-eat-toggle-key)) #'my/eat-toggle))
    (evil-insert-state)
    (should-not (eq (key-binding (kbd my-eat-toggle-key)) #'my/eat-toggle)))
  (with-temp-buffer
    (eat-mode)
    (let ((normal (evil-get-auxiliary-keymap eat-mode-map 'normal t t))
          (insert (evil-get-auxiliary-keymap eat-mode-map 'insert t t)))
      (should (eq (lookup-key normal (kbd ",c")) #'my/eat-new))
      (should (eq (lookup-key normal (kbd ",n")) #'my/eat-next))
      (should (eq (lookup-key normal (kbd ",p")) #'my/eat-prev))
      (should (eq (lookup-key insert (kbd my-eat-toggle-key))
                  #'my/eat-toggle)))))

(ert-deftest my-eat-evil-escape-preserves-terminal-whitespace ()
  "Escape must leave protected terminal output intact and restore Normal keys."
  (dolist (mode '(semi-char char))
    (with-temp-buffer
      (eat-mode)
      (setq buffer-read-only nil
            eat--semi-char-mode (eq mode 'semi-char)
            eat--char-mode (eq mode 'char))
      (evil-local-mode 1)
      (insert (propertize "  " 'read-only t 'field 'eat-terminal))
      (should (evil-insert-state-p))
      ;; Escape before the post-command hook clears Evil's cleanup flag.
      (should evil-maybe-remove-spaces)
      (call-interactively (key-binding [escape]))
      (should (evil-normal-state-p))
      (should (eq (key-binding "j") #'evil-next-line))
      (should (equal (buffer-string) "  "))
      (should (get-text-property (point-min) 'read-only)))))

(ert-deftest my-eat-evil-escape-preserves-line-mode-scrollback ()
  "Appending then escaping on protected scrollback must restore Normal state."
  (save-window-excursion
    (with-temp-buffer
      (switch-to-buffer (current-buffer))
      (eat-mode)
      (setq eat-terminal (eat-term-make (current-buffer) (point)))
      (eat-line-mode)
      (evil-normal-state)
      (setq eat--pending-output-chunks '("  \r\n> "))
      (eat--process-output-queue (current-buffer))
      (goto-char (point-min))
      (should (get-text-property (point) 'read-only))
      (execute-kbd-macro (kbd "a <escape>"))
      (should (evil-normal-state-p))
      (should (eq (key-binding "j") #'evil-next-line))
      (should (equal (buffer-string) "  \n> ")))))

(ert-deftest my-eat-evil-escape-preserves-spaces-after-window-switch ()
  "Visiting an Eat window must not lose spaces typed in another buffer."
  (save-window-excursion
    (delete-other-windows)
    (with-temp-buffer
      (eat-mode)
      (evil-normal-state)
      (set-window-buffer (split-window-below) (current-buffer))
      (with-temp-buffer
        (switch-to-buffer (current-buffer))
        (evil-normal-state)
        ;; Run the real post-command hooks in both windows.
        (execute-kbd-macro (kbd "a C-x o C-x o SPC SPC <escape>"))
        (should (evil-normal-state-p))
        (should (equal (buffer-string) "  "))))))

(ert-deftest my-eat-evil-escape-cleans-editable-whitespace ()
  "Keep Evil's whitespace cleanup in ordinary buffers and Eat line mode."
  (dolist (line-mode '(nil t))
    (with-temp-buffer
      (when line-mode
        (eat-mode)
        (setq eat-terminal (eat-term-make (current-buffer) (point)))
        (eat-line-mode))
      (evil-local-mode 1)
      (evil-insert-state)
      (insert "  ")
      (call-interactively (key-binding [escape]))
      (should (evil-normal-state-p))
      (should (zerop (buffer-size))))))

(ert-deftest my-eat-overrides-a-minor-mode-normal-binding ()
  "The toggle wins over a minor mode's Evil normal-state binding."
  (evil-define-key 'normal my-eat-test-shadow-mode-map
    (kbd my-eat-toggle-key) #'pop-tag-mark)
  (with-temp-buffer
    (fundamental-mode)
    (my-eat-test-shadow-mode 1)
    (evil-normal-state)
    (evil-normalize-keymaps)
    (should (eq (key-binding (kbd my-eat-toggle-key)) #'pop-tag-mark))
    (my-eat--bind-normal-toggle my-eat-test-shadow-mode-map)
    (should (eq (key-binding (kbd my-eat-toggle-key)) #'my/eat-toggle))))

(ert-deftest my-eat-toggle-starts-and-hides-a-terminal ()
  "`my/eat-toggle' shows a live terminal, then hides its window."
  (let ((eat-buffer-name "*my-eat-toggle-test*"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (should (derived-mode-p 'eat-mode))
          (should (get-buffer-window eat-buffer-name))
          (should (process-live-p (get-buffer-process eat-buffer-name)))
          (my/eat-toggle)
          (should-not (get-buffer-window eat-buffer-name))
          (should (buffer-live-p (get-buffer eat-buffer-name))))
      (my-eat-test--kill-terminal eat-buffer-name))))

(defun my-eat-test--pi-message (&rest args)
  "Send ARGS using the Pi extension's Eat message protocol."
  (let ((inhibit-read-only t))
    (eat-term-process-output
     eat-terminal
     (concat "\e]51;e;M;"
             (mapconcat (lambda (field)
                          (base64-encode-string
                           (encode-coding-string field 'utf-8) t))
                        (cons "prelude-pi-title" args) ";")
             "\e\\"))))

(ert-deftest my-eat-pi-title-replaces-only-the-receiving-terminal-suffix ()
  "Only Pi messages change the buffer name, never ordinary terminal titles."
  (with-temp-buffer
    (eat-mode)
    (rename-buffer "*my-eat-pi*<2>")
    (eat-exec (current-buffer) (buffer-name) "cat" nil nil)
    (unwind-protect
        (let ((inhibit-read-only t))
          (my-eat-test--pi-message "  Fix\n scrollback; 中文  ")
          (should (equal (buffer-name) "*my-eat-pi*<2>: Fix scrollback; 中文"))
          (my-eat-test--pi-message "Next topic")
          (eat-term-process-output eat-terminal "\e]0;Other title\a")
          (my-eat-test--pi-message " \t")
          (my-eat-test--pi-message "bad" "extra")
          (should (equal (buffer-name) "*my-eat-pi*<2>: Next topic"))
          (my-eat-test--pi-message)
          (should (equal (buffer-name) "*my-eat-pi*<2>"))
          (my-eat-test--pi-message (make-string 200 ?x))
          (should (equal (buffer-name) (concat "*my-eat-pi*<2>: " (make-string 60 ?x))))
          (eat-term-process-output eat-terminal "\e]51;e;B\e\\")
          (should (equal (buffer-name) "*my-eat-pi*<2>")))
      (delete-process (get-buffer-process (current-buffer))))))

(ert-deftest my-eat-pi-title-preserves-terminal-identity ()
  "Toggle finds the same process and new terminals skip occupied base names."
  (let ((eat-buffer-name "*my-eat-pi-toggle*") (eat-shell "cat"))
    (unwind-protect
        (save-window-excursion
          (my/eat-toggle)
          (let ((first (current-buffer)) (process (get-buffer-process (current-buffer))))
            (my-eat-test--pi-message "First")
            (my/eat-toggle)
            (should-not (get-buffer-window first))
            (my/eat-toggle)
            (should (eq (current-buffer) first))
            (should (eq (get-buffer-process first) process))
            (my/eat-new)
            (should (equal (buffer-name) "*my-eat-pi-toggle*<2>"))
            (my-eat-test--pi-message "Second")
            (my/eat-new)
            (should (equal (buffer-name) "*my-eat-pi-toggle*<3>"))
            (my/eat-prev)
            (should (equal (buffer-name) "*my-eat-pi-toggle*<2>: Second"))
            (should (equal (buffer-name first) "*my-eat-pi-toggle*: First"))))
      (dolist (buffer (my-eat--buffers))
        (when (string-prefix-p eat-buffer-name (buffer-name buffer))
          (my-eat-test--kill-terminal buffer))))))

(ert-deftest my-eat-new-creates-an-independent-session ()
  "`my/eat-new' starts a second terminal next to the default one."
  (let ((eat-buffer-name "*my-eat-new-test*"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let ((first (get-buffer eat-buffer-name))
                (count (length (my-eat--buffers))))
            (my/eat-new)
            (should (derived-mode-p 'eat-mode))
            (should-not (eq (current-buffer) first))
            (should (= (length (my-eat--buffers)) (1+ count)))
            (should (process-live-p (get-buffer-process (current-buffer))))))
      (dolist (buffer (my-eat--buffers))
        (when (string-prefix-p eat-buffer-name (buffer-name buffer))
          (my-eat-test--kill-terminal (buffer-name buffer)))))))

(ert-deftest my-eat-new-without-default-shell-function ()
  "`my/eat-new' works with Eat releases lacking the default shell variable.
The NonGNU ELPA 0.9.4 package does not define
`eat-default-shell-function'."
  (let ((eat-buffer-name "*my-eat-no-default-shell-test*")
        (had-default (boundp 'eat-default-shell-function))
        (value (and (boundp 'eat-default-shell-function)
                    (symbol-value 'eat-default-shell-function)))
        buffer)
    (unwind-protect
        (progn
          (when had-default
            (makunbound 'eat-default-shell-function))
          (my/eat-new)
          (setq buffer (current-buffer))
          (should (derived-mode-p 'eat-mode))
          (should (process-live-p (get-buffer-process buffer))))
      (when had-default
        (set 'eat-default-shell-function value))
      (when (buffer-live-p buffer)
        (let ((process (get-buffer-process buffer)))
          (when (process-live-p process)
            (delete-process process)))
        (kill-buffer buffer)))))

(ert-deftest my-eat-next-and-prev-cycle-sessions ()
  "`my/eat-next' and `my/eat-prev' cycle through the live sessions."
  (let ((eat-buffer-name "*my-eat-cycle-test*"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (my/eat-new)
          (let* ((buffers (my-eat--buffers))
                 (first (car buffers))
                 (last (car (last buffers))))
            (pop-to-buffer first)
            (my/eat-next)
            (should-not (eq (current-buffer) first))
            (my/eat-prev)
            (should (eq (current-buffer) first))
            (my/eat-prev)
            (should (eq (current-buffer) last))))
      (dolist (buffer (my-eat--buffers))
        (when (string-prefix-p eat-buffer-name (buffer-name buffer))
          (my-eat-test--kill-terminal (buffer-name buffer)))))))

(ert-deftest my-eat-cycle-errors-without-a-terminal ()
  "Cycling without a running terminal signals a user error."
  (should-error (my/eat-next) :type 'user-error)
  (should-error (my/eat-prev) :type 'user-error))

(ert-deftest my-eat-runs-a-shell-command ()
  "A terminal started through the configuration really runs a shell."
  (let ((eat-buffer-name "*my-eat-shell-test*"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let ((buffer (get-buffer eat-buffer-name)))
            (with-current-buffer buffer
              (goto-char (point-max))
              (eat-term-send-string eat-terminal "printf 'MYEAT_HELLO\n'")
              (eat-term-send-string eat-terminal "\r"))
            (should (my-eat-test--wait-for-text
                     buffer (get-buffer-process buffer) "MYEAT_HELLO"))))
      (my-eat-test--kill-terminal eat-buffer-name))))


(defun my-eat-test--wait-for-integration (process)
  "Wait for automatically enabled shell integration from PROCESS."
  (let ((deadline (+ (float-time) my-eat-test--timeout)))
    (while (and (not (and (markerp my-eat--input-start)
                         (marker-position my-eat--input-start)))
                (< (float-time) deadline))
      (accept-process-output process 0.01)))
  (should (and (markerp my-eat--input-start)
               (marker-position my-eat--input-start))))

(ert-deftest my-eat-evil-edits-the-shell-input ()
  "Evil insertion and deletion change the command executed by a real shell."
  (skip-unless (executable-find "bash"))
  (let ((eat-buffer-name "*my-eat-edit-test*")
        (eat-shell "bash --noprofile --norc -i"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let* ((buffer (current-buffer))
                 (process (get-buffer-process buffer)))
            (unless (my-eat-test--wait-for-text buffer process my-eat-test--bash-prompt)
              (ert-fail (buffer-string)))
            (my-eat-test--wait-for-integration process)
            (eat-term-send-string eat-terminal "printf 'RESULT:acXd\\n'")
            (should (my-eat-test--wait-for-text buffer process "RESULT:acXd"))
            (execute-kbd-macro (kbd "<escape>"))
            (goto-char (point-min))
            (search-forward "RESULT:a")
            (execute-kbd-macro (kbd "i b"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:abcXd"))
            (execute-kbd-macro (kbd "<escape>"))
            (goto-char (point-min))
            (search-forward "RESULT:abc")
            (execute-kbd-macro (kbd "x"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:abcd"))
            (execute-kbd-macro (kbd "<escape>"))
            (goto-char (point-min))
            (search-forward "RESULT:")
            (execute-kbd-macro (kbd "a Q"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:aQbcd"))
            (execute-kbd-macro (kbd "<escape>"))
            (goto-char (point-min))
            (search-forward "RESULT:aQ")
            (execute-kbd-macro (kbd "X"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:abcd"))
            (goto-char (point-min))
            (search-forward "RESULT:a")
            (execute-kbd-macro (kbd "2 x"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:ad"))
            (goto-char (point-min))
            (search-forward "RESULT:a")
            (execute-kbd-macro (kbd "c l z"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:az"))
            (execute-kbd-macro (kbd "<escape> A <return>"))
            (should (my-eat-test--wait-for-text buffer process "RESULT:az\n"))
            (should (string-match-p "\nRESULT:az\n" (buffer-string)))))
      (my-eat-test--kill-terminal eat-buffer-name))))

(ert-deftest my-eat-evil-delete-preserves-ordinary-buffers ()
  "Terminal deletion advice leaves ordinary Evil editing intact."
  (with-temp-buffer
    (insert "abcd")
    (evil-delete 2 4 'exclusive)
    (should (equal (buffer-string) "ad"))))

(ert-deftest my-eat-evil-delete-rejects-scrollback-and-linewise-ranges ()
  "Unsupported terminal deletions never change the terminal display."
  (with-temp-buffer
    (eat-mode)
    (setq eat-terminal (eat-term-make (current-buffer) (point-min)))
    (let ((inhibit-read-only t))
      (eat-term-process-output eat-terminal "old output\r\n$ input")
      (eat-term-redisplay eat-terminal))
    (eat-semi-char-mode)
    (let ((text (buffer-string)))
      (should-error (evil-delete (point-min) (1+ (point-min)) 'exclusive)
                    :type 'user-error)
      (should-error (evil-delete (line-beginning-position) (point-max) 'line)
                    :type 'user-error)
      (should (equal (buffer-string) text)))))

(ert-deftest my-eat-evil-regressions-live-shell ()
  "Consecutive edits, wide characters, prompts and registers work in Bash."
  (skip-unless (executable-find "bash"))
  (dolist (case '(("abcdef" "RESULT:a" "x x" "adef")
                  ("abcdef" "RESULT:a" "i Z <backspace> Y <escape>" "aYbcdef")
                  ("abcdef" "RESULT:a" "i <left> Z <escape>" "Zabcdef")
                  ("abcdef" "RESULT:a" "i Z <escape> x" "abcdef")
                  ("abcdef" "RESULT:a" "i Z Z <escape> h 2 x" "abcdef")
                  ("abcdef" "RESULT:a" "x i Z <escape>" "aZcdef")
                  ("a中bcd" "RESULT:" "i Z <escape>" "Za中bcd")
                  ("a中bcd" "RESULT:a" "d l" "abcd")
                  ("a中bcd" "RESULT:" "d 4 l" "cd")))
    (let ((eat-buffer-name "*my-eat-regression-test*")
          (eat-shell "bash --noprofile --norc -i"))
      (unwind-protect
          (progn
            (my/eat-toggle)
            (let ((process (get-buffer-process (current-buffer))))
              (should (my-eat-test--wait-for-text (current-buffer) process my-eat-test--bash-prompt))
              (my-eat-test--wait-for-integration process)
              (eat-term-send-string eat-terminal
                                    (format "printf 'RESULT:%s\\n'" (nth 0 case)))
              (should (my-eat-test--wait-for-text
                       (current-buffer) process (concat "RESULT:" (nth 0 case))))
              (execute-kbd-macro (kbd "<escape>"))
              (goto-char my-eat--input-start)
              (search-forward (nth 1 case))
              (condition-case err
                  (execute-kbd-macro (kbd (nth 2 case)))
                (error (ert-fail (list case err my-eat--input-start
                                      (buffer-substring (line-beginning-position)
                                                        (line-end-position))))))
              (eat-term-send-string eat-terminal "\r")
              (should (my-eat-test--wait-for-text
                       (current-buffer) process (concat "\nRESULT:" (nth 3 case) "\n")))))
        (my-eat-test--kill-terminal eat-buffer-name)))))

(ert-deftest my-eat-evil-prompt-and-register-regressions ()
  "Prompt edits fail without input or register changes; deletes preserve 0."
  (skip-unless (executable-find "bash"))
  (let ((eat-buffer-name "*my-eat-boundary-test*")
        (eat-shell "bash --noprofile --norc -i"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let ((process (get-buffer-process (current-buffer))))
            (should (my-eat-test--wait-for-text (current-buffer) process my-eat-test--bash-prompt))
            (my-eat-test--wait-for-integration process)
            (eat-term-send-string eat-terminal "printf 'RESULT:abcdef\\n'")
            (should (my-eat-test--wait-for-text (current-buffer) process "RESULT:abcdef"))
            (execute-kbd-macro (kbd "<escape>"))
            (evil-set-register ?0 "saved-yank")
            (evil-set-register ?- "saved-small-delete")
            (let ((text (buffer-string)))
              (dolist (keys '("0 x" "d 0" "0 i"))
                (goto-char my-eat--input-start)
                (search-forward "RESULT:a")
                (let (events)
                  (cl-letf (((symbol-function 'eat-term-input-event)
                             (lambda (&rest args) (push args events))))
                    (should-error (execute-kbd-macro (kbd keys)) :type 'user-error))
                  (should-not events))
                (should (equal (buffer-string) text))
                (should (equal (evil-get-register ?0) "saved-yank"))
                (should (equal (evil-get-register ?-) "saved-small-delete"))
                (evil-normal-state)))
            (goto-char my-eat--input-start)
            (search-forward "RESULT:a")
            (execute-kbd-macro (kbd "x"))
            (should (equal (evil-get-register ?0) "saved-yank"))
            (should (equal (evil-get-register ?-) "b"))
            (eat-term-send-string eat-terminal "\r")
            (should (my-eat-test--wait-for-text
                     (current-buffer) process "\nRESULT:acdef\n"))))
      (my-eat-test--kill-terminal eat-buffer-name))))

(ert-deftest my-eat-evil-continuation-prompt-regression ()
  "Continuation prompt edits fail before changing registers or sending input."
  (skip-unless (executable-find "bash"))
  (let ((eat-buffer-name "*my-eat-continuation-test*")
        (eat-shell "bash --noprofile --norc -i"))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let ((process (get-buffer-process (current-buffer))))
            (should (my-eat-test--wait-for-text (current-buffer) process my-eat-test--bash-prompt))
            (my-eat-test--wait-for-integration process)
            (eat-term-send-string eat-terminal "printf 'RESULT:abc\r")
            (should (my-eat-test--wait-for-text (current-buffer) process "\n> "))
            (eat-term-send-string eat-terminal "def'")
            (should (my-eat-test--wait-for-text (current-buffer) process "> def'"))
            (execute-kbd-macro (kbd "<escape>"))
            (evil-set-register ?0 "saved-yank")
            (evil-set-register ?- "saved-small-delete")
            (let ((text (buffer-string)))
              (dolist (keys '("0 x" "d 0" "0 i"))
                (goto-char (eat-term-display-cursor eat-terminal))
                (let (events)
                  (cl-letf (((symbol-function 'eat-term-input-event)
                             (lambda (&rest args) (push args events))))
                    (should-error (execute-kbd-macro (kbd keys)) :type 'user-error))
                  (should-not events))
                (should (equal (buffer-string) text))
                (should (equal (evil-get-register ?0) "saved-yank"))
                (should (equal (evil-get-register ?-) "saved-small-delete"))
                (evil-normal-state)))
            (eat-term-send-string eat-terminal "\r")
            (should (my-eat-test--wait-for-text
                     (current-buffer) process "\nRESULT:abc\ndef"))))
      (my-eat-test--kill-terminal eat-buffer-name))))

(ert-deftest my-eat-typing-wraps-without-invalidating-input ()
  "Ordinary typing can cross the terminal edge and execute a long command."
  (skip-unless (executable-find "bash"))
  (let ((eat-buffer-name "*my-eat-wrap-test*")
        (eat-shell "bash --noprofile --norc -i")
        (payload (make-string 100 ?x)))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let ((process (get-buffer-process (current-buffer))))
            (should (my-eat-test--wait-for-text (current-buffer) process my-eat-test--bash-prompt))
            (my-eat-test--wait-for-integration process)
            ;; Split the output prefix from the payload in the command so
            ;; only executed output can match RESULT:<payload>.  Eat may
            ;; join a wrapped display boundary before that output.
            (eat-term-send-string eat-terminal "printf '%s%s\\n' 'RESULT:' '")
            (should (my-eat-test--wait-for-text (current-buffer) process "'RESULT:' '"))
            (let ((first-line (line-number-at-pos
                               (eat-term-display-cursor eat-terminal))))
              (execute-kbd-macro (concat payload "'"))
              (should (> (line-number-at-pos
                          (eat-term-display-cursor eat-terminal)) first-line)))
            (should (marker-position my-eat--input-start))
            (execute-kbd-macro (kbd "<return>"))
            (unless (my-eat-test--wait-for-text
                     (current-buffer) process (concat "RESULT:" payload))
              (ert-fail (my-eat--text (point-min) (point-max))))))
      (my-eat-test--kill-terminal eat-buffer-name))))

(ert-deftest my-eat-shell-completion-and-kill-remain-editable ()
  "Completion and kill input synchronize without predicting shell contents."
  (skip-unless (and (executable-find "bash") (executable-find "printenv")))
  (dolist (event '(completion kill))
    (let ((eat-buffer-name "*my-eat-unpredicted-test*")
          (eat-shell "bash --noprofile --norc -i"))
      (unwind-protect
          (progn
            (my/eat-toggle)
            (let ((process (get-buffer-process (current-buffer))))
              (should (my-eat-test--wait-for-text
                       (current-buffer) process my-eat-test--bash-prompt))
              (my-eat-test--wait-for-integration process)
              (eat-term-send-string eat-terminal "printen")
              (should (my-eat-test--wait-for-text (current-buffer) process "printen"))
              (if (eq event 'completion)
                  (execute-kbd-macro (kbd "<tab> H <escape>"))
                (eat-self-input 1 21)
                (execute-kbd-macro (kbd "H <escape>")))
              (should (marker-position my-eat--input-start))
              (should (equal (my-eat--text my-eat--input-start
                                          (eat-term-end eat-terminal))
                             (if (eq event 'completion) "printenv H" "H")))
              ;; Normal-state point is on H; deleting it must still work.
              (execute-kbd-macro (kbd "x"))
              (should (marker-position my-eat--input-start))
              (should (equal (my-eat--text my-eat--input-start
                                          (eat-term-end eat-terminal))
                             (if (eq event 'completion) "printenv " "")))))
        (my-eat-test--kill-terminal eat-buffer-name)))))

(ert-deftest my-eat-deletion-reflows-a-wrapped-command ()
  "Deleting within a non-final row preserves the prompt and further editing."
  (skip-unless (executable-find "bash"))
  (let ((eat-buffer-name "*my-eat-reflow-test*")
        (eat-shell "bash --noprofile --norc -i")
        (payload (make-string 100 ?x)))
    (unwind-protect
        (progn
          (my/eat-toggle)
          (let ((process (get-buffer-process (current-buffer))))
            (should (my-eat-test--wait-for-text
                     (current-buffer) process my-eat-test--bash-prompt))
            (my-eat-test--wait-for-integration process)
            (eat-term-send-string eat-terminal
                                  (concat "printf 'RESULT:abcdef" payload "\\n'"))
            (should (my-eat-test--wait-for-text
                     (current-buffer) process (concat "RESULT:abcdef" payload)))
            (eat-self-input 70 'left)
            (should (< (line-number-at-pos
                        (eat-term-display-cursor eat-terminal))
                       (line-number-at-pos (eat-term-end eat-terminal))))
            (execute-kbd-macro (kbd "<escape> x"))
            (should (marker-position my-eat--input-start))
            (should (equal (string-trim-right
                            (my-eat--text my-eat--input-start
                                          (eat-term-end eat-terminal)))
                           (concat "printf 'RESULT:abcdef" (make-string 99 ?x) "\\n'")))
            (execute-kbd-macro (kbd "x"))
            (should (marker-position my-eat--input-start))
            (eat-term-send-string eat-terminal "\r")
            (should (my-eat-test--wait-for-text
                     (current-buffer) process
                     (concat "\nRESULT:abcdef" (make-string 98 ?x) "\n")))))
      (my-eat-test--kill-terminal eat-buffer-name))))

(defun my-eat-test--automatic-startup
    (shell &optional login direct dynamic right-prompt end-wrapper vi-mode)
  "Check SHELL startup with LOGIN, DIRECT entry and DYNAMIC hooks.
Enable optional RIGHT-PROMPT, a public END-WRAPPER widget and VI-MODE."
  (let* ((default-directory (expand-file-name default-directory))
         (home (make-temp-file "my eat home " t))
         (config (expand-file-name "zsh config" home))
         (my-eat-shell-init-directory (expand-file-name "launcher" home))
         (eat-shell (concat shell (if login " -l" "")))
         (eat-buffer-name "*my-eat-auto-integration-test*")
         (process-environment (copy-sequence process-environment))
         (parent-bashrc (getenv "PRELUDE_EAT_BASHRC")))
    (setenv "HOME" home)
    (make-directory config)
    (setenv "ZDOTDIR" config)
    (with-temp-file (expand-file-name ".bashrc" home)
      ;; Bash can outlive its sh launcher and write history during cleanup.
      (insert "unset HISTFILE\n"
              "export PRELUDE_EAT_TEST_STARTUP=loaded\nPS1='AUTO> '\n")
      (when dynamic
        (insert "PROMPT_COMMAND=\"PS1='THEME> '\"\n"))
      (when vi-mode
        (insert "set -o vi\n"
                "starship_precmd() { PS1=$'\\n\\[\\e[1;36m\\]~\\[\\e[0m\\] via Python\\n\\[\\e[1;32m\\] > \\[\\e[0m\\]'; }\n"
                "PROMPT_COMMAND=starship_precmd\n")))
    (with-temp-file (expand-file-name ".zshenv" config)
      ;; A locally extracted Zsh package can be tested without installing it.
      (when-let* ((prefix (getenv "PRELUDE_TEST_ZSH_PREFIX")))
        (insert "module_path=(" (shell-quote-argument
                                 (expand-file-name "lib/zsh/5.9.2" prefix))
                " $module_path)\nfpath=("
                (shell-quote-argument (expand-file-name "share/zsh/functions/Misc" prefix))
                " $fpath)\n"))
      (insert "export PRELUDE_EAT_TEST_ENV=env-loaded\n"))
    (with-temp-file (expand-file-name ".zprofile" config)
      (insert "export PRELUDE_EAT_TEST_PROFILE=profile-loaded\n"))
    (with-temp-file (expand-file-name ".zshrc" config)
      (insert "export PRELUDE_EAT_TEST_STARTUP=loaded\nPS1='AUTO> '\n")
      (when dynamic
        (insert "precmd() { PS1='THEME> '; }\n"))
      (when right-prompt
        (insert "RPS1='RIGHT'\n"))
      (when vi-mode
        (insert "bindkey -v\n"))
      (when end-wrapper
        ;; Model a plugin whose public end-of-line widget accepts text.
        (insert "accept_suggestion() { BUFFER+=UNWANTED; zle .end-of-line; }\n"
                "zle -N end-of-line accept_suggestion\n")))
    (with-temp-file (expand-file-name ".zlogin" config)
      (insert "PS1='LOGIN> '\nexport PRELUDE_EAT_TEST_LOGIN=$PRELUDE_EAT_TEST_STARTUP\n"))
    (unwind-protect
        (progn
          (if direct (pop-to-buffer (eat eat-shell)) (my/eat-toggle))
          (let ((process (get-buffer-process (current-buffer))))
            (my-eat-test--wait-for-integration process)
            (when login
              (should (my-eat-test--wait-for-text
                       (current-buffer) process "LOGIN> ")))
            (when right-prompt
              (should (my-eat-test--wait-for-text
                       (current-buffer) process "RIGHT")))
            (when end-wrapper
              (should my-eat--native-edit-bindings))
            (dolist (label (if dynamic '("RESULT" "AGAIN") '("RESULT")))
              (my-eat-test--wait-for-integration process)
              (eat-term-send-string
               eat-terminal (format "printf '%s:acXd\\n'" label))
              (should (my-eat-test--wait-for-text
                       (current-buffer) process (concat label ":acXd")))
              (execute-kbd-macro (kbd "<escape>"))
              (goto-char my-eat--input-start)
              (search-forward (concat label ":a"))
              (execute-kbd-macro (kbd "i b <escape>"))
              (goto-char my-eat--input-start)
              (search-forward (concat label ":abc"))
              (execute-kbd-macro (kbd "x A <return>"))
              (should (my-eat-test--wait-for-text
                       (current-buffer) process
                       (concat "\n" label ":abcd\n")))))
          (when (and vi-mode (equal (file-name-nondirectory shell) "bash"))
            (eat-term-send-string
             eat-terminal
             "if [[ -o emacs && ! -o vi ]]; then printf 'MODE:%s\\n' emacs; fi\r")
            (should (my-eat-test--wait-for-text
                     (current-buffer) (get-buffer-process (current-buffer))
                     "\nMODE:emacs\n")))
          ;; New sessions must also be integrated, and load the user's rc.
          (my/eat-new)
          (let ((process (get-buffer-process (current-buffer))))
            (my-eat-test--wait-for-integration process)
            (eat-term-send-string
             eat-terminal "printf 'STARTUP:%s\\n' \"$PRELUDE_EAT_TEST_STARTUP\"\r")
            (should (my-eat-test--wait-for-text
                     (current-buffer) process "\nSTARTUP:loaded\n"))
            (when (equal (file-name-nondirectory shell) "zsh")
              (eat-term-send-string eat-terminal
                                    "printf 'CONFIG:%s:%s\\n' \"$PRELUDE_EAT_TEST_ENV\" \"$ZDOTDIR\"\r")
              (should (my-eat-test--wait-for-text
                       (current-buffer) process (concat "\nCONFIG:env-loaded:" config "\n")))))
          (when login
            (eat-term-send-string eat-terminal
                                  "printf 'PROFILE:%s:%s\\n' \"$PRELUDE_EAT_TEST_PROFILE\" \"$PRELUDE_EAT_TEST_LOGIN\"\r")
            (should (my-eat-test--wait-for-text
                     (current-buffer) (get-buffer-process (current-buffer))
                     "\nPROFILE:profile-loaded:loaded\n")))
          (should (equal (getenv "ZDOTDIR") config))
          (should (equal (getenv "PRELUDE_EAT_BASHRC") parent-bashrc)))
      (dolist (buffer (my-eat--buffers))
        (when (string-prefix-p eat-buffer-name (buffer-name buffer))
          (my-eat-test--kill-terminal (buffer-name buffer))))
      (delete-directory home t))))

(ert-deftest my-eat-bash-startup-enables-integration ()
  "The regular Bash launcher integrates toggle/new sessions without setup."
  (skip-unless (executable-find "bash"))
  (my-eat-test--automatic-startup (executable-find "bash")))

(ert-deftest my-eat-zsh-startup-enables-integration ()
  "The regular Zsh launcher integrates sessions and preserves ZDOTDIR files."
  (skip-unless (executable-find "zsh"))
  (my-eat-test--automatic-startup (executable-find "zsh")))

(ert-deftest my-eat-zsh-login-startup-enables-integration ()
  "A Zsh login shell loads its profile and rc before automatic integration."
  (skip-unless (executable-find "zsh"))
  (my-eat-test--automatic-startup (executable-find "zsh") t))

(ert-deftest my-eat-bash-dynamic-prompt-enables-editing ()
  "Prompt commands replacing PS1 preserve integration across commands."
  (skip-unless (executable-find "bash"))
  (my-eat-test--automatic-startup (executable-find "bash") nil nil t))

(ert-deftest my-eat-zsh-dynamic-prompt-enables-editing ()
  "Zsh prompt hooks replacing PS1 preserve integration across commands."
  (skip-unless (executable-find "zsh"))
  (my-eat-test--automatic-startup (executable-find "zsh") nil nil t))

(ert-deftest my-eat-zsh-right-prompt-remains-editable ()
  "Right prompt display must not be mistaken for editable command text."
  (skip-unless (executable-find "zsh"))
  (my-eat-test--automatic-startup (executable-find "zsh") nil nil t t))

(ert-deftest my-eat-zsh-end-widget-does-not-accept-suggestions ()
  "Internal End requests bypass plugins wrapping the public ZLE widget."
  (skip-unless (executable-find "zsh"))
  (my-eat-test--automatic-startup (executable-find "zsh") nil nil t t t))

(ert-deftest my-eat-bash-disables-vi-with-multiline-prompt ()
  "Eat selects Bash Emacs mode after an rc enables vi with a multiline prompt."
  (skip-unless (executable-find "bash"))
  (my-eat-test--automatic-startup
   (executable-find "bash") nil nil t nil nil t))

(ert-deftest my-eat-zsh-vi-prompt-remains-editable ()
  "Zsh vi insertion mode supports Evil edits with a right prompt."
  (skip-unless (executable-find "zsh"))
  (my-eat-test--automatic-startup
   (executable-find "zsh") nil nil t t nil t))

(ert-deftest my-eat-standard-entry-enables-integration ()
  "Eat's own entry point also integrates the shell without manual setup."
  (skip-unless (executable-find "bash"))
  (my-eat-test--automatic-startup (executable-find "bash") nil t))

(ert-deftest my-eat-unsupported-shell-args-preserve-environment ()
  "Unsupported and startup-disabled invocations retain command and environment."
  (dolist (command '("zsh -fi" "zsh -if" "zsh --no-rcs"
                     "zsh -o NO_RCS" "zsh +o RCS" "zsh -d"
                     "zsh script wanted" "zsh -i -- script wanted"
                     "bash script wanted" "bash -- script wanted"
                     "bash -c true" "bash -l"))
    (let ((process-environment (copy-sequence process-environment)))
      (setenv "ZDOTDIR" "/original/config")
      (let ((before (copy-sequence process-environment)))
        (should (equal command (my-eat--integrated-shell command)))
        (should (equal before process-environment))))))

(ert-deftest my-eat-script-exec-preserves-argv ()
  "Scripts launched through eat-exec receive exactly the requested arguments."
  (dolist (shell '("bash" "zsh"))
    (when (executable-find shell)
      (let ((script (make-temp-file "my-eat-script-"))
            (buffer (generate-new-buffer "*my-eat-script-test*")))
        (unwind-protect
            (progn
              (with-temp-file script
                (insert "printf 'ARG:<%s>\\n' \"$@\"\n"))
              (with-current-buffer buffer
                (eat-mode)
                (eat-exec buffer "script-test" (executable-find shell)
                          nil (list script "wanted" "two words"))
                (let ((process (get-buffer-process buffer)))
                  (should (my-eat-test--wait-for-text
                           buffer process "ARG:<two words>"))
                  (while (process-live-p process)
                    (accept-process-output process 0.01))
                  (when eat--pending-output-chunks
                    (eat--process-output-queue buffer))
                  (let ((text (my-eat--text (point-min) (point-max))))
                    (should (string-match-p "ARG:<wanted>" text))
                    (should (= 2 (cl-count ?< text)))))))
          (my-eat-test--kill-terminal (buffer-name buffer))
          (delete-file script))))))

(ert-deftest my-eat-disabled-history-does-not-read-a-directory ()
  "Empty and directory history paths are acknowledged without a read error."
  (let ((directory (make-temp-file "my-eat-history-" t)))
    (unwind-protect
        (with-temp-buffer
          (eat-mode)
          (dolist (file (list "" directory))
            (let (responses)
              (cl-letf (((symbol-function 'eat-term-send-string)
                         (lambda (_terminal text) (push text responses))))
                (eat--get-shell-history
                 (cons (base64-encode-string (system-name) t)
                       (base64-encode-string file t)) "bash"))
              (should (equal responses '("\e]51;e;I;0\e\\"))))))
      (delete-directory directory t))))

;;; my-eat-test.el ends here
