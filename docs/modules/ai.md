# Prelude AI

## Overview

[gptel](https://github.com/karthink/gptel) is a simple, multi-backend
LLM client for Emacs. This module installs it and provides a single
global keybinding so you can drive it from anywhere.

gptel supports many providers, including:

- **Anthropic** (Claude)
- **OpenAI** (GPT-4, GPT-5, etc.)
- **Google** (Gemini)
- **Ollama** (local models)
- **Azure OpenAI**, **OpenRouter**, **Perplexity**, and more

## Key Bindings

| Key | Command | Description |
| --- | ------- | ----------- |
| <kbd>C-c q</kbd> | `gptel-menu` | Transient menu (entry to gptel) |

Inside a gptel chat buffer, <kbd>C-c RET</kbd> sends the current
prompt, or the region when it's active (that's gptel's own default).

## Configuring a backend

Configure your backend and its authentication in your personal
config (e.g. `~/.emacs.d/personal/ai.el`).

### OpenAI API

The bundled `personal/my-gptel.el` starts with **OpenAI** and the first
model in gptel's OpenAI API model list. Use `M-x gptel-menu` to switch
models or providers, including OpenRouter.

By default, gptel looks up the API key in `auth-source` under the host
`api.openai.com` and login `apikey`. To use an environment variable
instead, set `OPENAI_API_KEY` before starting Emacs and add
`(setq gptel-api-key (getenv "OPENAI_API_KEY"))` to your personal config.

If you use only `prelude-ai`, add the following to select the same default.

```emacs-lisp
(setq gptel-backend (gptel-make-openai "OpenAI" :key 'gptel-api-key :stream t)
      gptel-model (car (gptel-backend-models gptel-backend)))
```

### ChatGPT subscription

The bundled config also registers **ChatGPT** when gptel supports OAuth.
Its model list comes from the visible models in
`~/.codex/models_cache.json` at startup. If you set
`CODEX_HOME`, Prelude reads `models_cache.json` from that directory.
Run `M-x my-gptel-refresh-models` after Codex updates the cache to reload
the list without changing your selection. A missing, invalid or empty
cache leaves the previous list in place, initially gptel's OAuth defaults.

If you use only `prelude-ai`, add
`(gptel-make-openai-oauth "ChatGPT")` to your personal config.
If that function is missing, upgrade gptel and restart Emacs.

1. Run `M-x gptel-openai-oauth-login` and sign in with your ChatGPT
   account in the browser. For Emacs over SSH, set
   `gptel-openai-oauth-login-method` to `device` before signing in.
2. Use `M-x gptel-menu` to select **ChatGPT** and a model your
   subscription includes.

### Anthropic (Claude)

```emacs-lisp
(setq gptel-backend (gptel-make-anthropic "Claude"
                      :stream t
                      :key (getenv "ANTHROPIC_API_KEY"))
      gptel-model 'claude-sonnet-4-6)
```

### Local Ollama

```emacs-lisp
(setq gptel-backend (gptel-make-ollama "Ollama"
                      :host "localhost:11434"
                      :stream t
                      :models '(llama3.1:8b qwen2.5-coder:7b))
      gptel-model 'qwen2.5-coder:7b)
```

See the [gptel README](https://github.com/karthink/gptel) for
backend-specific options and the full list of supported providers.

## Tips

- `auth-source` is supported for API keys — pass
  `:key 'gptel-api-key-from-auth-source` or use a function — so you
  don't have to keep the key in environment variables.
- `gptel-add` (available from the transient menu) lets you attach
  buffers, regions, or files to the chat context.
- For agentic editing workflows, take a look at
  [aidermacs](https://github.com/MatthewZMD/aidermacs) — it's not
  bundled here but pairs naturally with this module.
