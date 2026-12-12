# rcm-managed dotfiles: plan, apply and verify links without overwriting files
# that rcm does not already manage.
# shellcheck shell=bash

DOTFILES_RCRC="$DEV_SETUP_DOTFILES/rcrc"
LEGACY_DOTFILES_DIR="${LEGACY_DOTFILES_DIR:-$HOME/.dotfiles}"

# Results of dotfiles_plan, as "destination" or "destination -> detail".
DOTFILES_OK=0
DOTFILES_MISSING=()
DOTFILES_CONFLICTS=()
DOTFILES_STALE=()

# The links rcm would create, as destination:source lines.
dotfiles_mapping() {
  RCRC="$DOTFILES_RCRC" lsrc
}

# Classify every managed destination, and find dangling links into this
# repository that rcm no longer manages (left behind when a file moves). They
# are looked for in the home directory, its hidden directories (where a
# removed dotfiles/NAME/ directory left its links), and every directory that
# holds a managed link.
dotfiles_plan() {
  local mapping dest src current dir link
  DOTFILES_OK=0 DOTFILES_MISSING=() DOTFILES_CONFLICTS=() DOTFILES_STALE=()

  mapping="$(dotfiles_mapping)"
  [[ -n "$mapping" ]] || die "lsrc found no dotfiles in $DEV_SETUP_DOTFILES."

  while IFS= read -r line; do
    dest="${line%%:*}"
    src="${line#*:}"
    if [[ -L "$dest" ]]; then
      current="$(readlink "$dest")"
      if [[ "$current" == "$src" ]]; then
        DOTFILES_OK=$((DOTFILES_OK + 1))
      else
        DOTFILES_CONFLICTS+=("$dest -> symlink to $current")
      fi
    elif [[ -e "$dest" ]]; then
      DOTFILES_CONFLICTS+=("$dest -> not a symlink")
    else
      DOTFILES_MISSING+=("$dest")
    fi
  done <<<"$mapping"

  while IFS= read -r dir; do
    [[ -d "$dir" ]] || continue
    while IFS= read -r -d '' link; do
      [[ -e "$link" ]] && continue
      current="$(readlink "$link")"
      if [[ "$current" == "$DEV_SETUP_DOTFILES"/* ]]; then
        DOTFILES_STALE+=("$link")
      fi
    done < <(find "$dir" -maxdepth 1 -type l -print0 2>/dev/null)
  done < <({
    printf '%s\n' "$HOME"
    while IFS= read -r line; do dirname "${line%%:*}"; done <<<"$mapping"
    find "$HOME" -mindepth 1 -maxdepth 1 -name '.*' -type d 2>/dev/null
  } | sort -u)
}

# A ~/.rcrc that links to another checkout means the installation still uses
# the legacy ~/.dotfiles repository; script/migrate-dotfiles moves it safely.
dotfiles_check_legacy() {
  if [[ -L "$HOME/.rcrc" ]] && [[ "$(readlink "$HOME/.rcrc")" != "$DOTFILES_RCRC" ]]; then
    die "$HOME/.rcrc links to $(readlink "$HOME/.rcrc"), not $DOTFILES_RCRC.
Run script/migrate-dotfiles first (see README: Migrating from ~/.dotfiles)."
  fi
}

dotfiles_report_conflicts() {
  printf 'These paths are not managed by this repository and were left untouched:\n' >&2
  printf '  %s\n' "${DOTFILES_CONFLICTS[@]}" >&2
  printf 'Move local changes into a *.local override or into dotfiles/, remove the\n' >&2
  printf 'path, and run script/reconcile again.\n' >&2
}

# Fresh Linux accounts start with copies of /etc/skel (such as ~/.bashrc).
# A file identical to its skeleton holds nothing of the user's and can be
# restored from /etc/skel, so it is replaced; anything else stays a conflict.
dotfiles_replace_skeleton_defaults() {
  local entry dest skeleton
  local -a remaining=()
  for entry in ${DOTFILES_CONFLICTS[@]+"${DOTFILES_CONFLICTS[@]}"}; do
    dest="${entry% -> not a symlink}"
    skeleton="/etc/skel/${dest#"$HOME"/}"
    if [[ "$entry" == *" -> not a symlink" && -f "$dest" && ! -L "$dest" && -f "$skeleton" ]] &&
      cmp -s "$dest" "$skeleton"; then
      info "replace distribution default: $dest (identical to $skeleton)"
      rm "$dest"
      DOTFILES_MISSING+=("$dest")
    else
      remaining+=("$entry")
    fi
  done
  DOTFILES_CONFLICTS=(${remaining[@]+"${remaining[@]}"})
}

dotfiles_apply() {
  local link
  dotfiles_check_legacy
  dotfiles_plan
  dotfiles_replace_skeleton_defaults

  if ((${#DOTFILES_CONFLICTS[@]} > 0)); then
    dotfiles_report_conflicts
    return 1
  fi

  # Dangling links into this repository are its own leftovers; removing them
  # cannot lose data.
  for link in "${DOTFILES_STALE[@]}"; do
    info "remove stale link: $link"
    rm "$link"
  done

  if ((${#DOTFILES_MISSING[@]} > 0)); then
    # No -f: every destination is either missing or already correct, so rcup
    # has nothing to overwrite.
    RCRC="$DOTFILES_RCRC" rcup -v
  fi
  info "dotfiles: ${DOTFILES_OK} linked, ${#DOTFILES_MISSING[@]} added, ${#DOTFILES_STALE[@]} stale removed"
}

dotfiles_in_sync() {
  dotfiles_plan
  local item
  for item in "${DOTFILES_MISSING[@]}"; do info "  not linked: $item" >&2; done
  for item in "${DOTFILES_CONFLICTS[@]}"; do info "  conflict: $item" >&2; done
  for item in "${DOTFILES_STALE[@]}"; do info "  stale link: $item" >&2; done
  ((${#DOTFILES_MISSING[@]} + ${#DOTFILES_CONFLICTS[@]} + ${#DOTFILES_STALE[@]} == 0))
}
