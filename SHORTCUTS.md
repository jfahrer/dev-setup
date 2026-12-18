# Keyboard shortcuts

[Setup and workflows](README.md) · [Bash](#bash) · [Rex](#rex) · [Neovim](#neovim)

## Bash

| Keys | Action |
| --- | --- |
| `Ctrl-R` | Search history with fzf |
| `Ctrl-T` | Transpose characters |
| `Ctrl-N` | Insert a filename with fzf |
| `Alt-C` or `Ctrl-G` | Change directories with fzf |
| `Ctrl-P` | Pick files with fzf and open them in Neovim |
| `Alt-.` | Cycle through the last arguments of previous commands |
| `Alt-Backspace` | Delete the previous word |
| `Ctrl-Y` | Paste the last text cut in the shell |
| `Shift-Backspace` or `Ctrl-U` | Delete back to the start of the line |
| `Ctrl-D` | Delete the next character, or exit on an empty line |
| `Alt-D` | Delete the next word |

## Rex

Press and release `Ctrl-Space` before the second key in a prefix binding.
See [Rex configuration](dotfiles/config/rex/init.lua).

| Keys | Action |
| --- | --- |
| `Ctrl-Space j` / `Ctrl-Space k` | Next / previous tab in this session |
| `Ctrl-Space 1–9` | Go to a numbered tab |
| `Ctrl-Space l` | Return to the last tab |
| `Ctrl-Space t` | Toggle macOS appearance |
| `Ctrl-Space c` | Start a caffeinate session that keeps the Mac awake |
| `Cmd-Enter` | Split down, or right if the pane is very wide |
| `Cmd-i` / `Cmd-o` | Split down / right |
| `Cmd-Shift-o` | Rotate the split |
| `Cmd-r` | Rename the tab |
| `Cmd-Shift-r` (`Cmd-R`) | Rename the session |
| `Cmd-Shift-i` | Open or focus the runner |
| `Cmd-'` | Zoom the runner or return to the previous pane |
| `Ctrl-h/j/k/l` | Move focus across Neovim windows and Rex panes |
| `Alt-h/j/k/l` | Resize a Neovim window or Rex pane |
| `Cmd-Shift-h/j/k/l` | Move the pane |
| `Cmd-b` | Move the pane to a new tab |
| `Cmd-f` | Search in copy mode |
| `Cmd-j` | Open a session for a directory |
| `Cmd-K` | Switch sessions |
| `Cmd-[` / `Cmd-]` | Previous / next session |

## Neovim

[vim-test](dotfiles/config/nvim/lua/plugins/vim-test.lua) runs tests in the
current Rex tab's runner or in a terminal split outside Rex.

| Keys | Action |
| --- | --- |
| `;;` | Run the last test |
| `;f` / `;d` / `;s` | Run the file / nearest test / suite |
| `;r` | Open or focus the Rex runner |
| `Space u t` | Toggle macOS appearance or the editor background on Linux |
