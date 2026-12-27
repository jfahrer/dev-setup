# Agent integrations that Rex, Leaf and Workmux install themselves, rerun on
# every reconcile so they follow the locked tool versions:
#
# - Rex's skill and session hooks for Claude Code and Codex (agents know they
#   run in Rex, report their status, and can be resumed). Agents don't rename
#   their session: sessions are named after their directory or worktree;
# - Leaf's plan-review hooks and skills (plans open in Leaf before an agent
#   builds) for the agents it finds;
# - Leaf's Rex plugin (command palette actions), written outside this
#   repository and loaded by dotfiles/config/rex/init.lua;
# - terminal-browser's agent skill (Leaf's browser), linked into the agents'
#   skill directories;
# - Workmux's status-tracking hooks and skills (merge, worktree, coordinator,
#   ...) for the agents it finds. Its skills ship inside the binary, so the
#   rerun after an upgrade refreshes them.
#
# The files they write (~/.claude/settings.json, ~/.codex/hooks.json, skills in
# ~/.claude/skills, ~/.codex/skills and ~/.agents/skills; terminal-browser also
# turns on terminal images in VS Code-style editors' settings.json, where
# installed; Workmux also writes OpenCode's and pi's config) are machine-local;
# the tools only change what they manage and leave everything else in those
# files alone.
# Leaf's hooks name the versioned Leaf binary, so `leaf agent setup` runs again
# after an upgrade (Codex then asks to trust its changed hook once).
#
# The step also merges the agent settings this repository owns into the same
# files: agents/claude/settings.json into ~/.claude/settings.json (objects key
# by key, anything else replaced; jq) and agents/codex/config.toml into
# ~/.codex/config.toml (the same, yq). The agents and the tools above write
# those files too, so they can't be links. A key set here wins over a change
# made in the agent at the next reconcile; remove it here to manage it by hand.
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

agents_claude_settings() {
  printf '%s\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
}

agents_codex_config() {
  printf '%s\n' "${CODEX_HOME:-$HOME/.codex}/config.toml"
}

# Claude Code's settings already hold ours.
agents_claude_settings_current() {
  local file
  file="$(agents_claude_settings)"
  [[ -s "$file" ]] &&
    agents_run jq -e --slurpfile ours "$DEV_SETUP_ROOT/agents/claude/settings.json" \
      '. == (. * $ours[0])' "$file" >/dev/null 2>&1
}

agents_claude_settings_apply() {
  local file merged
  file="$(agents_claude_settings)"
  if agents_claude_settings_current; then
    info "Claude Code's settings are current"
    return 0
  fi
  if [[ -s "$file" ]]; then
    merged="$(agents_run jq --slurpfile ours "$DEV_SETUP_ROOT/agents/claude/settings.json" \
      '. * $ours[0]' "$file")" || {
      warn "$file is not valid JSON; leaving it alone (agents/claude/settings.json not applied)."
      return 0
    }
  else
    merged="$(cat "$DEV_SETUP_ROOT/agents/claude/settings.json")"
  fi
  mkdir -p "$(dirname "$file")"
  # Rewrite in place, keeping the file's mode.
  printf '%s\n' "$merged" >"$file"
  info "Merged agents/claude/settings.json into $file"
}

# Codex's config.toml merged with ours, as TOML or as JSON with sorted keys
# (for comparing). yq parses and writes the TOML: tables merge key by key,
# any other value, arrays included, is replaced, as in Claude Code's JSON.
# The file's comments and other entries are kept. Ours goes in as JSON, so
# its comments stay in this repository.
agents_codex_merge() { # toml|json
  local file ours
  file="$(agents_codex_config)"
  [[ -s "$file" ]] || file=/dev/null
  ours="$(agents_toml_json "$DEV_SETUP_ROOT/agents/codex/config.toml")" || return 1
  if [[ "$1" == json ]]; then
    OURS="$ours" agents_run yq -p toml -o json -I0 '. * (strenv(OURS) | from_json) | sort_keys(..)' "$file"
  else
    OURS="$ours" agents_run yq -p toml -o toml '. * (strenv(OURS) | from_json)' "$file"
  fi
}

# A TOML file's content as JSON with sorted keys.
agents_toml_json() {
  agents_run yq -p toml -o json -I0 'sort_keys(..)' "$1"
}

agents_codex_config_current() {
  local file current merged
  file="$(agents_codex_config)"
  [[ -s "$file" ]] &&
    current="$(agents_toml_json "$file" 2>/dev/null)" &&
    merged="$(agents_codex_merge json 2>/dev/null)" &&
    [[ "$current" == "$merged" ]]
}

agents_codex_config_apply() {
  local file merged rendered
  file="$(agents_codex_config)"
  if agents_codex_config_current; then
    info "Codex's settings are current"
    return 0
  fi
  if ! merged="$(agents_codex_merge json)" || ! rendered="$(agents_codex_merge toml)"; then
    warn "$file could not be read as TOML; leaving it alone (agents/codex/config.toml not applied)."
    return 0
  fi
  # The TOML yq writes must read back as the merged settings.
  if [[ "$(agents_toml_json - <<<"$rendered")" != "$merged" ]]; then
    warn "yq's TOML for $file does not read back as the merged settings; leaving it alone."
    return 0
  fi
  mkdir -p "$(dirname "$file")"
  # Rewrite in place, keeping the file's mode; Codex creates it private.
  (umask 077 && printf '%s\n' "$rendered" >"$file")
  info "Merged agents/codex/config.toml into $file"
}

agents_settings_apply() {
  agents_claude_settings_apply
  agents_codex_config_apply
}

agents_settings_in_sync() {
  local ok=0
  if ! agents_claude_settings_current; then
    info "  $(agents_claude_settings) lacks agents/claude/settings.json" >&2
    ok=1
  fi
  if ! agents_codex_config_current; then
    info "  $(agents_codex_config) lacks agents/codex/config.toml" >&2
    ok=1
  fi
  return "$ok"
}

# The changes `leaf agent setup` would make, one per line.
agents_leaf_pending() {
  agents_run "$1" agent setup --dry-run | grep -E '^  (add|update) ' || true
}

# terminal-browser links its skill at the versioned path of its install, and
# sets up again by itself on its first command after the version changes;
# until then an upgrade would leave the links pointing at the removed version.
# Its marker records the version it last set up for: without it, the next
# command (`ls`, which starts nothing) sets up without the question
# `terminal-browser setup` asks on the terminal. A declined skill
# (skills-choice "no") stays declined.
agents_terminal_browser_state() {
  local state="${XDG_STATE_HOME:-}"
  [[ "$state" == /* ]] || state="$HOME/.local/state"
  printf '%s\n' "$state/terminal-browser"
}

agents_terminal_browser_root() {
  local bin
  bin="$(run_mise which terminal-browser 2>/dev/null)" || return 1
  dirname "$(dirname "$bin")"
}

agents_terminal_browser_current() {
  [[ "$(cat "$(agents_terminal_browser_state)/skills-choice" 2>/dev/null)" == no ]] ||
    [[ "$(readlink "$HOME/.claude/skills/terminal-browser" 2>/dev/null)" == "$1/skills/default/terminal-browser" ]]
}

agents_terminal_browser_apply() {
  local root
  root="$(agents_terminal_browser_root)" || {
    warn "terminal-browser is not installed (mise); skipping its agent skill."
    return 0
  }
  if agents_terminal_browser_current "$root"; then
    info "terminal-browser's agent skill is current"
    return 0
  fi
  rm -f "$(agents_terminal_browser_state)/setup-version"
  agents_run "$root/bin/terminal-browser" ls >/dev/null 2>&1 || true
  agents_terminal_browser_current "$root" ||
    warn "terminal-browser did not link its agent skill; run \`terminal-browser setup\`."
}

agents_apply() {
  local leaf
  agents_settings_apply

  if command -v rex >/dev/null 2>&1; then
    agents_run rex skill setup --agent claude --agent codex --session-naming=false
  else
    warn "rex is not installed; skipping Rex's agent setup."
  fi

  agents_terminal_browser_apply
  agents_workmux_apply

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

# `workmux setup --yes` is idempotent and reports what is already current. It
# also replaces locally modified copies of its bundled skills.
agents_workmux_apply() {
  local workmux
  workmux="$(run_mise which workmux 2>/dev/null)" || {
    warn "workmux is not installed (mise); skipping Workmux's agent setup."
    return 0
  }
  if agents_run "$workmux" setup --yes >/dev/null; then
    info "Workmux's agent hooks and skills are current"
  else
    warn "workmux setup failed; Workmux's agent status and skills may be missing."
  fi
}

# Workmux has no dry run: check for its Claude Code hook and skill.
agents_workmux_current() {
  [[ -s "$HOME/.claude/skills/workmux/SKILL.md" ]] &&
    grep -qF 'workmux set-window-status' "$HOME/.claude/settings.json" 2>/dev/null
}

# Leaf's Rex plugin was installed by this Leaf: the loader it writes next to
# the plugin names the binary that installed it.
agents_leaf_rex_current() {
  local dir
  dir="$(agents_leaf_rex_dir)"
  [[ -s "$dir/plugins/leaf/init.lua" ]] && grep -qF "\"$1\"" "$dir/init.lua" 2>/dev/null
}

agents_in_sync() {
  local leaf root ok=0
  agents_settings_in_sync || ok=1
  if root="$(agents_terminal_browser_root)"; then
    if ! MISE_TOOL_INSTALL_PATH="$root" "$DEV_SETUP_ROOT/sandbox/terminal-browser-postinstall" --check; then
      info "  terminal-browser's launcher lacks the sandbox adjustments" >&2
      ok=1
    fi
    if ! agents_terminal_browser_current "$root"; then
      info "  terminal-browser's agent skill is missing or from another version" >&2
      ok=1
    fi
  fi
  if command -v rex >/dev/null 2>&1 && [[ ! -s "$HOME/.claude/skills/rex/SKILL.md" ]]; then
    info "  Rex skill not installed for Claude Code" >&2
    ok=1
  fi
  if run_mise which workmux >/dev/null 2>&1 && ! agents_workmux_current; then
    info "  Workmux's hooks or skill not installed for Claude Code" >&2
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
