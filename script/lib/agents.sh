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
#
# Leaf's hooks name the versioned path of the Leaf binary that set them up.
# They are pointed at ~/bin/leaf-global instead (dotfiles/bin), which runs the
# locked Leaf, so they survive upgrades and Codex keeps trusting its hook. Leaf
# would point them back on every run, so `leaf agent setup` runs only when it
# has something else to change (new skills after an upgrade, a missing hook).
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

agents_leaf_shim() {
  printf '%s\n' "$HOME/bin/leaf-global"
}

# The changes `leaf agent setup` would make, one per line, apart from pointing
# a hook that already runs the shim back at the versioned binary.
agents_leaf_pending() {
  local leaf="$1" shim line verb rest file
  shim="$(agents_leaf_shim)"
  agents_run "$leaf" agent setup --dry-run | while IFS= read -r line; do
    [[ "$line" =~ ^\ \ (add|update)\ +(.*)$ ]] || continue
    verb="${BASH_REMATCH[1]}" rest="${BASH_REMATCH[2]}"
    if [[ "$verb" == update && "$rest" == *" (the plan hook)" ]]; then
      file="${rest% (the plan hook)}"
      file="${file/#\~/$HOME}"
      grep -qF "$shim" "$file" 2>/dev/null && continue
    fi
    printf '%s\n' "$line"
  done
}

AGENTS_LEAF_HOOK_FILES=(.claude/settings.json .codex/hooks.json .pi/agent/extensions/leaf-margin.ts)

# The hook files that still name Leaf binary $1 instead of the shim.
agents_leaf_unshimmed() {
  local file
  for file in "${AGENTS_LEAF_HOOK_FILES[@]}"; do
    file="$HOME/$file"
    if [[ -f "$file" ]] && grep -qF "$1" "$file"; then
      printf '%s\n' "$file"
    fi
  done
}

# Replace the versioned Leaf path with the shim in the files Leaf's setup
# writes hooks into, keeping their permissions.
agents_leaf_use_shim() {
  local leaf="$1" shim file content
  shim="$(agents_leaf_shim)"
  while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    content="$(<"$file")"
    printf '%s\n' "${content//"$leaf"/"$shim"}" >"$file"
    info "Leaf's hook in ${file/#"$HOME"/\~} runs ~/bin/leaf-global"
  done <<<"$(agents_leaf_unshimmed "$leaf")"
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
  agents_leaf_use_shim "$leaf"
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
    if [[ -n "$(agents_leaf_unshimmed "$leaf")" ]]; then
      info "  Leaf's hooks name its versioned binary instead of ~/bin/leaf-global" >&2
      ok=1
    fi
    if command -v rex >/dev/null 2>&1 && ! agents_leaf_rex_current "$leaf"; then
      info "  Leaf's Rex plugin is missing or from another Leaf" >&2
      ok=1
    fi
  fi
  return "$ok"
}
