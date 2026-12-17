# mise: install the approved (locked) global toolchain.
# shellcheck shell=bash

MISE_LOCKFILE="$DEV_SETUP_DOTFILES/config/mise/mise.lock"

mise_require() {
  command -v mise >/dev/null 2>&1 || die "mise is not installed. Install it in ~/.local/bin or run script/bootstrap on a machine you administer."
}

# Install exactly the versions recorded in mise.lock. --locked refuses tools
# that have no lockfile entry for this platform instead of resolving them anew.
mise_apply() {
  mise_require
  run_mise install --locked
  rex_reload_config
}

mise_missing_tools() {
  run_mise ls --current --missing 2>/dev/null || true
}

mise_in_sync() {
  local missing
  missing="$(mise_missing_tools)"
  if [[ -n "$missing" ]]; then
    printf '%s\n' "$missing" | sed 's/^/  not installed: /' >&2
    return 1
  fi
}

mise_lockfile_linked() {
  [[ "$(readlink "$HOME/.config/mise/mise.lock" 2>/dev/null)" == "$MISE_LOCKFILE" ]]
}

# dotfiles/config/rex/init.lua names the Codex binaries mise installed, so that
# Rex trusts their reports for resuming after a restart: have a running Rex
# server read it again. Never starts one.
rex_reload_config() {
  command -v rex >/dev/null 2>&1 || return 0
  (cd "$HOME" && rex --autostart=false config reload >/dev/null 2>&1) || true
}
