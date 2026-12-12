;;; my-gptel-models.el --- Refresh gptel model catalogs -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'gptel)
(require 'json)
(require 'subr-x)
(require 'url-queue)

(defcustom my-gptel-aliyuncs-workspace-id nil
  "Beijing Model Studio workspace ID for Aliyuncs catalog discovery.
When nil, use the configured Aliyuncs model list.  Discovery uses the
existing `dashscope.aliyuncs.com' key from auth-source."
  :type '(choice (const :tag "Use configured models" nil) string)
  :group 'gptel)

(defconst my-gptel-openrouter-default-model 'nvidia/nemotron-3.5-super-vl:free)

(defconst my-gptel-openrouter-models
  (cons my-gptel-openrouter-default-model
        '(nvidia/nemotron-3-ultra-550b-a55b:free
          nvidia/nemotron-3.5-lightning:free
          google/gemma-4-31b-it:free
          meta-llama/llama-3.2-3b-instruct)))

(defconst my-gptel-nvidia-models
  '(nvidia/nemotron-3.5-super-vl-120b-a12b
    nvidia/nemotron-3-ultra-550b-a55b
    moonshotai/kimi-k3.1-pro))

(defconst my-gptel-aliyuncs-models
  '(qwen4-max
    qwen3.8-max
    qwen3.7-plus
    qwen3.5-plus
    qwen3-coder-flash
    kimi-k2.7-code
    kimi-k3.1-pro
    kimi/kimi-k3
    deepseek-v4-pro
    deepseek-v4.1-flash
    glm-5.3
    glm-5.2))

(defconst my-gptel--aliyuncs-incompatible-models
  '("kimi/kimi-k3.1-pro" "kimi/kimi-k3.1-pro-highspeed")
  "Deployments that reject the parallel_tool_calls field sent by gptel.")

(defvar my-gptel--pending-catalogs nil)

(defun my-gptel--aliyuncs-catalog-url ()
  (when-let* ((workspace my-gptel-aliyuncs-workspace-id)
              ((string-match-p "\\`[[:alnum:]-]+\\'" workspace)))
    (format "https://%s.cn-beijing.maas.aliyuncs.com/api/v1/models" workspace)))

(defun my-gptel--catalog-urls ()
  (append '(("OpenRouter" . "https://openrouter.ai/api/v1/models")
            ("Nvidia" . "https://integrate.api.nvidia.com/v1/models"))
          (when-let* ((url (my-gptel--aliyuncs-catalog-url)))
            (list (cons "Aliyuncs" url)))))

(defun my-gptel--aliyuncs-workspace-changed (_symbol workspace operation _where)
  (when (and (eq operation 'set)
             (not (equal workspace my-gptel-aliyuncs-workspace-id)))
    (setq my-gptel--pending-catalogs (assoc-delete-all "Aliyuncs" my-gptel--pending-catalogs))
    (when-let* ((backend (ignore-errors (gptel-get-backend "Aliyuncs"))))
      (setf (gptel-backend-models backend) my-gptel-aliyuncs-models))))

(add-variable-watcher 'my-gptel-aliyuncs-workspace-id #'my-gptel--aliyuncs-workspace-changed)

(defun my-gptel--catalog-cache-file (name url)
  (expand-file-name (format ".cache/gptel-models/%s-%s.json"
                            (downcase name) (secure-hash 'sha256 url))
                    user-emacs-directory))

(defun my-gptel--use-catalog-models (backend name ids)
  (when (and (consp ids) (cl-every #'stringp ids))
    (setq ids
          (pcase name
            ("Aliyuncs" (cl-remove-if
                         (lambda (id) (member id my-gptel--aliyuncs-incompatible-models)) ids))
            ("Nvidia" (cl-remove-if-not (lambda (id) (member id ids))
                                         (mapcar #'symbol-name my-gptel-nvidia-models)))
            (_ ids)))
    (when ids
      (let ((models (mapcar #'intern ids)))
        (when (equal name "OpenRouter")
          (push my-gptel-openrouter-default-model models))
        (setf (gptel-backend-models backend) (delete-dups models))))))

(defun my-gptel--load-catalog-caches ()
  (pcase-dolist (`(,name . ,url) (my-gptel--catalog-urls))
    (let ((file (my-gptel--catalog-cache-file name url)))
      (when (file-readable-p file)
        (ignore-errors
          (with-temp-buffer
            (insert-file-contents file)
            (my-gptel--use-catalog-models
             (gptel-get-backend name) name (json-parse-buffer :array-type 'list))))))))

(defun my-gptel--write-catalog-cache (file ids)
  (make-directory (file-name-directory file) t)
  (let ((temporary (make-temp-file (expand-file-name ".models-" (file-name-directory file)))))
    (unwind-protect
        (progn
          (with-temp-file temporary (insert (json-serialize (vconcat ids))))
          (rename-file temporary file t))
      (when (file-exists-p temporary) (delete-file temporary)))))

(defun my-gptel--zero-price-p (price)
  (or (and (numberp price) (zerop price))
      (and (stringp price)
           (string-match-p "\\`0+\\(?:\\.0+\\)?\\(?:[eE][+-]?[0-9]+\\)?\\'" price))))

(defun my-gptel--openrouter-chat-model-p (model id)
  (let ((architecture (alist-get 'architecture model))
        (pricing (alist-get 'pricing model)))
    (and (member "text" (alist-get 'input_modalities architecture))
         (equal '("text") (alist-get 'output_modalities architecture))
         (member "/api/v1/chat/completions" (alist-get 'endpoints model))
         ;; Keep the explicitly configured paid choice available.
         (or (equal id "meta-llama/llama-3.2-3b-instruct")
             (and (my-gptel--zero-price-p (alist-get 'prompt pricing))
                  (my-gptel--zero-price-p (alist-get 'completion pricing))
                  (cl-every (lambda (cost) (my-gptel--zero-price-p (cdr cost)))
                            pricing))))))

(defun my-gptel--catalog-model-ids (name rows)
  (cl-loop for row in rows
           for id = (alist-get (if (equal name "Aliyuncs") 'model 'id) row)
           when (and (stringp id) (not (string-empty-p id))
                     (pcase name
                       ("OpenRouter" (my-gptel--openrouter-chat-model-p row id))
                       ;; The NVIDIA catalog gives IDs without capabilities.
                       ("Nvidia" (member id (mapcar #'symbol-name my-gptel-nvidia-models)))
                       ("Aliyuncs"
                        (let ((metadata (alist-get 'inference_metadata row)))
                          (and (member "TG" (alist-get 'capabilities row))
                               (member "Text" (alist-get 'request_modality metadata))
                               (equal '("Text") (alist-get 'response_modality metadata))
                               (not (member id my-gptel--aliyuncs-incompatible-models)))))))
           collect id))

(defun my-gptel--catalog-response (status)
  (when (or (plist-get status :error)
            (not (and (bound-and-true-p url-http-response-status)
                      (<= 200 url-http-response-status 299))))
    (error "Catalog request failed (HTTP %s)" (or (bound-and-true-p url-http-response-status) "unavailable")))
  (goto-char url-http-end-of-headers)
  (json-parse-buffer :object-type 'alist :array-type 'list))

(defun my-gptel--aliyuncs-page (response page)
  "Return the rows and next page number for an Aliyuncs catalog RESPONSE."
  (let* ((output (alist-get 'output response))
         (rows (alist-get 'models output))
         (size (alist-get 'page_size output))
         (total (alist-get 'total output)))
    (unless (and (eq t (alist-get 'success response))
                 (eql page (alist-get 'page_no output))
                 (natnump total) (integerp size) (> size 0)
                 (or rows (zerop total)))
      (error "Invalid Model Studio catalog page"))
    (cons rows (when (< (* page size) total) (1+ page)))))

(defun my-gptel--refresh-catalog (name url report)
  (unless (assoc name my-gptel--pending-catalogs)
    (let ((backend (gptel-get-backend name))
          (file (my-gptel--catalog-cache-file name url))
          (aliyuncs (equal name "Aliyuncs"))
          (refresh (cons name url))
          (context (generate-new-buffer " *gptel catalog request*"))
          models)
      (cl-labels
          ((finish (result)
             (setq my-gptel--pending-catalogs (delq refresh my-gptel--pending-catalogs))
             (when (buffer-live-p context) (kill-buffer context))
             (when report (message "gptel %s: %s" name result)))
           (current-p ()
             (and (memq refresh my-gptel--pending-catalogs)
                  (or (not aliyuncs) (equal url (my-gptel--aliyuncs-catalog-url)))))
           (receive (status page)
             (unwind-protect
                 (condition-case err
                     (if (not (current-p))
                         (finish "Catalog discarded after workspace changed")
                       (let* ((response (my-gptel--catalog-response status))
                              (result (if aliyuncs (my-gptel--aliyuncs-page response page)
                                        (list (alist-get 'data response)))))
                         (setq models (nconc models (my-gptel--catalog-model-ids name (car result))))
                         (if (cdr result)
                             (request (cdr result))
                           (unless models (error "Catalog contains no eligible models"))
                           (setq models (delete-dups models))
                           (my-gptel--write-catalog-cache file models)
                           (when (current-p) (my-gptel--use-catalog-models backend name models))
                           (finish (format "%d models refreshed" (length models))))))
                   (error (finish (error-message-string err))))
               (kill-buffer (current-buffer))))
           (request (page)
             (with-current-buffer context
               (url-queue-retrieve
                (if aliyuncs
                    (format "%s?capabilities=TG&service_site=asia-pacific-china&page_no=%d" url page)
                  url)
                #'receive (list page) t t))))
        (condition-case err
            (progn
              ;; Emacs 29 and 30 dispatch in the enqueueing buffer without
              ;; carrying over the request variables' dynamic bindings.
              (with-current-buffer context
                (setq-local url-request-method "GET"
                            url-request-data nil
                            url-request-extra-headers
                            (when aliyuncs
                              (list (cons "Authorization"
                                          (concat "Bearer "
                                                  (string-trim (gptel-api-key-from-auth-source
                                                                (gptel-backend-host backend)))))))))
              (push refresh my-gptel--pending-catalogs)
              (request 1))
          (error (finish (error-message-string err))))))))

(defun my-gptel--sync-chatgpt (backend)
  "Update BACKEND from visible Codex models, in cache order.
Keep the previous list if the cache is unavailable or unusable."
  (when backend
    (let* ((home (getenv "CODEX_HOME"))
           (file (expand-file-name "models_cache.json"
                                   (if (string-empty-p (or home ""))
                                       "~/.codex" home)))
           (models
            (ignore-errors
              (with-temp-buffer
                (insert-file-contents file)
                (let ((cache (json-parse-buffer :object-type 'alist
                                                :array-type 'list)))
                  (cl-loop for row in (alist-get 'models cache)
                           for slug = (alist-get 'slug row)
                           when (and (equal (alist-get 'visibility row) "list")
                                     (stringp slug)
                                     (not (string-blank-p slug)))
                           collect (intern slug)))))))
      (when models
        (setf (gptel-backend-models backend) (delete-dups models))))))

(defun my-gptel-refresh-models ()
  "Read the local Codex cache and refresh remote catalogs asynchronously.
Keep the current choices if a catalog cannot be refreshed."
  (interactive)
  (my-gptel--sync-chatgpt (ignore-errors (gptel-get-backend "ChatGPT")))
  (pcase-dolist (`(,name . ,url) (my-gptel--catalog-urls))
    (my-gptel--refresh-catalog name url (called-interactively-p 'interactive))))

(provide 'my-gptel-models)
;;; my-gptel-models.el ends here
