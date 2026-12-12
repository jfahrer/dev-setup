# Dotfiles

This directory is managed by [rcm](https://thoughtbot.github.io/rcm/) and is
linked into the home directory by `script/reconcile` (see the
[repository README](../README.md)). `README.md` itself is excluded in `rcrc`.

# Cheat sheets
## Bash
`C-r` | fzf history | Built-in
`C-t` | Transpose chars | Custom (Replaces default C-n)
`C-n` | fzf filename to yank | Custom
`M-c` | fzf directors to change to | Built in
`C-G` | fzf directors to change to | Custom (D)
`M-.` | Cycle yank through previous args | Built in 
`C-p` | fzf files to open in nvim | Custom
`M-<BS>` | Delete word backwards | Built in
`C-y` | Yank word | Built in
`S-<BS>` | Delete line backwards | Built in
`C-U` | Delete line backwards | Built in
`C-d` | Delete letter forward | Built in
`M-d` | Delete word forward | Built in

## Rex
Configured in `config/rex/init.lua`. `C-Space` is the prefix.

`C-Space j` / `C-Space k` | Next / previous tab in the session
`C-Space 1-9` | Go to tab
`C-Space l` | Last tab
`C-Space t` | Toggle light/dark theme
`Cmd-Enter` | Split (down first, right when the pane is very wide)
`Cmd-i` / `Cmd-o` | Split down / right
`Cmd-Shift-o` | Rotate the split
`Cmd-Shift-i` | Open or focus the runner pane
`Cmd-'` | Runner zoomed; again to go back
`C-h/j/k/l` | Focus pane (passes through to nvim)
`M-h/j/k/l` | Resize pane (passes through to nvim)
`Cmd-Shift-h/j/k/l` | Move pane
`Cmd-b` | Move pane to a new tab
`Cmd-f` | Search in copy mode
`Cmd-j` | Open a session for a directory
`Cmd-[` / `Cmd-]` | Previous / next session

## Neovim tests (vim-test)
Inside Rex, tests run in the tab's runner pane; elsewhere in a terminal split.

`;;` | Run last test
`;f` / `;d` / `;s` | Run file / nearest / suite
`;r` | Open or focus the runner
