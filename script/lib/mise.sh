# mise: install the approved (locked) global toolchain and approve upgrades.
# shellcheck shell=bash

MISE_LOCKFILE="$DEV_SETUP_DOTFILES/config/mise/mise.lock"
# Platforms whose checksums every lockfile update must carry.
MISE_LOCK_PLATFORMS="macos-arm64,linux-x64,linux-arm64"

mise_require() {
  command -v mise >/dev/null 2>&1 || die "mise is not installed (run script/bootstrap)."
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

# Resolve newer versions within each specifier, record them in mise.lock for
# every supported platform, and install them (including an edited exact pin,
# which `mise upgrade` does not install). The lockfile only contains tools
# from the configuration files this machine loads, so upgrades are approved
# on the Mac, which loads all of them.
mise_upgrade() {
  mise_require
  mise_lockfile_linked || die "$HOME/.config/mise/mise.lock is not linked to $MISE_LOCKFILE (run script/reconcile)."
  run_mise upgrade
  run_mise lock --global --platform "$MISE_LOCK_PLATFORMS"
  run_mise install --locked
  rex_reload_config
}

# dotfiles/config/rex/init.lua names the Codex binaries mise installed, so that
# Rex trusts their reports for resuming after a restart: have a running Rex
# server read it again. Never starts one.
rex_reload_config() {
  command -v rex >/dev/null 2>&1 || return 0
  (cd "$HOME" && rex --autostart=false config reload >/dev/null 2>&1) || true
}
