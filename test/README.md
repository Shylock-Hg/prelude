# Personal configuration regression tests

## Magit horizontal movement

With Magit, Evil and Evil Collection installed, run the integration test from
the repository root:

```sh
PRELUDE_ELPA_DIR=/path/to/elpa \
  emacs --batch -Q -L personal -l test/my-evil-magit-test.el \
  -f ert-run-tests-batch-and-exit
```

The test loads the real `personal/my-evil-magit.el` with unrelated Prelude
modules stubbed. It checks that `h`/`l` move horizontally in Magit diff, status
and log buffers while the original help, log and log-refresh commands remain
available on `H`, `L` and `C-l`. When `PRELUDE_ELPA_DIR` is unset, the test uses
`elpa` in the checkout and is skipped if the packages are not installed.

## Company child-frame key dispatch

With Company (including `company-childframe`) and Evil installed,
run the popup command regression tests from the repository root:

```sh
emacs --batch -Q \
  --eval '(progn (require (quote package)) (package-initialize))' \
  -L personal -l test/my-company-test.el \
  -f ert-run-tests-batch-and-exit
```

The workaround lives in `personal/my-company.el`, which Prelude loads
through `personal/my-modules.el`. The startup regression loads that entrypoint
with unrelated modules stubbed, checks that Company remains unloaded, then
loads real `company-childframe` and verifies the advice is installed.
The dispatch tests use the real Company redirection hook and Evil keymaps,
with two windows standing in for the source and popup frames. They check
insert-mode typing, normal-mode undo, and popup scrolling without requiring
a display.

## Complete suite

Run the complete unit suite from a clean checkout:

```sh
test/run-unit-tests.sh
```

The runner uses the [dependency manifest](dependencies.txt) to pin Git commits
and the SHA-256 checksum of the Eat release archive. Sources are cached under
`${XDG_CACHE_HOME:-$HOME/.cache}/prelude/test-dependencies`; set
`PRELUDE_TEST_DEPS_DIR` to override this location. Later runs reuse the cache
without fetching.

For Eat, the runner uses `PRELUDE_EAT_DIR` if set, then looks for the pinned
release in `${PRELUDE_ELPA_DIR:-elpa}`, where CI installs it during startup.
If the release is missing, the runner downloads it from NonGNU ELPA with
`curl`, verifies it with `sha256sum` and extracts it with `tar`. It verifies
the cached archive again on every use.

The Treemacs and Magit integration tests use packages in
`elpa` or `PRELUDE_ELPA_DIR` and skip when those packages are missing.
GNU Emacs, Git, `sh`, `tic`, `infocmp`, and `clear` must be installed.
The graphical reader smoke still requires MuPDF and a graphical Emacs.

The active terminal configuration uses Eat (`personal/my-eat.el`). The older
vterm configuration (`personal/my-vterm.el`) is kept but no longer loaded
(issue #10), and its regression suite is retained so it can be re-enabled.

## Personal utilities and vendor cloning

The utility tests cover selected-file handling in `personal/my-utils.el`, and
the vendor tests cover clone staging and cleanup in `personal/my-vendor.el`.
They run offline: Git is stubbed in the vendor tests, and Evil is optional. The
two Evil integration tests in the utility suite are reported as skipped when
Evil is unavailable.

From the repository root, run:

```sh
emacs --batch -Q -L personal \
  -l test/my-utils-test.el \
  -l test/my-vendor-test.el \
  -f ert-run-tests-batch-and-exit
```

## Eat

The tests cover the Eat configuration in `personal/my-eat.el`: the toggle and
multi-session commands exist and are wired to the expected keys, `C-t` opens
Eat from ordinary buffers in Evil's normal state, and the toggle takes
precedence over a minor mode's normal-state binding. The toggle key is reserved
for Emacs inside Eat, and a real PTY survives toggling, opening several
sessions and running a shell command. The terminfo test checks that `clear`
emits the scrollback erase sequence and that a missing compiled entry is rebuilt.
It also verifies that external programs such as GPG pinentry can discover the
entries through `~/.terminfo`, which the configuration populates with links to
the compiled entries. Existing entries in the user database take precedence.

Evil `i`, `a`, `A`, `x`, `X`, counted deletion and change operators are
checked against a live Bash command, including its executed result. Regression
coverage includes insert-then-delete and delete-then-insert macros without
output waits, Backspace-then-type and Left-then-type macros, typing across the
right terminal edge, primary and continuation prompt protection, insertion
before wide characters, deletion of and across wide characters, prompt-
crossing ranges, and the yank and small-delete registers.

`my/eat-toggle`, `my/eat-new`, and Eat's own entry points automatically enable
shell integration for interactive Bash and Zsh, including login Zsh. Private
startup wrappers under `.cache/eat-shell/` load the user's `.bashrc` or Zsh
startup files before Eat integration. Existing shell files and Emacs's
environment are unchanged; Zsh's configured `ZDOTDIR` is preserved. The
startup tests exercise both session commands with temporary user configuration
and no manual integration command, then verify insertion, deletion and
executed results.

Restart existing terminal sessions after updating so they use these launchers.
Bash login shells, Zsh with startup files disabled, arbitrary shell command
expressions and other shells retain their configured launch command and need
shell integration configured separately. For a custom Bash launcher, put this
at the end of its startup file:

```sh
[ -n "$EAT_SHELL_INTEGRATION_DIR" ] && . "$EAT_SHELL_INTEGRATION_DIR/bash"
```

Edits support characterwise ranges after the known prompt on the terminal
cursor's buffer line. Prompt text, unknown input boundaries, scrollback and
linewise deletions report a user error. Returning to Insert state from
scrollback resumes at the live terminal cursor. Shell input drains queued
output until it is idle for at least 33 milliseconds (or Eat's configured
maximum latency), with a one-second cap during continuous output. This uses
the actual terminal response, allowing completion, history, kill/yank and
wrapped typing without predicting their contents. Explicit Evil cursor
movement and deletion wait up to one second for the shell's display to confirm
them; a timeout invalidates the input boundary until the next integrated
prompt. Eat line mode retains ordinary Emacs/Evil editing.

The suite needs GNU Emacs with Evil and Eat sources, plus `bash`, `sh`, `tic`,
`infocmp`, and `clear` on `PATH`. Zsh startup checks also run when `zsh` is
available (CI installs it).

From the repository root, set the package directories (each directory must
contain `eat.el`, `evil.el`, or `goto-chg.el`) and run:

```sh
PRELUDE_EVIL_DIR=/path/to/evil \
PRELUDE_EAT_DIR=/path/to/emacs-eat \
PRELUDE_GOTO_CHG_DIR=/path/to/goto-chg \
emacs --batch -Q \
  -l test/my-eat-test-bootstrap.el \
  -l test/my-eat-test.el \
  -f ert-run-tests-batch-and-exit
```

The bootstrap loads the personal configuration with package installation and
server startup stubbed. Verified with GNU Emacs 31.1, Evil 1.15.0 and Eat
0.9.4.

## vterm (disabled)

The vterm suite still exercises the extended-command cursor handling in
`personal/my-vterm.el`. It needs GNU Emacs with module support, Evil, a built
vterm native module, and `sh` plus `base64` on `PATH`.

From the repository root, set the package directories (each directory must
contain `evil.el` or `vterm.el`) and run:

```sh
PRELUDE_EVIL_DIR=/path/to/evil \
PRELUDE_VTERM_DIR=/path/to/emacs-libvterm \
emacs --batch -Q \
  -l test/my-vterm-test-bootstrap.el \
  -l test/my-vterm-test.el \
  -f ert-run-tests-batch-and-exit
```

The suite also enables `evil-mode` and verifies live-PTY cursor behavior;
the implementation itself does not depend on Evil. Verified with GNU Emacs
31.1, Evil 1.15.0 and vterm source revision
`6d715a93fa0e5182bc137d4db09f376e06938aa5`.

## Translation

`personal/my-translate.el` installs the MELPA packages `gt` and `posframe` at
startup. Select text, then run `M-x my/translate-en2zh-selected` or
`M-x my/translate-zh2en-selected`. Both commands also accept the last Evil
visual selection when invoked through the extended-command minibuffer.
Results appear in a gt popup childframe at point, so no new buffer or window
is opened; the childframe uses the active theme's default foreground and a
subtly tinted background so it stands out from the source buffer. The source
buffer stays intact and `q` closes the childframe.
Translation uses Google Translate and requires network access, with no API key.
Missing or whitespace-only selections produce a user error.

The regression tests use real gt taker, engine and render objects, but intercept
`gt-start` before network requests. They check both directions, region and Evil
marker selections, the popup posframe renderer and its theme colors and tint,
preservation of selected text, and invalid selections.
`test/run-unit-tests.sh` runs them using the pinned gt and pdd sources.
For a standalone run with gt and its pdd dependency on the load path:

```sh
emacs --batch -Q -L /path/to/gt.el -L /path/to/pdd.el -L personal \
  -l test/my-translate-test.el -f ert-run-tests-batch-and-exit
```

## Graphical document reader

Prelude installs `emureader` from GNU ELPA during interactive startup and builds
its native module when missing. The build requires a C compiler, GNU Make and
MuPDF development files (version 1.26 or later). On Linux the Makefile normally
finds MuPDF through `pkg-config`.

The previous checkout at `vendor/divyaranjan/emacs-reader` is unused and can
be removed after checking for local changes.

The graphical smoke test installs the package into a fresh package directory
with a mock legacy checkout on the load path and an existing build log buffer
pointing at a different directory. It verifies that Emacs builds and loads the
module from the ELPA package directory and opens a PDF fitted to the window
width. From the repository root, run:

```sh
xvfb-run -a -s '-screen 0 1280x1024x24' \
  emacs -Q --load .github/scripts/reader-gui-smoke.el
```

## Language configuration

The offline language tests check that loading tree-sitter configuration does
not clone or compile grammars, installed grammars are reused, and missing
ones are installed individually with retry after a failed build. CMake loads
this configuration directly instead of relying on Rust being loaded first.
To rebuild an existing grammar deliberately, use
`M-x treesit-install-language-grammar`.

Rust setup keeps its save-hook and formatting changes local to the buffer,
preserving executable-bit handling in other buffers, and enables snippets
idempotently. Package installation and language servers are stubbed in these
tests; no compiler or network connection is needed:

```sh
emacs --batch -Q -L personal -l test/my-language-config-test.el \
  -f ert-run-tests-batch-and-exit
```
