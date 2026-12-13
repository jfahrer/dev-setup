# Rex owns the tabs and panes. Always target the launching terminal's
# session, even if the user changes tabs while setup is running.
workspace_rex() {
  "${REX_BIN_DIR:+$REX_BIN_DIR/}rex" --autostart=false "$@"
}

check_session() {
  local name="$1" view others
  [[ -n "${REX_BLOCK:-}" ]] || die "run workspace in a new Rex session"
  view="$(workspace_rex session inspect "$REX_BLOCK" --json)"
  session="$(jq -er .session_id <<<"$view")"
  shell_window="$(jq -er --arg id "$REX_BLOCK" '
    .windows[] | select(any(.layers[].blocks[]; .block_id == $id)) | .window_id
  ' <<<"$view")"
  if ! jq -e '([.windows[].layers[].blocks[]] | length) == 1' <<<"$view" >/dev/null; then
    if [[ "$(jq -r .label <<<"$view")" == "$name" ]]; then
      echo "Workspace $name is already open." >&2
      exit 0
    fi
    die "start in a new session with just one shell"
  fi
  others="$(workspace_rex ls --json | jq -r --arg id "$session" --arg name "$name" '
    .sessions[] | select(.label == $name and .session_id != $id) | .session_id')"
  [[ -z "$others" ]] || die "$name is already open. Select it in Rex with Cmd-K."
  target_label=""
  splits=()
  anchor=""
  shell_index=0
  index=0
}

target() {
  target_label="${1:?target needs a tab name}"
}

# Run the command at the prompt of a new interactive shell. The pane then
# survives a crash, Ctrl-C or a normal exit, and Up recalls the command.
start_command() {
  local block="$1" line
  shift
  if (( $# )); then
    printf -v line '%q ' "$@"
    workspace_rex send -s "$session" -b "$block" -- "${line% }"$'\r' >/dev/null
  fi
}

tab() {
  local label="$1" created
  shift
  index=$((index + 1))
  if [[ $# == 0 && "$label" == Shell ]]; then
    # The calling Bash function will cd this shell after the script returns.
    (( shell_index == 0 )) || die "Shell already declared"
    shell_index=$index
    workspace_rex window rename -s "$session" "$shell_window" "$label" >/dev/null
    workspace_rex window move -s "$session" "$shell_window" --index "$index" >/dev/null
    windows[index]="$shell_window"
    anchor="$REX_BLOCK"
  else
    created="$(workspace_rex window new -s "$session" "$label" -c "$dir" --focus=false --json)"
    windows[index]="$(jq -er '.window_id' <<<"$created")"
    anchor="$(jq -er '.block_ids[0]' <<<"$created")"
    start_command "$anchor" "$@"
  fi
  labels[index]="$label"
  anchors[index]="$anchor"
}

# Defer splits until the single-pane windows have been swapped.
split() {
  [[ -n "$anchor" ]] || die "split needs a tab"
  (( $# >= 2 )) || die "split needs a direction and percentage"
  splits+=("$anchor" "$#" "$@")
}

add_split() {
  local parent="$1" side="$2" percent="$3" block
  shift 3
  block="$(workspace_rex split -s "$session" -b "$parent" -c "$dir" --focus=false \
    --split="$side" --ratio "$percent" --json | jq -er '.block_ids[0]')"
  start_command "$block" "$@"
}

# Rex.app can keep showing the original window even after a server-side
# focus change. Keep that window ID for the target, moving the running shell
# into the other window. Restore the declared names and order.
show_target() {
  local i other
  selected=1
  if [[ -n "$target_label" ]]; then
    for ((i = 1; i <= index; i++)); do
      if [[ "${labels[i]}" == "$target_label" ]]; then selected=$i; break; fi
    done
    if (( i > index )); then
      echo "workspace: no tab named '$target_label', using '${labels[1]}'" >&2
    fi
  fi
  if (( selected == shell_index )); then return; fi
  other="${windows[selected]}"
  workspace_rex swap -s "$session" "$REX_BLOCK" "${anchors[selected]}" >/dev/null
  workspace_rex window rename -s "$session" "$other" Shell >/dev/null
  workspace_rex window rename -s "$session" "$shell_window" "${labels[selected]}" >/dev/null
  workspace_rex window move -s "$session" "$other" --index "$shell_index" >/dev/null
  workspace_rex window move -s "$session" "$shell_window" --index "$selected" >/dev/null
}

finish_session() {
  local pos=0 count selected
  (( index > 0 )) || die "workspace defined no tabs"
  if (( shell_index == 0 )); then tab Shell; fi
  show_target
  while (( pos < ${#splits[@]} )); do
    count="${splits[pos+1]}"
    add_split "${splits[pos]}" "${splits[@]:pos+2:count}"
    pos=$((pos + 2 + count))
  done
  workspace_rex session rename "$session" "$1" >/dev/null
  workspace_rex focus -s "$session" "${anchors[selected]}" >/dev/null
}
