# Neovim plugins at the commits in lazy-lock.json.
# shellcheck shell=bash
#
# lazy.nvim learns most plugins from LazyVim's spec, so with LazyVim missing it
# installs in rounds and rewrites the lock file between them, and later rounds
# take the latest commits. Cloning lazy.nvim and LazyVim at their locked
# commits first lets one install see the whole spec and keep the lock.
# Plugins already installed are left alone. Neovim comes from mise.

nvim_install_plugins() {
  local lock="$DEV_SETUP_ROOT/dotfiles/config/nvim/lazy-lock.json"
  local lazy_root="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy"
  local PATH="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims:$PATH"
  local repo dir commit

  if ! command -v nvim >/dev/null 2>&1; then
    warn "Neovim not found; skipping its plugins"
    return 0
  fi

  for repo in folke/lazy.nvim LazyVim/LazyVim; do
    dir="$lazy_root/${repo#*/}"
    [[ -d "$dir" ]] && continue
    commit="$(sed -n "s/^  \"${repo#*/}\": {.*\"commit\": \"\([0-9a-f]*\)\".*/\1/p" "$lock")"
    if ! git clone --quiet --filter=blob:none "https://github.com/$repo.git" "$dir" ||
      ! git -C "$dir" checkout --quiet "$commit"; then
      warn "Cloning $repo at $commit failed"
    fi
  done

  (cd "$HOME" && nvim --headless "+Lazy! install" +qa >/dev/null 2>&1) ||
    warn "Neovim plugin install failed"
  git -C "$DEV_SETUP_ROOT" diff --quiet -- "$lock" ||
    warn "$lock changed; plugins may not match the lock"
}
