;;; -*- lexical-binding: t -*-

(require 'prelude-packages)

(prelude-require-package 'gptel)

;; An installed gptel can be on `load-path' with its autoloads missing.
(let* ((descriptor (cadr (assq 'gptel package-alist)))
       (directory (and descriptor (package-desc-dir descriptor)))
       (autoloads (and directory
                       (locate-library "gptel-autoloads" nil (list directory)))))
  (when (and directory
             (not (and autoloads (locate-library "gptel")))
             (file-readable-p (expand-file-name "gptel.el" directory)))
    (unless autoloads
      (package-generate-autoloads 'gptel directory))
    ;; Loading the autoloads adds the package directory to `load-path'.
    (load (expand-file-name "gptel-autoloads" directory) nil 'nomessage)))

(use-package gptel
  :ensure t
  :demand t
  )

(require 'gptel)
(require 'my-gptel-models)

;; from auth source by default
;;(setq gptel-api-key #'gptel-api-key-from-auth-source)

;;(setq
  ;;gptel-model 'gemini-2.5-flash
  ;;gptel-backend (gptel-make-gemini "Gemini"
                  ;;:key 'gptel-api-key-from-auth-source
                  ;;:stream t))
(gptel-make-gemini "Gemini"
                  :key 'gptel-api-key-from-auth-source
                  :stream t)

(gptel-make-openai "Zhipu GLM"
    :host "open.bigmodel.cn"                  ; Zhipu API host
    :endpoint "/api/paas/v4/chat/completions" ; Chat endpoint
    :stream t                                 ; Enable streaming responses
    :key #'gptel-api-key-from-auth-source     ; Secure key retrieval (from .authinfo)
    ;; :key (getenv "ZHIPU_API_KEY")
    :models '(glm-4.7-flash
              glm-4-flash-250414
              glm-5.3-flash
              glm-5.3))

(gptel-make-openai "Minimax"
    :host "api.minimax.chat"                  ; host
    :endpoint "/v1/chat/completions"
    :stream t                                 ; Enable streaming responses
    :key #'gptel-api-key-from-auth-source     ; Secure key retrieval (from .authinfo)
    ;; :key (getenv "ZHIPU_API_KEY")
    :models '(MiniMax-M4 MiniMax-M3.1-Flash MiniMax-M3)
    )

(gptel-make-openai "Kimi"
  :host "api.kimi.com"
  :endpoint "/coding/v1/chat/completions"
  :stream t
  :key #'gptel-api-key-from-auth-source
  :models '(kimi-for-coding k3.1-pro k3 k3-256k))

(gptel-make-openai "Moonshot"
  :host "api.moonshot.cn" ;; or "api.moonshot.ai" for the global site
  :key #'gptel-api-key-from-auth-source     ; Secure key retrieval (from .authinfo)
  :stream t ;; optionally enable streaming
  :models '(kimi-k3.1-pro kimi-k3))

(setq my-aliyuncs-backend (gptel-make-openai "Aliyuncs"
    :host "dashscope.aliyuncs.com"                  ; host
    :endpoint "/compatible-mode/v1/chat/completions"
    :stream t                                 ; Enable streaming responses
    :key #'gptel-api-key-from-auth-source     ; Secure key retrieval (from .authinfo)
    :models my-gptel-aliyuncs-models
    ))


;;(setq gptel-model 'grok-3-latest
      ;;gptel-backend
      ;;(gptel-make-xai "xAI"               ; Any name you want
        ;;:key 'gptel-api-key-from-auth-source
        ;;:stream t))
(gptel-make-xai "xAI"               ; Any name you want
        :key 'gptel-api-key-from-auth-source
        :stream t)

;; OpenRouter offers an OpenAI compatible API
(setq my-openrouter-backend
(gptel-make-openai "OpenRouter"               ;Any name you want
  :host "openrouter.ai"
  :endpoint "/api/v1/chat/completions"
  :stream t
  :key 'gptel-api-key-from-auth-source
  :models my-gptel-openrouter-models)
)


(gptel-make-openai "Nvidia"
  :host "integrate.api.nvidia.com"
  :endpoint "/v1/chat/completions"
  :stream t
  :key 'gptel-api-key-from-auth-source
  :models my-gptel-nvidia-models)


;; Older gptel releases lack the subscription backend.
(let ((chatgpt (when (fboundp 'gptel-make-openai-oauth)
                 (gptel-make-openai-oauth "ChatGPT"))))
  (my-gptel--sync-chatgpt chatgpt)
  (setq gptel-backend (or chatgpt my-openrouter-backend)
        gptel-model (if chatgpt
                        (car (gptel-backend-models chatgpt))
                      my-gptel-openrouter-default-model)))

(unless noninteractive
  (my-gptel--load-catalog-caches)
  (run-with-idle-timer 1 nil #'my-gptel-refresh-models))

(provide 'my-gptel)
