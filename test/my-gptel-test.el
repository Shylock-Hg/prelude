;;; my-gptel-test.el --- gptel startup regressions -*- lexical-binding: t; -*-

(require 'ert)
(require 'cl-lib)
(require 'package)

(defconst my-gptel-test--file load-file-name)
(defconst my-gptel-test--personal-directory
  (expand-file-name "../personal" (file-name-directory my-gptel-test--file)))

(defun my-gptel-test--load-config (package-directory on-load-path)
  "Load the personal config against the fixture in PACKAGE-DIRECTORY.
ON-LOAD-PATH is non-nil if Emacs was started with the fixture on `load-path'."
  (require 'use-package)
  (setq package-user-dir (file-name-directory package-directory)
        package-directory-list nil
        package-quickstart-file (expand-file-name "package-quickstart.el"
                                                  package-user-dir))
  (package-initialize)
  (should (package-installed-p 'gptel))
  (let ((autoloads (expand-file-name "gptel-autoloads.el" package-directory)))
    (should (eq (not (null (locate-library "gptel"))) on-load-path))
    (should-not (file-exists-p autoloads))
    (should-not (fboundp 'gptel-make-gemini))
    (provide 'prelude-packages)
    (cl-letf (((symbol-function 'prelude-require-package)
               (lambda (package) (should (package-installed-p package))))
              ((symbol-function 'prelude-use-package-ensure) #'ignore))
      (require 'my-gptel))
    (should (file-exists-p autoloads))
    (should (featurep 'gptel-gemini))))

(defun my-gptel-test--with-config (on-load-path &optional test oauth)
  "Load the config with or without ON-LOAD-PATH, then run TEST if given.
When OAUTH is non-nil, include the ChatGPT backend constructor."
  (let* ((directory (make-temp-file "my-gptel-test-" t))
         (personal-directory (expand-file-name "personal" directory))
         (package-directory (expand-file-name "gptel-1.0" directory))
         (process-environment (copy-sequence process-environment))
         (load-path-args (when on-load-path (list "-L" package-directory)))
         (load-config (prin1-to-string
                       `(progn
                          (my-gptel-test--load-config ,package-directory ,on-load-path)
                          ,(when test `(,test))))))
    (unwind-protect
        (progn
          (setenv "CODEX_HOME" directory)
          (when (eq oauth 'cached)
            (with-temp-file (expand-file-name "models_cache.json" directory)
              (insert "{\"models\":["
                      "{\"slug\":\"hidden\",\"visibility\":\"hide\"},"
                      "{\"slug\":\"gpt-6.3-astra\",\"visibility\":\"list\"},"
                      "{\"slug\":\"second\",\"visibility\":\"list\"},"
                      "{\"slug\":\"second\",\"visibility\":\"list\"}]}")))
          ;; Bytecode in the checkout may inline accessors for real gptel structs.
          (make-directory personal-directory)
          (dolist (file '("my-gptel.el" "my-gptel-models.el"))
            (copy-file (expand-file-name file my-gptel-test--personal-directory)
                       (expand-file-name file personal-directory)))
          (make-directory package-directory)
          (with-temp-file (expand-file-name "gptel-pkg.el" package-directory)
            (insert "(define-package \"gptel\" \"1.0\" \"Test fixture\" nil)\n"))
          (with-temp-file (expand-file-name "gptel.el" package-directory)
            (insert ";;; -*- lexical-binding: t -*-\n"
                    "(cl-defstruct gptel-backend name host models key stream)\n"
                    "(defvar gptel--known-backends nil)\n"
                    "(defun gptel-get-backend (name) (cdr (assoc name gptel--known-backends)))\n"
                    "(cl-defun gptel-make-openai (name &key (host \"api.openai.com\")\n"
                    "                                  (models '(api-first api-second)) key stream endpoint)\n"
                    "  (let ((backend (make-gptel-backend :name name :host host :models models\n"
                    "                                     :key key :stream stream)))\n"
                    "    (push (cons name backend) gptel--known-backends) backend))\n"
                    "(defun gptel-make-xai (&rest args) args)\n"
                    "(provide 'gptel)\n"))
          (with-temp-file (expand-file-name "gptel-gemini.el" package-directory)
            (insert ";;; -*- lexical-binding: t -*-\n"
                    ";;;###autoload\n"
                    "(defun gptel-make-gemini (&rest args) args)\n"
                    "(provide 'gptel-gemini)\n"))
          (when oauth
            (with-temp-file (expand-file-name "gptel-openai-oauth.el" package-directory)
              (insert ";;;###autoload\n"
                      "(defun gptel-make-openai-oauth (name)\n"
                      "  (gptel-make-openai name :host \"chatgpt.com\" :models '(first-model second-model)))\n"
                      "(provide 'gptel-openai-oauth)\n")))
          (with-temp-buffer
            (let ((status
                   (apply #'call-process
                          (expand-file-name invocation-name invocation-directory)
                          nil t nil "--batch" "-Q"
                          "-L" personal-directory
                          "-l" my-gptel-test--file
                          (append load-path-args (list "--eval" load-config)))))
              (unless (equal status 0)
                (ert-fail (buffer-string))))))
      (delete-directory directory t))))

(ert-deftest my-gptel-recovers-missing-autoloads-on-load-path ()
  (my-gptel-test--with-config t))

(ert-deftest my-gptel-recovers-missing-autoloads-off-load-path ()
  (my-gptel-test--with-config nil))

(defun my-gptel-test--openai-default ()
  "Check the active API backend and its model selection."
  (should (eq gptel-backend (gptel-get-backend "OpenAI")))
  (should (equal (gptel-backend-host gptel-backend) "api.openai.com"))
  (should (eq (gptel-backend-key gptel-backend) 'gptel-api-key))
  (should (gptel-backend-stream gptel-backend))
  (should (equal (gptel-backend-models gptel-backend) '(api-first api-second)))
  (should (eq gptel-model 'api-first)))

(defun my-gptel-test--with-chatgpt ()
  "Check that ChatGPT remains available as a separate backend."
  (my-gptel-test--openai-default)
  (let ((chatgpt (gptel-get-backend "ChatGPT")))
    (should (equal (gptel-backend-host chatgpt) "chatgpt.com"))
    (should (equal (gptel-backend-models chatgpt) '(first-model second-model)))))

(ert-deftest my-gptel-defaults-to-openai-with-oauth ()
  (my-gptel-test--with-config t 'my-gptel-test--with-chatgpt t))

(ert-deftest my-gptel-defaults-to-openai-without-oauth ()
  (my-gptel-test--with-config t 'my-gptel-test--openai-default))

(defun my-gptel-test--codex-cache ()
  "Check startup, refresh and recovery from unusable caches."
  (my-gptel-test--openai-default)
  (should (equal (gptel-backend-models (gptel-get-backend "ChatGPT"))
                 '(gpt-6.3-astra second)))
  (cl-letf (((symbol-function 'my-gptel--catalog-urls) #'ignore))
    (dolist (data '("{\"models\":[{\"slug\":\"new\",\"visibility\":\"list\"}]}"
                    "{\"models\":[]}" "invalid"))
      (with-temp-file (expand-file-name "models_cache.json" (getenv "CODEX_HOME"))
        (insert data))
      (my-gptel-refresh-models)
      (should (equal (gptel-backend-models (gptel-get-backend "ChatGPT")) '(new)))
      (my-gptel-test--openai-default))))

(ert-deftest my-gptel-syncs-chatgpt-from-codex ()
  (my-gptel-test--with-config t 'my-gptel-test--codex-cache 'cached))

(defun my-gptel-test--deliver-catalog (callback body code)
  "Deliver BODY and HTTP CODE to a queued CALLBACK."
  (with-temp-buffer
    (setq-local url-http-response-status code
                url-http-end-of-headers (point-min))
    (insert body)
    (funcall callback nil)))

(defun my-gptel-test--openrouter-catalog ()
  (let* ((user-emacs-directory package-user-dir)
         (backend (gptel-get-backend "OpenRouter"))
         (url (cdr (assoc "OpenRouter" (my-gptel--catalog-urls))))
         (file (my-gptel--catalog-cache-file "OpenRouter" url))
         (rows (cl-loop for (id outputs cost) in '(("vendor/free" ["text"] "0")
                                                   ("vendor/paid" ["text"] "0.5")
                                                   ("vendor/audio" ["text" "audio"] "0"))
                        collect `(:id ,id
                                  :architecture (:input_modalities ["text"]
                                                 :output_modalities ,outputs)
                                  :endpoints ["/api/v1/chat/completions"]
                                  :pricing (:prompt "0" :completion ,cost))))
         (body (json-serialize (list :data (vconcat rows))))
         (expected (list my-gptel-openrouter-default-model 'vendor/free))
         callback)
    (cl-letf (((symbol-function 'url-queue-retrieve)
               (lambda (_url handler args &rest _)
                 (setq callback (lambda (status) (apply handler status args))))))
      (my-gptel--refresh-catalog "OpenRouter" url nil)
      (should (equal (gptel-backend-models backend) my-gptel-openrouter-models))
      (my-gptel-test--deliver-catalog callback body 200)
      (should (equal (gptel-backend-models backend) expected))
      (my-gptel-test--openai-default)
      (should (file-exists-p file))
      (setq backend (gptel-make-openai "OpenRouter" :models my-gptel-openrouter-models))
      (my-gptel--load-catalog-caches)
      (should (equal (gptel-backend-models backend) expected))
      (dolist (failure '((503 . "{}") (200 . "not JSON") (200 . "{\"data\":[]}")))
        (my-gptel--refresh-catalog "OpenRouter" url nil)
        (my-gptel-test--deliver-catalog callback (cdr failure) (car failure))
        (should-not my-gptel--pending-catalogs)
        (should (equal (gptel-backend-models backend) expected))
        (with-temp-buffer
          (insert-file-contents file)
          (should (equal (json-parse-buffer :array-type 'list) '("vendor/free"))))))))

(ert-deftest my-gptel-refreshes-free-openrouter-chat-models-and-reuses-cache ()
  (my-gptel-test--with-config t 'my-gptel-test--openrouter-catalog))

(defun my-gptel-test--unwritable-catalog-cache ()
  (let* ((backend (gptel-get-backend "Nvidia"))
         (configured (gptel-backend-models backend))
         (blocker (expand-file-name "cache-blocker" package-user-dir))
         callback)
    ;; A regular file blocks creation of the cache directory even as root.
    (with-temp-file blocker (insert "block cache directory"))
    (cl-letf (((symbol-function 'my-gptel--catalog-cache-file)
               (lambda (&rest _) (expand-file-name "models.json" blocker)))
              ((symbol-function 'url-queue-retrieve)
               (lambda (_url handler args &rest _)
                 (setq callback (lambda (status) (apply handler status args))))))
      (my-gptel--refresh-catalog "Nvidia" "https://integrate.api.nvidia.com/v1/models" nil)
      (my-gptel-test--deliver-catalog
       callback "{\"data\":[{\"id\":\"nvidia/nemotron-3.5-super-vl-120b-a12b\"}]}" 200)
      (should (equal (gptel-backend-models backend) configured))
      (should-not my-gptel--pending-catalogs))))

(ert-deftest my-gptel-keeps-picker-when-catalog-cache-write-fails ()
  (my-gptel-test--with-config t 'my-gptel-test--unwritable-catalog-cache))

(defun my-gptel-test--aliyuncs-body (id page total)
  (json-serialize
   `(:success t :output (:total ,total :page_size 1 :page_no ,page
                        :models [(:model ,id :capabilities ["TG"]
                                  :inference_metadata (:request_modality ["Text"]
                                                       :response_modality ["Text"]))]))))

(defun my-gptel-test--aliyuncs-catalog ()
  (let* ((user-emacs-directory package-user-dir)
         (my-gptel-aliyuncs-workspace-id "workspace-test")
         (backend (gptel-get-backend "Aliyuncs"))
         (configured (gptel-backend-models backend))
         (url (cdr (assoc "Aliyuncs" (my-gptel--catalog-urls))))
         (file (my-gptel--catalog-cache-file "Aliyuncs" url))
         requests)
    (cl-letf (((symbol-function 'gptel-api-key-from-auth-source)
               (lambda (host) (should (equal host "dashscope.aliyuncs.com")) "test-key"))
              ((symbol-function 'url-retrieve)
               (lambda (endpoint callback args &rest _)
                 (should (equal url-request-extra-headers '(("Authorization" . "Bearer test-key"))))
                 (push (cons endpoint (lambda (status) (apply callback status args))) requests)
                 nil)))
      (my-gptel--refresh-catalog "Aliyuncs" url nil)
      (my-gptel--refresh-catalog "Aliyuncs" url nil)
      (should-not requests)
      (cl-loop for page from 1 to 2
               for id in '("kimi-k3.1-pro" "kimi/kimi-k3.1-pro")
               do (url-queue-run-queue)
               do (should (= (length requests) page))
               do (pcase-let ((`(,endpoint . ,callback) (car requests)))
                    (should (string-suffix-p (format "page_no=%d" page) endpoint))
                    (my-gptel-test--deliver-catalog callback (my-gptel-test--aliyuncs-body id page 2) 200))
               when (= page 1)
               do (should (equal (gptel-backend-models backend) configured))
               and do (should-not (file-exists-p file)))
      (should (equal (gptel-backend-models backend) '(kimi-k3.1-pro)))
      (should-not my-gptel--pending-catalogs))))

(ert-deftest my-gptel-refreshes-aliyuncs-after-all-pages-and-filters-incompatible-models ()
  (my-gptel-test--with-config t 'my-gptel-test--aliyuncs-catalog))

(defun my-gptel-test--aliyuncs-workspace-change ()
  (let* ((user-emacs-directory package-user-dir)
         (my-gptel-aliyuncs-workspace-id "workspace-first")
         (backend (gptel-get-backend "Aliyuncs"))
         (configured (gptel-backend-models backend))
         (first-url (my-gptel--aliyuncs-catalog-url))
         (first-file (my-gptel--catalog-cache-file "Aliyuncs" first-url))
         callback)
    (cl-letf (((symbol-function 'gptel-api-key-from-auth-source) (lambda (_) "test-key"))
              ((symbol-function 'url-queue-retrieve)
               (lambda (url handler args &rest _)
                 (when (string-match-p "maas\\.aliyuncs\\.com" url)
                   (setq callback (lambda (status) (apply handler status args)))))))
      (my-gptel--refresh-catalog "Aliyuncs" first-url nil)
      (my-gptel-test--deliver-catalog callback (my-gptel-test--aliyuncs-body "first-model" 1 1) 200)
      (should (equal (gptel-backend-models backend) '(first-model)))
      (my-gptel--refresh-catalog "Aliyuncs" first-url nil)
      (let ((stale callback))
        (setq my-gptel-aliyuncs-workspace-id nil)
        (should (equal (gptel-backend-models backend) configured))
        (my-gptel-test--deliver-catalog stale (my-gptel-test--aliyuncs-body "stale-model" 1 1) 200)
        (my-gptel-refresh-models)
        (should (equal (gptel-backend-models backend) configured)))
      (with-temp-buffer
        (insert-file-contents first-file)
        (should (equal (json-parse-buffer :array-type 'list) '("first-model"))))
      (setq my-gptel-aliyuncs-workspace-id "workspace-first")
      (my-gptel--refresh-catalog "Aliyuncs" first-url nil)
      (let ((stale callback))
        (setq my-gptel-aliyuncs-workspace-id "workspace-second")
        (my-gptel--refresh-catalog "Aliyuncs" (my-gptel--aliyuncs-catalog-url) nil)
        (my-gptel-test--deliver-catalog stale (my-gptel-test--aliyuncs-body "stale-model" 1 1) 200)
        (should (equal (gptel-backend-models backend) configured))
        (my-gptel-test--deliver-catalog callback (my-gptel-test--aliyuncs-body "second-model" 1 1) 200)
        (should (equal (gptel-backend-models backend) '(second-model)))
        (should-not (assoc "Aliyuncs" my-gptel--pending-catalogs))))))

(ert-deftest my-gptel-restores-aliyuncs-fallback-and-discards-stale-workspaces ()
  (my-gptel-test--with-config t 'my-gptel-test--aliyuncs-workspace-change))

;;; my-gptel-test.el ends here
