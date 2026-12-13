# Prompt, in the layout of Bash-it's wanelo theme (which it replaces):
#
#   <host> in <dir> ❤️                 (💔 after a failing command)
#    |<time>| |<branch> <initials> ↑1 ↓2 {1} ✓| →
#
# Git: the branch (tag:NAME or ⌿HASH when detached), the initials of
# user.initials or user.name, commits ahead of and behind the upstream, the
# stash count, and ✓ for a clean or ✗ for a dirty work tree (untracked files
# count). Loaded by ~/.bashrc in interactive shells.

__prompt_git() {
  local ref initials name word counts behind=0 ahead=0 stashes=0
  __prompt_git_info=""
  __prompt_git_dirty=""

  if ! ref="$(git symbolic-ref --short -q HEAD 2>/dev/null)"; then
    if ref="$(git describe --tags --exact-match 2>/dev/null)"; then
      ref="tag:$ref"
    elif ref="$(git rev-parse --short HEAD 2>/dev/null)"; then
      ref="⌿$ref"
    else
      return 0
    fi
  fi

  initials="$(git config user.initials 2>/dev/null)"
  if [[ -z "$initials" ]]; then
    name="$(git config user.name 2>/dev/null)"
    for word in ${name,,}; do initials+="${word:0:1}"; done
  fi

  if counts="$(git rev-list --left-right --count '@{upstream}...HEAD' 2>/dev/null)"; then
    read -r behind ahead <<<"$counts"
  fi
  stashes="$(git rev-list --walk-reflogs --count refs/stash 2>/dev/null)" || stashes=0

  __prompt_git_info="$ref${initials:+ $initials}"
  ((ahead > 0)) && __prompt_git_info+=" ↑$ahead"
  ((behind > 0)) && __prompt_git_info+=" ↓$behind"
  ((stashes > 0)) && __prompt_git_info+=" {$stashes}"
  [[ -z "$(git --no-optional-locks status --porcelain 2>/dev/null | head -n 1)" ]] ||
    __prompt_git_dirty=1
  return 0
}

__prompt_command() {
  local status=$? heart='❤️' git=""
  local yellow='\[\e[0;33m\]' purple='\[\e[0;35m\]' green='\[\e[0;32m\]'
  local bold_green='\[\e[1;32m\]' red='\[\e[0;31m\]' blue='\[\e[0;34m\]'
  local bold_cyan='\[\e[1;36m\]' reset='\[\e[39m\]'
  ((status == 0)) || heart='💔'

  __prompt_git
  if [[ -n "$__prompt_git_info" ]]; then
    # PS1 names the variable instead of containing its value, so a branch
    # name is printed as is and never run as prompt code.
    git=" $green|"'${__prompt_git_info}'" "
    if [[ -n "$__prompt_git_dirty" ]]; then git+="$red✗"; else git+="$bold_green✓"; fi
    git+="$green|"
  fi

  PS1="\n$yellow $purple\h ${reset}in $green\w $heart \n$bold_cyan $blue|\D{%H:%M:%S}|$green$git $green→$reset "
  return "$status"
}

PROMPT_COMMAND="__prompt_command${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
