# Helpers for the test scripts. Tests run against throwaway home directories
# and never modify the real one.
# shellcheck shell=bash

set -uo pipefail
unset CDPATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd -P)"
REAL_HOME="$HOME"
TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/dev-setup-test.XXXXXX")"
TEST_TMP="$(cd "$TEST_TMP" && pwd -P)"
trap 'rm -rf "$TEST_TMP"' EXIT

# mise installs are shared with the invoking user, so tests reuse tools that
# are already installed instead of downloading them into every throwaway home.
TEST_MISE_DATA_DIR="${DEV_SETUP_TEST_MISE_DATA_DIR:-$REAL_HOME/.local/share/mise}"
# A local Bash-it checkout makes cloning fast and offline when it exists.
if git -C "$REAL_HOME/.bash-it" rev-parse --git-dir >/dev/null 2>&1; then
  export BASH_IT_REPO_URL="${BASH_IT_REPO_URL:-$REAL_HOME/.bash-it}"
fi

# The Bash that login shells use on this platform.
# shellcheck disable=SC2034 # used by the test scripts
case "$(uname -s)" in
Darwin) TEST_BASH="$(brew --prefix 2>/dev/null || echo /opt/homebrew)/bin/bash" ;;
*) TEST_BASH=/bin/bash ;;
esac

failures=0
passes=0

pass() {
  passes=$((passes + 1))
  printf 'ok - %s\n' "$1"
}

fail() {
  failures=$((failures + 1))
  printf 'not ok - %s\n' "$1"
  shift
  if (($# > 0)); then printf '    %s\n' "$@"; fi
}

assert_eq() { # description expected actual
  if [[ "$2" == "$3" ]]; then pass "$1"; else fail "$1" "expected: $2" "actual:   $3"; fi
}

assert_contains() { # description haystack needle
  if [[ "$2" == *"$3"* ]]; then pass "$1"; else fail "$1" "missing: $3" "in: ${2:0:600}"; fi
}

assert_not_contains() { # description haystack needle
  if [[ "$2" != *"$3"* ]]; then pass "$1"; else fail "$1" "unexpected: $3"; fi
}

assert_status() { # description expected-status command...
  local description="$1" expected="$2" status
  shift 2
  "$@" >"$TEST_TMP/last.out" 2>&1
  status=$?
  if [[ "$status" == "$expected" ]]; then
    pass "$description"
  else
    fail "$description" "exit status $status, expected $expected" "$(tail -n 15 "$TEST_TMP/last.out")"
  fi
}

last_output() { cat "$TEST_TMP/last.out"; }

# A fresh, empty home directory that shares mise installs with the real one.
new_home() {
  local home
  home="$(mktemp -d "$TEST_TMP/home.XXXXXX")"
  mkdir -p "$home/.local/share"
  mkdir -p "$TEST_MISE_DATA_DIR"
  ln -s "$TEST_MISE_DATA_DIR" "$home/.local/share/mise"
  printf '%s\n' "$home"
}

# Run a command with HOME pointing at a throwaway home and a minimal
# environment, the way a new terminal or agent would start.
in_home() { # home command...
  local home="$1"
  shift
  env -i HOME="$home" USER="$(id -un)" TERM=xterm-256color \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin \
    ${BASH_IT_REPO_URL:+BASH_IT_REPO_URL="$BASH_IT_REPO_URL"} \
    ${GITHUB_TOKEN:+GITHUB_TOKEN="$GITHUB_TOKEN"} \
    "$@"
}

# Run script/reconcile for the given steps in a throwaway home. The
# packages and services steps change the machine itself and are not run here.
reconcile_in() { # home step...
  local home="$1"
  shift
  in_home "$home" "$ROOT/script/reconcile" "$@"
}

finish() {
  printf '\n%d passed, %d failed\n' "$passes" "$failures"
  ((failures == 0))
}
