# Setup fzf (installed by mise)
# ---------
if command -v fzf >/dev/null 2>&1; then
  # Auto-completion and key bindings
  eval "$(fzf --bash)"

  export FZF_DEFAULT_COMMAND='rg --files --no-ignore-vcs --hidden'
  export FZF_DEFAULT_OPTS='--bind ctrl-j:down,ctrl-k:up,ctrl-a:select-all,ctrl-d:deselect-all'
  bind "$(bind -s | grep __fzf_cd__ | sed 's/\\ec/\\C-g/')"
  bind "$(bind -s | grep __fzf_select | sed 's/\\C-t/\\C-n/')"
  bind -x '"\C-p": $(fzf | xargs -r echo nvim);'
fi
