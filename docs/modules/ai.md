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

### ChatGPT subscription

The bundled `personal/my-gptel.el` defaults to **ChatGPT** and selects the
first visible model in `~/.codex/models_cache.json` at startup. If you set
`CODEX_HOME`, Prelude reads `models_cache.json` from that directory.
Run `M-x my-gptel-refresh-models` after Codex updates the cache to reload
the list without changing your selection. A missing, invalid or empty
cache leaves the previous list in place, initially gptel's OAuth defaults.
Older gptel versions without OAuth support fall back to **OpenRouter**.

If you use only `prelude-ai`, add
`(gptel-make-openai-oauth "ChatGPT")` to your personal config.
If that function is missing, upgrade gptel and restart Emacs.

1. Run `M-x gptel-openai-oauth-login` and sign in with your ChatGPT
   account in the browser. For Emacs over SSH, set
   `gptel-openai-oauth-login-method` to `device` before signing in.
2. Use `M-x gptel-menu` to change models or select **ChatGPT** if
   you use only `prelude-ai`. Choose a model your subscription includes.

### Anthropic (Claude)

```emacs-lisp
(setq gptel-backend (gptel-make-anthropic "Claude"
                      :stream t
                      :key (getenv "ANTHROPIC_API_KEY"))
      gptel-model 'claude-sonnet-4-6)
```

### OpenAI

Set the `OPENAI_API_KEY` environment variable and add the following to
your personal config to register the **OpenAI** API backend. This keeps
**ChatGPT** as the startup default.

```emacs-lisp
(setq gptel-api-key (getenv "OPENAI_API_KEY"))
(gptel-make-openai "OpenAI" :key 'gptel-api-key :stream t)
```

After loading the config, run `M-x gptel-menu` and choose `OpenAI:gpt-4o`.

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
