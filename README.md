# dev-setup

The single source of truth for my personal development environment on macOS,
Debian/Ubuntu and Docker sandboxes: dotfiles, the shared mise toolchain,
macOS and Linux provisioning, and the sandbox kit.

It consolidates two earlier repositories, whose complete histories are
preserved here: [jfahrer/dotfiles](https://github.com/jfahrer/dotfiles) (now
`dotfiles/`) and [jfahrer/dev-mac](https://github.com/jfahrer/dev-mac) (now
`macos/` and `script/`).

Scripts are safe to rerun: they do not clean packages, reset Git changes,
overwrite files they do not manage, or restart the Mac. Each script's header
describes what it does.

## Commands

| Command | Purpose |
| --- | --- |
| `script/bootstrap` | Initial provisioning of a new Mac or Debian/Ubuntu machine, including machine-level settings |
| `script/reconcile [STEP...]` | Apply this checkout: missing packages, dotfile links, mise tools, agent integrations, theme-sync agent, sbx settings |
| `script/update` | Pull approved changes (fast-forward only), then reconcile. On Linux, also upgrade mise and Rex |
| `script/upgrade` | Propose newer mise tool versions in `mise.lock` (Mac only; nothing is committed) |
| `script/verify` | Read-only check of the development environment |
| `macos/verify` | Read-only check of the Mac's security settings (uses sudo) |
| `script/sandbox` | Create, connect, update, recreate and remove Docker sandboxes (Mac only) |
| `test/run` | Automated checks (see [Tests](#tests)) |

Machine-level macOS settings (`macos/security`, `macos/defaults`, login
shell, software updates) are applied only by `script/bootstrap`; routine
updates never reapply them. Reconcile never restarts Rex sessions or agents.

All lifecycle scripts reset `PATH` to system and package-manager locations
and run mise from the home directory, so project binstubs (`./bin`), `~/bin`
and a project's `mise.toml` never affect provisioning.

## Layout

```
dev-setup/
├── install              # Public entry point: clone to ~/.dev-setup, run script/bootstrap
├── dotfiles/            # rcm-managed dotfiles, linked into the home directory
│   ├── bin/             # ~/bin: git wt, ...
│   ├── tag-macos/       # Linked only on macOS (theme scripts, Ghostty, global Go)
│   └── tag-sandbox/     # Linked only in Docker sandboxes (mise trust for ~/workspace)
├── macos/               # Mac provisioning: bootstrap, Brewfile, security, defaults, theme-sync, sbx-settings
├── linux/               # Debian/Ubuntu provisioning: bootstrap, packages.txt
├── sandbox/             # Docker sandbox kit (sbx): kit.yaml, bootstrap, startup, codex.toml
├── script/              # Shared lifecycle commands (see above)
└── test/                # Automated checks
```

## Install on a new Mac

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/jfahrer/dev-setup/main/install)"
```

Or clone to `~/.dev-setup`, read `macos/bootstrap`, and run
`~/.dev-setup/script/bootstrap`. The bootstrap may stop for the Xcode Command
Line Tools dialog; let it finish and rerun. Homebrew, `sudo`, FileVault and
the recovery contact (`RECOVERY_CONTACT`, never committed) need interaction.
Afterwards, follow [macos/MANUAL.md](macos/MANUAL.md).
`DEV_SETUP_REPO_URL` and `DEV_SETUP_DIR` point the installer at a fork or
another checkout directory.

## Install on Debian or Ubuntu

```sh
sudo apt-get install -y git
git clone https://github.com/jfahrer/dev-setup.git ~/.dev-setup
~/.dev-setup/script/bootstrap
```

`linux/bootstrap` needs root or sudo. It installs `linux/packages.txt`, adds
the mise and Rex apt repositories and installs both, moves the account's
default `~/.bashrc` and `~/.bash_profile` to `~/.dev-setup-backup`, then runs
`script/reconcile` and `script/verify`. Node and Ruby are installed globally
at the pinned versions; projects bring any other runtime through mise.

## Docker sandboxes

Agents run in [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/)
(`sbx`, a microVM per sandbox), each with the same environment as a Linux
machine provisioned from this repository and its own Rex server, which the
Mac's Rex app connects to. Create one persistent sandbox per project, and
dedicated ones for work that needs stronger isolation. Nothing from the Mac
is mounted: repositories are cloned inside, under `~/workspace`.

```sh
script/sandbox create dev     # in a terminal: sbx asks to approve credentials
script/sandbox connect dev    # start it if stopped; print its Rex address
script/sandbox update [dev]   # script/update inside it (default: every running sandbox)
sbx stop dev                  # stop; Rex restores the sessions at the next start
script/sandbox recreate dev   # rebuild from the current kit, keeping its volumes
script/sandbox rm dev         # delete the sandbox and its volumes
```

Options after the name in `create` go to `sbx create` (`--memory 16g`);
`--ref BRANCH` provisions from another branch. `sbx exec -it dev bash -l`
opens a shell without Rex.

**Create.** The kit's install hook clones this repository from GitHub (so
only pushed commits) to `~/.dev-setup` and runs `sandbox/bootstrap`: the
`sandbox` rcm tag, the ordinary Linux bootstrap, Codex's system
configuration, and Neovim plugins at the commits in `lazy-lock.json`.
It takes about four minutes.

**Start.** The startup hook runs `sandbox/startup`, which includes the
managed Git configuration in sbx's own `~/.gitconfig` (after sbx's settings,
so the managed ones win) and starts the Rex server. It listens, without authentication, on port 7297, which sbx
publishes only on the Mac's loopback interface. `script/sandbox connect` pins
that to a fixed port (47300-47399, kept across restarts) and prints the
address to add in the Rex app, once.

**Volumes.** `~/workspace`, `~/.claude`, `~/.codex` and `~/.local/state/rex`
(the Rex server's identity and saved sessions) are kit volumes: sbx keeps
them when the sandbox is removed and attaches them to a new sandbox of the
same name. Everything else is rebuilt from this repository, so keep
repositories under `~/workspace`.

### Updating sandboxes

| Change | Reaches a sandbox with | Running agents and sessions |
| --- | --- | --- |
| Dotfiles, Neovim, Rex and agent configuration, `sandbox/codex.toml` | `script/sandbox update` | Keep running; new shells and programs see the change |
| mise tools (`mise.lock`), apt packages | `script/sandbox update` | Keep running on their old version until restarted |
| A new mise or Rex release | `script/sandbox update` | The Rex server keeps its old version until the sandbox restarts; update and verify warn |
| `sandbox/startup` | `script/sandbox update`, then a restart | Startup runs again at the next start |
| `sandbox/kit.yaml`, `kit.dockerfile`, the sbx base image | `script/sandbox recreate` | End; Rex restores the sessions and Claude Code its conversation |

`script/sandbox update` runs `script/update` in each sandbox: a fast-forward
of its checkout from GitHub (push first) and `script/reconcile`. It refuses
to run over uncommitted changes and never restarts anything.

**Restart** with `sbx stop NAME && script/sandbox connect NAME`, when no agent
is in the middle of work: every program ends, and Rex restores the sessions
with fresh shells. Claude Code, Codex, opencode and Neovim come back by
themselves (dotfiles/config/rex/init.lua); in a sandbox, Codex and opencode
with the latest chat in their directory.

**Recreate** removes the sandbox and creates it again from the current kit.
It refuses when the sandbox's dev-setup checkout has uncommitted or unpushed
changes, and keeps that checkout's branch and the Rex port. Files outside the
volumes are lost (copy them out with `sbx cp NAME:/home/agent/PATH .`). A
changed volume size in `kit.yaml` makes sbx refuse until the old volume is
removed (`sbx volume rm`).

### Rex

- **Keep the Rex app's Remote Control off** (Settings > General). With it on,
  any process in a connected sandbox can run actions in the Mac app. Key
  bindings don't need it: they run on the Mac's server and reach sandbox
  sessions through it (`dotfiles/config/rex/lib/server.lua`).
- `Cmd-j` also works in a sandbox, though the app can't switch to a sandbox
  session by ID. It asks the app for New Session there, which the app shows,
  and `dotfiles/config/rex/scripts/show-new-session` turns that into the
  directory's session: a shell in the directory, or the tabs of its existing
  session moved over with their programs running (the old session ends). The
  helper logs to `~/.local/state/rex/show-new-session.log`.
- Sessions are named after their directory, or `<repo>/<branch>` for a
  worktree. Agents don't rename them (`rex skill setup
  --session-naming=false`), so `Cmd-j` finds a directory's session again.

### Credentials and network

Credentials stay on the Mac. sbx injects them into requests at its proxy;
the sandbox only sees placeholders:

```sh
sbx secret set github --command 'gh auth token'   # GitHub (see TODO.md)
sbx secret set openai --oauth                      # Codex (ChatGPT sign-in)
```

Codex uses the ChatGPT sign-in through the proxy (`sandbox/codex.toml`).
Claude Code signs in inside the sandbox (`/login`); sbx catches the tokens
and leaves placeholders. No SSH keys or agent are forwarded.

The network policy is sbx's Balanced policy plus the hosts in `kit.yaml`.
Allow more per sandbox with `sbx policy allow network --sandbox NAME
HOST:PORT`; a service on the Mac's loopback is `localhost:PORT` in a rule and
`host.docker.internal:PORT` inside the sandbox. opencode reaches oMLX on the
Mac that way (`sandbox/opencode.json`, through `OPENCODE_CONFIG`).

`macos/sbx-settings` (run by `script/reconcile`) sets sbx's host-wide
overrides: `clipboard.textCopy` lets sbx's `wl-copy`/`xclip` shims in a
sandbox write the Mac clipboard, so yanking in Neovim copies there as it does
on the Mac.

## Tasks: worktrees, agents and reviews

One persistent sandbox per project (or the Mac), one Git worktree per task,
one Rex session per worktree. Use `workspace` to set up a session or
`git wt` to create just the worktree.

```
~/workspace/app                  # main checkout
~/workspace/app.worktrees/fix-x  # branch fix-x
~/workspace/app.worktrees/feat-y # branch feat/y (a / becomes -)
```

**Start.** Open a fresh Rex session on the desired host and run one of
these commands in its initial Bash shell.

```sh
workspace                          # current checkout
workspace feat/y                   # create or reuse a worktree
workspace --project app feat/y     # select ~/workspace/app explicitly
```

Outside a checkout, `workspace` uses the only project under `~/workspace`.
If there are several, use `--project`. For a new worktree, `git wt` checks
out an existing branch or creates it from the current HEAD and copies an
untracked `mise.local.toml`. The project setup runs in the new worktree.
If setup fails, fix the problem and repeat the command to retry there.

The launcher renames the current session (e.g. `app/feat-y`), opens its
tabs and focuses the target tab's primary pane. The original shell becomes
the Shell tab and changes to the worktree. Repeating the command leaves an
open workspace alone. Use `Cmd-K` to return to one in another session.

Each tab and split starts an interactive shell in the worktree. When a
program exits or you stop it with Ctrl-C, the pane stays open with its
output. Press Up and Enter to run the command again.

**Personal layouts.** [Defaults](dotfiles/config/workspace/default.sh)
open Claude, Neovim and a shell. In
`dotfiles/config/workspace/projects/<main checkout name>.sh`, override
either `setup` (once per new worktree) or `workspace` (layout), or both.
See [Coco](dotfiles/config/workspace/projects/coco.sh) for a project that
calls its own setup and development scripts.

- `tab "Editor" nvim` names the tab and starts a command. Omit the command
  for a shell. `tab "Shell"` places the original shell, otherwise it goes last.
- `split right 40 bin/jobs` gives the new pane 40% of the primary pane in
  the latest tab. Directions are `left`, `right`, `above` and `below`.
- `target "Editor"` chooses the opening tab by name. Omit it to open the
  first tab. A missing name also falls back to the first tab with a warning.

**Review plans.** Leaf's hooks open Claude Code's plan (when it asks to exit
plan mode) in a Leaf pane beside the agent: `c` comments a line, `V` a
selection, `B` a block, `S` sends the verdict back. Codex's plan hook doesn't
fire (see TODO.md); ask Codex to "review the plan in leaf" instead.

**Review changes.** Ask the agent to "hand me the change in leaf" (its
`leaf-review` skill), or by hand: `leaf diff`, `leaf diff --staged`, `leaf
diff --branch`, `leaf pr`. `leaf FILE` reads Markdown, HTML, PDFs and office
files.

**Browse.** `leaf browser URL` (or Leaf: Open Browser in the palette) opens a
real browser, terminal-browser, in a Rex pane; `localhost:PORT` reaches a dev
server in the same machine. Agents drive it through its `terminal-browser`
skill. In a sandbox it runs headless and only reaches the hosts its network
policy allows; any other host shows sbx's "Approval required" page.

**Resume.** Agents keep running when the Rex app disconnects. After a
restart, Claude Code resumes by itself; run `codex resume --last` in the
worktree for Codex.

**Finish.** Merge or push as usual, then `git worktree remove
~/workspace/app.worktrees/fix-x`, `git branch -d fix-x` and `rex kill
app/fix-x`.

Worktrees in one sandbox are for organization only: every agent there can
read and change all of them.

### Agent integrations

The `agents` step of `script/reconcile` runs the tools' own setup, so it
follows the locked versions: `rex skill setup` (Rex's skill and session
hooks), `leaf agent setup` (plan-review hooks and skills; rerun after a Leaf
upgrade, and Codex asks once to trust the changed hook with `/hooks`), and
`leaf rex install` (Leaf's command palette actions, loaded by
`dotfiles/config/rex/init.lua`), and terminal-browser's own setup (its
agent skill, linked at the versioned install path, so it runs again after an
upgrade). They write machine-local files and change only their own entries.

## Everyday changes

**Configuration** (dotfiles, Brewfile, `linux/packages.txt`, mise tools):
installed dotfiles are symlinks into this checkout, so edits apply at once
on the machine where you make them. Run `script/reconcile` after adding
files, packages or tools, then commit and push. Other machines pick the
change up with `script/update`.

**Upgrading tools** happens on the Mac, which loads every mise configuration
file:

1. `script/upgrade` resolves newer versions within the specifiers in the mise
   configuration, installs them, and records them in `mise.lock` with
   checksums for macOS arm64 and Linux x64/arm64. Node and Ruby are pinned
   to exact versions: change the pin in `dotfiles/config/mise/config.toml`
   first, and `script/upgrade` installs and records the new one.
2. Test: open a new shell, run `script/verify` and `test/run`.
3. Approve: commit `mise.lock` and push.
4. Distribute: `script/update` on other machines, `script/sandbox update` for
   sandboxes. Running agents keep their version until restarted.

**Rolling back**: revert the commit and run `script/reconcile`.

Not version-locked: Homebrew packages (`brew upgrade` deliberately), Debian
packages, and mise and Rex on Linux, whose apt repositories serve only their
newest release; `script/update` installs it.

**Local changes** are never discarded: `script/update` refuses to pull over
uncommitted changes or a diverged branch, and `script/reconcile` refuses to
replace a file that rcm does not manage and lists it instead.

## Dotfiles

`dotfiles/rcrc` links the shared files plus `tag-macos/` or `tag-linux/` by
operating system. `script/reconcile` links missing dotfiles and removes
dangling links into `dotfiles/` left behind when a file moves. Local
overrides stay out of the repository:

| File | Use |
| --- | --- |
| `~/.bash_env.local` | Machine-wide environment variables (every shell) |
| `~/.bash_profile.local` | Anything else for login shells |
| `~/.aliases_local` | Local aliases |
| `~/.gitconfig.local` | Git identity or credentials per machine |
| `~/.rcrc.local` | Extra rcm tags or excludes, such as `TAGS="$TAGS sandbox"` |
| `mise.local.toml` | Project environment variables in `[env]`, applied on `cd` once trusted (`mise trust`) |

**Shell startup.** `~/.bash_profile` loads `~/.bashrc`, which loads
`~/.bash_env` (environment and `PATH`) and, in interactive shells, aliases,
completions, fzf, the prompt (`~/.prompt.bash`) and the mise hook. `PATH`
holds `./bin`, `~/bin`, the mise shims, `~/.local/bin`, Homebrew and the
system directories, in that order. Agents, editors and other processes that
never run the mise hook find mise tools through the shims. Nothing is
installed during shell startup.

## Package management

| Source | Responsible for | Defined in |
| --- | --- | --- |
| mise | Portable CLI tools and coding agents: Neovim, ripgrep, fd, fzf, gh, lazygit, jq, shellcheck, difftastic, Claude Code, Codex, opencode, Leaf, terminal-browser; Node and Ruby at pinned versions | `dotfiles/config/mise/config.toml`, versions in `mise.lock` |
| mise (Mac only) | Global Go | `dotfiles/tag-macos/config/mise/conf.d/runtimes.toml` |
| Homebrew | macOS applications and utilities, the shell foundation, Docker/sbx/Rex on the host, mise and rcm | `macos/Brewfile` |
| apt | Linux foundation: Bash, Git, certificates, libraries, build dependencies | `linux/packages.txt` |
| Vendor apt repositories | mise and the Rex server on Linux | `linux/bootstrap` |

Shared tools must run without a mise runtime, so binary backends are used
(`aqua:openai/codex` rather than npm). Claude Code's and opencode's
self-updaters are off; their versions change only through the lockfile.
Projects declare their own runtimes in `mise.toml`, `.ruby-version` or
`.node-version`, which take precedence over the global ones.

## Tests

```sh
test/run              # lint, dotfiles, shell, scripts (a few seconds)
test/run workspace    # real layouts on a temporary Rex server (needs rex)
test/run linux        # full bootstrap in a clean ubuntu:24.04 container (needs Docker)
```

Tests use throwaway home directories and reuse the invoking user's mise
installs (`DEV_SETUP_TEST_MISE_DATA_DIR` to change that). They never run
interactive or privileged macOS provisioning. CI runs the Linux container
test on x64 and arm64, and the default suites on macOS.

## Known limitations and manual steps

Open issues and their workarounds are in [TODO.md](TODO.md).

**Manual steps:** after a Mac bootstrap, [macos/MANUAL.md](macos/MANUAL.md).
Once per Mac, `sbx secret set` for GitHub and OpenAI. Once per sandbox:
approve its credentials, sign Claude Code in (`/login`), add its Rex host in
the Rex app, and trust Codex's hooks (`/hooks`).

**Limitations:**

- The browser in sandboxes needs workarounds. sbx announces a Wayland
  display that doesn't exist, which keeps terminal-browser from starting
  headless, and its proxy variables make `terminal-browser action` launch a
  browser of its own; mise's postinstall adjusts terminal-browser's launcher
  for both (`script/lib/terminal-browser-postinstall`), leaving the
  variables to everything else (Neovim reaches the Mac clipboard through
  them). `sandbox/startup` adds the sbx proxy's CA to `~/.pki/nssdb`, which
  Chromium trusts, and gives `/dev/shm` half the memory instead of Docker's
  64 MB, which the browser's frames outgrow.
- Rex app: Remote Control applies to every host, so it stays off while
  sandboxes are connected. The app can't select a sandbox session by ID, so
  `Cmd-j` reaches an existing one by moving its tabs into a new session, which
  gets a new ID (and may move in the sidebar).
- Codex doesn't resume after a restart and its plan hook doesn't fire;
  opencode and Neovim don't resume either.
- Sandboxes reach GitHub with the Mac's full `gh` token, injected by the sbx
  proxy; the sandbox never sees it, but it isn't limited to some repositories.
- Changes to `sandbox/kit.yaml` need `script/sandbox recreate`, and sandboxes
  only see pushed commits.
- Clean macOS provisioning isn't tested automatically; `macos/bootstrap`
  only runs by hand.

## Cheat sheets

Key bindings are documented in [dotfiles/README.md](dotfiles/README.md).
