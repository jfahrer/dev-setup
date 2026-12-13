# Shared setup for the lifecycle scripts in script/, macos/ and linux/.
# shellcheck shell=bash
#
# Provisioning must not trust the environment of whatever shell or directory
# it is started from: PATH is reset to system and package-manager locations,
# so ./bin binstubs, ~/bin and project-specific tool versions are never
# executed, and variables that make Bash or cd load extra code are cleared.

set -euo pipefail

# Scripts start with #!/bin/bash, an absolute path that PATH cannot redirect.
# On macOS that is Bash 3.2, so switch to Homebrew's Bash once it is installed.
# Only the steps of macos/bootstrap that run before Homebrew exists need to
# work with Bash 3.2.
if ((BASH_VERSINFO[0] < 5)); then
  for __dev_setup_bash in /opt/homebrew/bin/bash /usr/local/bin/bash; do
    if [[ -x "$__dev_setup_bash" ]]; then
      exec "$__dev_setup_bash" "$0" "$@"
    fi
  done
  unset __dev_setup_bash
fi

DEV_SETUP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." >/dev/null && pwd -P)"
# shellcheck disable=SC2034 # used by the scripts that source this file
DEV_SETUP_DOTFILES="$DEV_SETUP_ROOT/dotfiles"
# rcrc derives DOTFILES_DIRS from this, so a checkout outside ~/.dev-setup works.
export DEV_SETUP_DIR="$DEV_SETUP_ROOT"

PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/local/sbin:/usr/bin:/bin:/usr/sbin:/sbin"
export PATH
unset BASH_ENV ENV CDPATH GIT_DIR GIT_WORK_TREE
hash -r

progress() { printf '\n==> %s\n' "$*"; }
info() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

dev_setup_os() {
  case "$(uname -s)" in
  Darwin) echo macos ;;
  Linux) echo linux ;;
  *) echo unknown ;;
  esac
}

# Stop unless running on the given platform (macos or linux).
require_os() {
  local os
  os="$(dev_setup_os)"
  if [[ "$os" != "$1" ]]; then
    die "${0##*/} supports $1 only (this is $os)."
  fi
}

# Run a command as root (Linux provisioning).
as_root() {
  if [[ "$(id -u)" == 0 ]]; then "$@"; else sudo "$@"; fi
}

# Linux: warn when the running Rex server is older than the installed rex
# package. Never starts a server.
warn_stale_rex_server() {
  local installed running
  installed="$(dpkg-query -W -f '${Version}' rex 2>/dev/null)" || return 0
  running="$( (cd "$HOME" && rex --autostart=false server status --json 2>/dev/null) |
    sed -n 's/^ *"rex_version": *"\([^"]*\)".*/\1/p')" || true
  if [[ -n "$running" && "$running" != "$installed" ]]; then
    warn "the Rex server runs $running, but $installed is installed. Restart it when no agent is working; for a sandbox, on the Mac: sbx stop NAME && script/sandbox connect NAME."
  fi
}

# Run mise from the home directory so that a project's mise.toml in the
# current directory never influences provisioning.
run_mise() {
  (cd "$HOME" && mise "$@")
}

# Print "ok: ..." or "missing: ..." for verification and count failures.
DEV_SETUP_FAILURES=0
check() {
  local description="$1"
  shift
  if "$@" >/dev/null; then
    printf 'ok: %s\n' "$description"
  else
    printf 'missing: %s\n' "$description" >&2
    DEV_SETUP_FAILURES=$((DEV_SETUP_FAILURES + 1))
  fi
}
