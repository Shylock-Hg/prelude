;;; reader-gui-smoke.el --- Exercise the personal PDF reader under a GUI -*- lexical-binding: t; -*-

(require 'package)

(defconst prelude-reader-smoke-root
  (expand-file-name "../.." (file-name-directory load-file-name)))
(defvar prelude-dir)
(defvar prelude-override-package-user-dir)
(defvar prelude-reader-smoke-fit-called nil)
(defvar prelude-reader-smoke-force-failure nil)

(defun prelude-reader-smoke-assert (condition description)
  "Require CONDITION to hold, using DESCRIPTION to report failures."
  (unless condition
    (error "Reader GUI smoke assertion failed: %s" description)))

(defun prelude-reader-smoke-log (format-string &rest arguments)
  "Write a message formatted with FORMAT-STRING and ARGUMENTS to stderr."
  (let ((text (apply #'format format-string arguments)))
    (message "%s" text)
    (ignore-errors
      (write-region (concat text "\n") nil "/dev/stderr" nil 'silent))))

(defun prelude-reader-smoke--record-fit-to-width (&rest _arguments)
  "Record a call to the width fitting function."
  (setq prelude-reader-smoke-fit-called t))

(defun prelude-reader-smoke-test ()
  "Install EMuReader and render a PDF with the old reader on `load-path'."
  (let* ((prelude-dir prelude-reader-smoke-root)
         (prelude-override-package-user-dir nil)
         (scratch-dir (make-temp-file "prelude-reader-smoke-" t))
         (package-user-dir (expand-file-name "elpa" scratch-dir))
         (legacy-reader-dir (expand-file-name "vendor/divyaranjan/emacs-reader" scratch-dir))
         (package-directory-list nil))
    (unwind-protect
        (progn
          (add-to-list 'load-path (expand-file-name "core" prelude-dir))
          (add-to-list 'load-path (expand-file-name "personal" prelude-dir))
          ;; Prelude adds old vendor directories to the load path on startup.
          (make-directory legacy-reader-dir t)
          (dolist (feature '(reader reader-autoloads))
            (with-temp-file (expand-file-name (format "%s.el" feature) legacy-reader-dir)
              (prin1 `(provide ',feature) (current-buffer))))
          (add-to-list 'load-path legacy-reader-dir)
          (require 'prelude-packages)
          (setq package-archives (list (assoc "gnu" package-archives)))
          (prelude-reader-smoke-assert (not (package-installed-p 'emureader))
                                       "EMuReader must start uninstalled")

          ;; A log left over from an earlier build can have another directory.
          (with-current-buffer (get-buffer-create "*EMuReader build*")
            (setq default-directory (file-name-as-directory scratch-dir)))
          (load-file (expand-file-name "personal/my-reader.el" prelude-dir))
          (prelude-reader-smoke-assert
           (not (or (featurep 'my-vendor) (featurep 'reader) (featurep 'reader-autoloads)))
           "reader setup must skip the vendor installer and legacy reader libraries")
          (let* ((descriptor (cadr (assq 'emureader package-alist)))
                 (archive-descriptor (cadr (assq 'emureader package-archive-contents)))
                 (pdf-file (expand-file-name "test/fixtures/reader-smoke.pdf"
                                             prelude-dir)))
            (prelude-reader-smoke-assert
             (and descriptor archive-descriptor
                  (equal (package-desc-archive archive-descriptor) "gnu")
                  (equal (package-desc-version descriptor)
                         (package-desc-version archive-descriptor)))
             "EMuReader must be installed from GNU ELPA")
            (prelude-reader-smoke-assert (equal (alist-get 'emureader package-pinned-packages) "gnu")
                                         "EMuReader must be pinned to GNU ELPA")
            (prelude-reader-smoke-log "Testing EMuReader %s"
                                      (package-version-join (package-desc-version descriptor)))
            (prelude-reader-smoke-assert (featurep 'emureader)
                                         "EMuReader must be loaded")
            (prelude-reader-smoke-assert (featurep 'emureader-dyn)
                                         "the native module must be loaded")
            (prelude-reader-smoke-assert
             (file-exists-p (expand-file-name (concat "emureader-dyn" module-file-suffix)
                                              (package-desc-dir descriptor)))
             "the native module must be built in the ELPA package directory")
            (prelude-reader-smoke-assert (file-readable-p pdf-file)
                                         "bundled PDF fixture must be readable")

            (advice-add 'emureader-fit-to-width :before
                        #'prelude-reader-smoke--record-fit-to-width)
            (unwind-protect
                (find-file pdf-file)
              (advice-remove 'emureader-fit-to-width
                             #'prelude-reader-smoke--record-fit-to-width))
            (prelude-reader-smoke-assert prelude-reader-smoke-fit-called
                                         "the PDF must be fitted to the window width")
            (prelude-reader-smoke-assert (eq major-mode 'emureader-mode)
                                         "the PDF must open in emureader-mode")
            (prelude-reader-smoke-assert (= (emureader-current-doc-pagenumber) 1)
                                         "the first page must be displayed")
            (let* ((overlay (emureader-current-doc-overlay))
                   (display (and overlay (overlay-get overlay 'display)))
                   (image-properties (and (consp display) (cdr display)))
                   (width (plist-get image-properties :width))
                   (height (plist-get image-properties :height)))
              (prelude-reader-smoke-assert
               (and (consp display) (eq (car display) 'image))
               "the reader overlay must contain a rendered image")
              (prelude-reader-smoke-assert (and (numberp width) (> width 0))
                                           "rendered image width must be positive")
              (prelude-reader-smoke-assert (and (numberp height) (> height 0))
                                           "rendered image height must be positive")
              (prelude-reader-smoke-log "Rendered PDF first page at %sx%s"
                                        width height))))
      (delete-directory scratch-dir t))))

(defun prelude-reader-smoke-main ()
  "Run the graphical smoke test and exit with its status."
  (condition-case error-data
      (progn
        (when prelude-reader-smoke-force-failure
          (prelude-reader-smoke-assert nil "forced assertion failure"))

        (prelude-reader-smoke-assert (not noninteractive)
                                     "Emacs must run interactively")
        (prelude-reader-smoke-assert (display-graphic-p)
                                     "Emacs must have a graphical frame")
        (prelude-reader-smoke-assert (image-type-available-p 'png)
                                     "Emacs must support PNG images")
        (prelude-reader-smoke-assert module-file-suffix
                                     "Emacs must support dynamic modules")

        (prelude-reader-smoke-test)
        (prelude-reader-smoke-log "Reader GUI smoke passed")
        (kill-emacs 0))
    ((error quit)
     (prelude-reader-smoke-log "Reader GUI smoke failed: %s"
                               (error-message-string error-data))
     (when-let* ((buffer (get-buffer "*EMuReader build*")))
       (prelude-reader-smoke-log "%s" (with-current-buffer buffer (buffer-string))))
     (let ((backtrace-text
            (with-temp-buffer
              (let ((standard-output (current-buffer)))
                (backtrace))
              (buffer-string))))
       (prelude-reader-smoke-log "%s" backtrace-text))
     (kill-emacs 1))))

(prelude-reader-smoke-main)

;;; reader-gui-smoke.el ends here
