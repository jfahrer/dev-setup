# Bash-it as a pinned dependency: the revision lives in versions/bash-it and
# the enabled components in bash-it/components. Bash-it's own installer is
# never run, so it cannot replace the rcm-managed ~/.bash_profile.
# shellcheck shell=bash

BASH_IT_DIR="${BASH_IT_DIR:-$HOME/.bash-it}"
BASH_IT_REPO_URL="${BASH_IT_REPO_URL:-https://github.com/Bash-it/bash-it.git}"
BASH_IT_VERSION_FILE="$DEV_SETUP_ROOT/versions/bash-it"
BASH_IT_COMPONENTS_FILE="$DEV_SETUP_ROOT/bash-it/components"

bash_it_pinned_revision() {
  local revision
  revision="$(grep -Ev '^[[:space:]]*(#|$)' "$BASH_IT_VERSION_FILE" | head -n 1 | tr -d '[:space:]')"
  [[ "$revision" =~ ^[0-9a-f]{40}$ ]] || die "$BASH_IT_VERSION_FILE must contain a full commit hash."
  printf '%s\n' "$revision"
}

bash_it_current_revision() {
  git -C "$BASH_IT_DIR" rev-parse HEAD 2>/dev/null
}

# Components as "type name" lines (type: plugin, alias or completion).
bash_it_components() {
  grep -Ev '^[[:space:]]*(#|$)' "$BASH_IT_COMPONENTS_FILE" || true
}

# Bash-it names enabled files <priority>---<name>.<suffix>.bash.
bash_it_component_enabled() {
  local type="$1" name="$2" suffix
  case "$type" in
  plugin) suffix=plugin ;;
  alias) suffix=aliases ;;
  completion) suffix=completion ;;
  *) die "unknown Bash-it component type '$type' in $BASH_IT_COMPONENTS_FILE" ;;
  esac
  compgen -G "$BASH_IT_DIR/enabled/*---$name.$suffix.bash" >/dev/null
}

bash_it_checkout() {
  local revision="$1"
  if [[ ! -e "$BASH_IT_DIR" ]]; then
    info "Cloning Bash-it into $BASH_IT_DIR"
    git clone --quiet --filter=blob:none --no-checkout "$BASH_IT_REPO_URL" "$BASH_IT_DIR"
    git -C "$BASH_IT_DIR" checkout --quiet --detach "$revision"
    return
  fi

  git -C "$BASH_IT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 ||
    die "$BASH_IT_DIR exists but is not a Git checkout; leaving it untouched."

  if [[ "$(bash_it_current_revision)" == "$revision" ]]; then
    return
  fi

  if [[ -n "$(git -C "$BASH_IT_DIR" status --porcelain --untracked-files=no)" ]]; then
    die "$BASH_IT_DIR has local changes; commit or stash them, then rerun."
  fi

  info "Moving Bash-it from $(bash_it_current_revision | cut -c1-12) to ${revision:0:12}"
  if ! git -C "$BASH_IT_DIR" cat-file -e "$revision^{commit}" 2>/dev/null; then
    git -C "$BASH_IT_DIR" fetch --quiet "$BASH_IT_REPO_URL" "$revision" ||
      git -C "$BASH_IT_DIR" fetch --quiet "$BASH_IT_REPO_URL"
  fi
  git -C "$BASH_IT_DIR" checkout --quiet --detach "$revision"
}

bash_it_enable_components() {
  local type name enabled=0 file
  local -a wanted=()
  while read -r type name; do
    wanted+=("$name")
    bash_it_component_enabled "$type" "$name" && continue
    info "Enabling Bash-it $type $name"
    BASH_IT="$BASH_IT_DIR" bash -c 'source "$BASH_IT/bash_it.sh" && bash-it enable "$1" "$2"' _ "$type" "$name" >/dev/null
    enabled=$((enabled + 1))
  done < <(bash_it_components)

  # Components enabled by hand stay enabled; list them so they can be added to
  # bash-it/components or disabled.
  for file in "$BASH_IT_DIR"/enabled/*---*.bash; do
    [[ -e "$file" ]] || continue
    name="${file##*---}"
    name="${name%%.*}"
    if [[ " ${wanted[*]-} " != *" $name "* ]]; then
      warn "Bash-it component $(basename "$file") is enabled but not listed in bash-it/components."
    fi
  done
  info "Bash-it: ${#wanted[@]} component(s) configured, $enabled newly enabled"
}

bash_it_apply() {
  local revision
  revision="$(bash_it_pinned_revision)"
  bash_it_checkout "$revision"
  [[ -r "$BASH_IT_DIR/bash_it.sh" ]] || die "expected $BASH_IT_DIR/bash_it.sh."
  bash_it_enable_components
  info "Bash-it at ${revision:0:12}"
}

bash_it_in_sync() {
  local type name ok=0
  [[ "$(bash_it_current_revision)" == "$(bash_it_pinned_revision)" ]] || {
    info "  Bash-it is at $(bash_it_current_revision || echo none), pinned $(bash_it_pinned_revision)" >&2
    ok=1
  }
  while read -r type name; do
    bash_it_component_enabled "$type" "$name" || {
      info "  Bash-it $type $name is not enabled" >&2
      ok=1
    }
  done < <(bash_it_components)
  return "$ok"
}

# Pin the newest upstream revision (script/upgrade).
bash_it_upgrade() {
  local latest
  latest="$(git ls-remote "$BASH_IT_REPO_URL" HEAD | cut -f1)"
  [[ -n "$latest" ]] || die "could not read Bash-it's upstream HEAD."
  if [[ "$latest" == "$(bash_it_pinned_revision)" ]]; then
    info "Bash-it is already pinned to upstream HEAD (${latest:0:12})."
    return
  fi
  info "Pinning Bash-it ${latest:0:12} (was $(bash_it_pinned_revision | cut -c1-12))"
  sed -i.bak -E "s/^[0-9a-f]{40}$/$latest/" "$BASH_IT_VERSION_FILE"
  rm -f "$BASH_IT_VERSION_FILE.bak"
  bash_it_apply
}
