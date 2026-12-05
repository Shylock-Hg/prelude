;;; my-reader.el --- Personal document reader configuration -*- lexical-binding: t; -*-

;;; Commentary:
;; Install EMuReader from GNU ELPA and build its MuPDF module when needed.

;;; Code:

(require 'prelude-packages)

;; Keep the native build out of batch startup.
(unless noninteractive
  ;; Register the archive at load time, including when byte-compiled.
  (use-package-pin-package 'emureader "gnu")
  (use-package emureader
    :ensure t
    :demand t
    :defines emureader-directory
    :functions (emureader--module-built-p emureader-ensure-module)
    :custom
    (emureader-default-fit #'emureader-fit-to-width)
    :config
    (unless (emureader--module-built-p)
      (with-current-buffer (get-buffer-create "*EMuReader build*")
        (let* ((default-directory emureader-directory)
               (make (or (executable-find "gmake") "make")))
          (erase-buffer)
          (message "Building the EMuReader module...")
          (unless (eq 0 (call-process make nil t nil "module"))
            (error "EMuReader module build failed. See %s" (buffer-name))))))
    (emureader-ensure-module)))

(provide 'my-reader)
;;; my-reader.el ends here
