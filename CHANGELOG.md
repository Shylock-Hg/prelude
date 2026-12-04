<!-- markdownlint-disable MD013 MD024 -->

# Change log

## master (unreleased)

### New features

- [#66](https://forgejo.shylockhg.me/shylock/prelude/issues/66): Add lazy Pilish support and the `M-x pi` alias in the personal configuration, install the Pi CLI automatically when missing, and document [CLI setup](docs/pilish.md).

- [#48](https://forgejo.shylockhg.me/shylock/prelude/issues/48): Add gt.el support with `my/translate-en2zh-selected` and `my/translate-zh2en-selected` for region and Evil visual selections.

- [#62](https://forgejo.shylockhg.me/shylock/prelude/issues/62): Show gt.el translation results in a popup childframe via `posframe` instead of opening a new buffer, using colors from the active theme with a subtle contrasting tint.

- [#45](https://forgejo.shylockhg.me/shylock/prelude/issues/45): Resolve selected relative file paths against the live Eat shell directory on Linux, with buffer directory tracking as a fallback.
- [#43](https://forgejo.shylockhg.me/shylock/prelude/issues/43): Add TLA+ support with `tla-ts-mode` tree-sitter highlighting and Eglot LSP integration.
- [#40](https://forgejo.shylockhg.me/shylock/prelude/issues/40): Configure the `forge` package to support the `forgejo.shylockhg.me` Forgejo instance.
- [#36](https://forgejo.shylockhg.me/shylock/prelude/issues/36): Make `clear` erase Eat scrollback using a private terminfo database.
- [PR 1432](https://github.com/bbatsov/prelude/pull/1432): Allow directories of custom Emacs Lisp files in `personal/preload`.
- Enable `org-habits`.
- Neatly track `TODO` state changes in a drawer (LOGBOOK), thereby improving readability.
- Add a module to enable Literate Programming (`prelude-literal-programming.el`).
- Add a Racket module.
- Add a Lua module.
- Auto-install `racket-mode` if needed.
- Add a F# module.
- Auto-install `use-package`.
- Add `prelude-vertico` module. Vertico a simpler alternative to `ivy-mode` and supersedes Selectrum.
- [#1421](https://github.com/bbatsov/prelude/issues/1421): Make it possible to configure the TypeScript format action using `prelude-ts-format-action`.
- [#1354](https://github.com/bbatsov/prelude/issues/1354): Remove default `C--` and `C-+` keybindings to increase/decrease the font size.
- Add `prelude-projectile` user option, allowing Projectile integration to be disabled.
- Add `prelude-hippie-expand` user option, allowing hippie-expand support to be disabled.

### Changes

- Remove redundant addition to `auto-mode-alist` for Markdown
  (note: this reverts the default to `markdown-mode` instead of `gfm-mode`).
- Bind all essential `avy` commands to their recommended keybindings.
- Remove `company-lsp`.
- Replace `yank-pop` key-binding to `counse-yank-pop` for `ivy-mode`.
- The keybinding for `proced` is now enabled unconditionally.
- Replace prelude-go backend with `lsp` instead of unmaintained tools.
- Use `rust-analyzer` as language server for prelude-rust and provide nicer syntax highlighting with `tree-sitter`.
- Use `js2-mode` for Node.js specific `.cjs` and `.mjs` extensions.
- Add `prelude-undo-tree` custom variable: allows user disable
  undo-tree integration. Enabled by default to maintain backward-compatibility.

### Bugs fixed

- [#81](https://forgejo.shylockhg.me/shylock/prelude/issues/81): Keep the Treemacs sidebar full-height when opening Eat and other bottom popups, including Magit's diff menu.

- [#78](https://forgejo.shylockhg.me/shylock/prelude/issues/78): Use `h`/`l` for horizontal movement in Magit buffers, including diff buffers, while keeping the original help, log and log-refresh commands on `H`, `L` and `C-l`.

- Make Eat terminfo visible to GPG pinentry so signed Git commits can prompt for a passphrase from Eat.

- Resolve Company child-frame keystrokes in the personal configuration after
  command redirection, preventing `u` from invoking Evil undo while inserting text.

- [#52](https://forgejo.shylockhg.me/shylock/prelude/issues/52): Enable shell integration automatically for Eat Bash and Zsh sessions, preserving user startup files, and make forward deletion and append-to-input-end work with Zsh's default editor.

- [#52](https://forgejo.shylockhg.me/shylock/prelude/issues/52): Synchronize Evil insertion and characterwise deletion with the shell cursor in Eat buffers, including consecutive edits, wide characters, prompt boundary protection through shell integration, and delete-register semantics.

- [PR 1433](https://github.com/bbatsov/prelude/pull/1433): Remove a duplicate `when` call in `modules/prelude-helm-everywhere.el` causing an emacs init error when `prelude-helm-everywhere` is enabled.
- Fix `company` still being visible in the mode line.
- [#1335](https://github.com/bbatsov/prelude/issues/1335): Workaround
  for `which-key` bug causing display issues in clients to `emacs --daemon`.
- Fix **Edit on GitHub** link in ReadTheDocs site.
- Fix fall back to sample `prelude-modules.el` not working if user has installed to non-default location.
- Stop requiring `helm-config` since upstream has removed the module.
- Require `typescript-mode` using `prelude-require-packages` to avoid error upon inclusion in `personal/prelude-modules.el`.
- Turn off `super-save` in `rust-mode` to prevent severe hangs during autocomplete.
- Update `prelude-dart.el` to use `lsp-dart-dap-setup` instead of deprecated `dap-dart-setup` function.

## 1.1.0 (2021-02-14)

### New features

- Enable `nlinum-mode` or `display-line-numbers-mode` by default. Can be disabled by setting `prelude-minimalistic-ui` to `t`.
- Enable site-wide installation for Prelude.
- Auto-installs `julia-mode` if needed.
- Auto-install `adoc-mode` for AsciiDoc files.
- Add the `ag` package. It provides a nice alternative to `grep` and has nice Projectile integration.
- Added additional configuration modules for WSL (`prelude-wsl`) and Windows (`prelude-windows`).
- Add `prelude-selectrum` module. Selectrum a simpler alternative to `ivy-mode`.

### Changes

- [#1292](https://github.com/bbatsov/prelude/issues/1292): Add `prelude-python-mode-set-encoding-automatically` defcustom inn `prelude-python.el` module with nil default value.
- [#1278](https://github.com/bbatsov/prelude/issues/1278): Don't disable `menu-bar-mode` unless `prelude-minimalistic-ui` is enabled.
- [#1277](https://github.com/bbatsov/prelude/issues/1277): Make it possible to disable the creation of `Super`-based keybindings via `prelude-super-keybindings`.
- Removed deprecated alias `prelude-ensure-module-deps`.
- Remove `prelude-fullscreen`, as these days people can use `toggle-frame-fullscreen` instead. (it was introduced in Emacs 24.4)
- Removed `beacon-mode`.
- Added `transient/` to `.gitignore`.
- Fallback to `sample/prelude-modules.el` in the absence of a `prelude-modules.el` in one's personal folder.
- [Ruby] Don't auto-insert coding comments.
- Hide (via `diminish`) `editorconfig-mode`, `super-save`, `company`, `abbrev` and `ivy` in the modeline.
- Use `lsp-workspace-restart` function instead of deprecated `lsp-restart-workspace`.
- Bind all online search commands under `C-c C-/` to avoid a conflict with `counsel-git` or `magit-file-dispatch`.
- Bound `magit-file-mode` to `C-c g` (it's also bound to `C-c M-g` if you decide to utilize this keybinding for something else.
- Added `.cache/` and `lsp-session*` to `.gitignore`. These are generated by `lsp`.

### Bugs fixed

- [#1445](https://github.com/bbatsov/prelude/issues/1445): prelude-rust fails to load due to tree-sitter dependency issue
- [#1302](https://github.com/bbatsov/prelude/issues/1302): `C-a` should be bound to `org-beginning-of-line` in org-mode buffers.

## 1.0.0 (2020-09-15)

Initial "stable" release after 9 years of development.
