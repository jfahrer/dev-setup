# Agent integrations that Rex and Leaf install themselves, rerun on every
# reconcile so they follow the locked tool versions:
#
# - Rex's skill and session hooks for Claude Code and Codex (agents know they
#   run in Rex, report their status, and can be resumed). Agents don't rename
#   their session: sessions are named after their directory or worktree;
# - Leaf's plan-review hooks and skills (plans open in Leaf before an agent
#   builds) for the agents it finds;
# - Leaf's Rex plugin (command palette actions), written outside this
#   repository and loaded by dotfiles/config/rex/init.lua.
#
# The files they write (~/.claude/settings.json, ~/.codex/hooks.json, skills in
# ~/.claude/skills and ~/.agents/skills) are machine-local; both tools only
# change what they manage and leave everything else in those files alone.
# Leaf's hooks name the versioned Leaf binary, so `leaf agent setup` runs again
# after an upgrade (Codex then asks to trust its changed hook once).
# shellcheck shell=bash

agents_mise_shims() {
  printf '%s\n' "${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
}

# Where Leaf's Rex plugin is installed; dotfiles/config/rex/init.lua loads
# plugins/leaf/init.lua from here.
agents_leaf_rex_dir() {
  printf '%s\n' "${XDG_DATA_HOME:-$HOME/.local/share}/dev-setup/leaf-rex"
}

# Run a command from the home directory with the mise toolchain on PATH, so
# the setup commands find the agents, and never start a Rex server.
agents_run() {
  (cd "$HOME" && PATH="$(agents_mise_shims):$PATH" REX_AUTOSTART=0 "$@")
}

# The changes `leaf agent setup` would make, one per line.
agents_leaf_pending() {
  agents_run "$1" agent setup --dry-run | grep -E '^  (add|update) ' || true
}

agents_apply() {
  local leaf
  if command -v rex >/dev/null 2>&1; then
    agents_run rex skill setup --agent claude --agent codex --session-naming=false
  else
    warn "rex is not installed; skipping Rex's agent setup."
  fi

  leaf="$(run_mise which leaf 2>/dev/null)" || {
    warn "leaf is not installed (mise); skipping Leaf's agent setup."
    return 0
  }
  if [[ -n "$(agents_leaf_pending "$leaf")" ]]; then
    agents_run "$leaf" agent setup --yes
  else
    info "Leaf's agent hooks and skills are current"
  fi
  if command -v rex >/dev/null 2>&1 && ! agents_leaf_rex_current "$leaf"; then
    # `leaf rex install` also checks the config and asks a running Rex server
    # to reload its own; without a server it only says it couldn't.
    agents_run env REX_CONFIG="$(agents_leaf_rex_dir)/init.lua" "$leaf" rex install >/dev/null ||
      warn "leaf rex install failed; Leaf's Rex palette actions are missing."
  fi
}

# Leaf's Rex plugin was installed by this Leaf: the loader it writes next to
# the plugin names the binary that installed it.
agents_leaf_rex_current() {
  local dir
  dir="$(agents_leaf_rex_dir)"
  [[ -s "$dir/plugins/leaf/init.lua" ]] && grep -qF "\"$1\"" "$dir/init.lua" 2>/dev/null
}

agents_in_sync() {
  local leaf ok=0
  if command -v rex >/dev/null 2>&1 && [[ ! -s "$HOME/.claude/skills/rex/SKILL.md" ]]; then
    info "  Rex skill not installed for Claude Code" >&2
    ok=1
  fi
  if leaf="$(run_mise which leaf 2>/dev/null)"; then
    if [[ -n "$(agents_leaf_pending "$leaf")" ]]; then
      info "  Leaf's agent hooks or skills are missing or out of date" >&2
      ok=1
    fi
    if command -v rex >/dev/null 2>&1 && ! agents_leaf_rex_current "$leaf"; then
      info "  Leaf's Rex plugin is missing or from another Leaf" >&2
      ok=1
    fi
  fi
  return "$ok"
}
