#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
# Cache pinned dependencies outside the checkout.
deps_dir=${PRELUDE_TEST_DEPS_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/prelude/test-dependencies}
mkdir -p "$deps_dir"
deps_dir=$(cd "$deps_dir" && pwd)
while read -r name source revision; do
  if [ "$name" = eat ]; then
    eat_url=$source
    eat_sha256=$revision
    continue
  fi
  destination="$deps_dir/$name/$revision"
  if [ ! -d "$destination/.git" ]; then
    mkdir -p "$deps_dir/$name"
    stage=$(mktemp -d "$deps_dir/$name/.fetch-XXXXXX")
    trap 'rm -rf "$stage"' EXIT HUP INT TERM
    git init -q "$stage"
    git -C "$stage" fetch --quiet --depth=1 "$source" "$revision"
    git -C "$stage" checkout --quiet --detach FETCH_HEAD
    test "$(git -C "$stage" rev-parse HEAD)" = "$revision"
    mv "$stage" "$destination"
    trap - EXIT HUP INT TERM
  fi
  test "$(git -C "$destination" rev-parse HEAD)" = "$revision"
done < test/dependencies.txt

# CI installs Eat when loading Prelude.  On a clean checkout, use the
# same NonGNU ELPA release and verify the archive before extracting it.
eat_archive=${eat_url##*/}
eat_dir=${PRELUDE_EAT_DIR:-${PRELUDE_ELPA_DIR:-elpa}/${eat_archive%.tar}}
if [ -z "${PRELUDE_EAT_DIR:-}" ] && [ ! -f "$eat_dir/eat.el" ]; then
  archive="$deps_dir/$eat_archive"
  stage=$(mktemp -d "$deps_dir/.eat-XXXXXX")
  trap 'rm -rf "$stage"' EXIT HUP INT TERM
  if [ ! -f "$archive" ]; then
    archive="$stage/$eat_archive"
    curl -fsS "$eat_url" -o "$archive"
  fi
  printf '%s  %s\n' "$eat_sha256" "$archive" | sha256sum -c -
  tar -xf "$archive" -C "$stage"
  eat_dir="$stage/${eat_archive%.tar}"
  if [ -f "$stage/$eat_archive" ]; then
    mv "$archive" "$deps_dir/"
  fi
fi
if [ ! -f "$eat_dir/eat.el" ]; then
  echo "Missing eat.el in $eat_dir" >&2
  exit 1
fi

dependency_path() {
  revision=$(awk -v name="$1" '$1 == name {print $3}' test/dependencies.txt)
  printf '%s/%s/%s\n' "$deps_dir" "$1" "$revision"
}
evil_dir=${PRELUDE_EVIL_DIR:-$(dependency_path evil)}
goto_chg_dir=$(dependency_path goto-chg)

emacs --batch -Q -L "$evil_dir" -L "$goto_chg_dir" -L personal \
  -l test/my-utils-test.el \
  -l test/my-vendor-test.el \
  -f ert-run-tests-batch-and-exit

PRELUDE_EVIL_DIR="$evil_dir" PRELUDE_EAT_DIR="$eat_dir" \
PRELUDE_GOTO_CHG_DIR="$goto_chg_dir" \
  emacs --batch -Q \
    -l test/my-eat-test-bootstrap.el \
    -l test/my-eat-test.el \
    -f ert-run-tests-batch-and-exit

emacs --batch -Q -L personal -L "$(dependency_path gt)" -L "$(dependency_path pdd)" \
  -l test/my-translate-test.el \
  -f ert-run-tests-batch-and-exit

run_theme_test() {
  emacs --batch -Q -L core -L personal -L personal/preload \
    -L "$(dependency_path modus-themes)" \
    -L "$(dependency_path ef-themes)" \
    -l test/my-theme-test.el \
    --eval "(ert-run-tests-batch-and-exit '$1)"
}
run_theme_test my-theme-test-startup-enables-modus-operandi-deuteranopia
run_theme_test my-theme-test-startup-honors-nil-theme-override
run_theme_test my-theme-test-startup-honors-named-theme-override
run_theme_test my-theme-test-startup-honors-installed-ef-theme-override

emacs --batch -Q -L personal \
  -l test/my-language-config-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -L core -L personal \
  -l test/my-lean-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -L core -L personal \
  -l test/my-ocaml-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -L personal \
  -l test/my-pilish-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -L personal \
  -l test/my-evil-magit-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -L personal -L "$eat_dir" \
  -l test/my-treemacs-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -l test/my-startup-profile-test.el \
  -f ert-run-tests-batch-and-exit

emacs --batch -Q -l test/my-gptel-test.el \
  -f ert-run-tests-batch-and-exit
