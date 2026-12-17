# dev-setup

My development environment for macOS, Debian, Ubuntu and Docker sandboxes.

[Keyboard shortcuts](SHORTCUTS.md) · [Worktrees and agents](#tasks-worktrees-agents-and-reviews) · [Open issues](TODO.md)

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
| `script/reconcile [STEP...]` | Apply missing packages, dotfile links, mise tools, agent integrations and sbx settings |
| `script/update` | Pull approved changes (fast-forward only), then reconcile. On Linux, also upgrade mise and Rex |
| `script/playground` | Try upgrades in a disposable Ubuntu container (see [Upgrading dependencies](#upgrading-dependencies)) |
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
`script/reconcile`, installs the Neovim plugins at the commits in
`lazy-lock.json` and runs `script/verify`. Node and Ruby are installed globally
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
script/sandbox connect dev    # start it if stopped; print its Rex socket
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
`sandbox` rcm tag, the ordinary Linux bootstrap (including the Neovim
plugins) and Codex's system configuration.
It takes about four minutes.

**Start.** The startup hook runs `sandbox/startup`, which includes the
managed Git configuration in sbx's own `~/.gitconfig` (after sbx's settings,
so the managed ones win) and starts the Rex server. It listens only on its
Unix socket in the sandbox: no TCP port, no anonymous access. The Mac reaches
it through prexy (installed by hand, launchd agent `local.prexy`,
configuration in `~/.config/prexy/config.toml`), which serves
`~/.prexy/NAME.sock` and connects it with `sbx exec NAME socat` to the
sandbox's socket. `script/sandbox connect` adds
the sandbox to prexy's configuration if it is missing (restarting prexy) and
prints the socket path to add as the server in the Rex app, once.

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
| `sandbox/kit.yaml`, `kit.dockerfile`, the sbx base image | `script/sandbox recreate` | All processes end. Rex restores saved sessions |

`script/sandbox update` runs `script/update` in each sandbox: a fast-forward
of its checkout from GitHub (push first) and `script/reconcile`. It refuses
to run over uncommitted changes and never restarts anything.

**Restart** when no agent is working. Run `sbx stop NAME` followed by
`script/sandbox connect NAME`. Every process ends. Rex restores saved
sessions in fresh shells. See [resuming work](#resuming-work).

**Recreate** replaces the sandbox under the same name and keeps its volumes,
even if the new build fails. It checks for retained volumes, a clean dev-setup
checkout and an upstream containing the local commits. It reuses the branch,
repository and Rex host. **Files outside the volumes are lost.**
Copy them first with `sbx cp NAME:/home/agent/PATH .`. If the kit changes a
volume's size or path, restore the compatible kit settings before retrying.

### Rex

- **Keep the Rex app's Remote Control off** (Settings > General). With it on,
  any process in a connected sandbox can run actions in the Mac app. Key
  bindings don't need it: they run on the Mac's server and reach sandbox
  sessions through it (`dotfiles/config/rex/lib/server.lua`).
- In a sandbox, `Cmd-j` always opens a new session, since the app can't switch
  to a sandbox session by ID. It asks the app for New Session, which the app
  shows, and `dotfiles/config/rex/scripts/show-new-session` puts a shell in the
  directory in it and names it. A session already open for the directory stays
  as it is; pick it in the sidebar. The helper logs to
  `~/.local/state/rex/show-new-session.log`.
- Sessions are named after their directory, or `<repo>/<branch>` for a
  worktree. Agents don't rename them (`rex skill setup
  --session-naming=false`), so `Cmd-j` on the Mac finds a directory's session
  again.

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

## Tasks, worktrees, agents and reviews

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

**Finish.** Merge or push as usual, then `git worktree remove
~/workspace/app.worktrees/fix-x`, `git branch -d fix-x` and `rex kill
app/fix-x`.

Worktrees in one sandbox are for organization only: every agent there can
read and change all of them.

### Trying Workmux alongside workspace

Run [Workmux](https://workmux.dev/guide/rex/) inside a Rex terminal in the
repository on the Mac or in a sandbox. It uses the same worktree directories
as `git wt` and creates separate Rex sessions prefixed with `wm-`. Keep
Remote Control off and use `Cmd-K` to select the session, e.g.
`wm-app/try-workmux`. The launching shell stays where it was.

```sh
workmux add try/workmux --dry-run  # preview the path, session and setup
workmux add try/workmux            # Claude, Editor and Shell
workmux close try-workmux          # end the session, keep the worktree and branch
workmux open try-workmux           # reopen using the directory name
```

The [defaults](dotfiles/config/workmux/config.yaml) copy `mise.local.toml`
when present. To try the [Coco layout](dotfiles/config/workmux/projects/coco.yaml)
from Coco, pass the personal config to both `add` and `open`. Creating the
worktree runs `mise exec -- bin/setup --skip-server` before opening Codex,
Editor, Server (with jobs on the right), Console and Shell.

```sh
workmux add try/coco --config ~/.config/workmux/projects/coco.yaml
```

Use one launcher per branch. Separate sessions for the same worktree share
files, and removing that worktree affects both.

### Resuming work

Disconnecting the Rex app leaves processes running. After a restart Rex
uses its [resume rules](dotfiles/config/rex/init.lua) to reopen Claude Code,
Codex, opencode and Neovim. In a sandbox, plain `codex` and `opencode`
commands can reopen the latest chat for their directory or project.
Two panes may resume the same chat. Check the conversation before continuing.
Use `codex resume --last` or `opencode --continue` if needed.
[TODO.md](TODO.md) tracks sandbox restart testing.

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

### Upgrading dependencies

mise tools (`mise.lock`) and Neovim plugins (`lazy-lock.json`) change only
through reviewed lockfile commits. mise takes only releases at least seven
days old (`minimum_release_age`, a global setting that also applies to
projects); exact pins such as Node and Ruby are not filtered.

Try upgrades in a disposable container, never on the Mac:

```sh
script/playground                     # shell in a fresh container; exit removes it
  mise upgrade aqua:openai/codex        # full tool name, as in config.toml
  nvim, then :Lazy update vim-test
  git diff; script/verify; test/run
script/playground --out ~/locks       # also copy changed lockfiles out on exit
script/playground --pr 42             # main plus a proposal's lockfile
script/playground --pr 42 -- test/run # a command instead of the shell
```

Every Monday (or on demand), `dependency-proposals.yml` runs
`mise lock --global --bump` and `Lazy! update` in fresh containers and opens a
draft pull request per changed lockfile, unless one is still open. It starts
`ci.yml` on the branch, since pull requests opened by the workflow token run
no CI themselves. Opening them needs Settings > Actions > General > "Allow
GitHub Actions to create and approve pull requests".

Review with the `review-dependencies` skill (`$review-dependencies 42`, or a
local diff), merge, then `script/update` elsewhere and `script/sandbox update`.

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

**Appearance.** On macOS, `tt` toggles the system appearance. Rex follows
it on Auto. Neovim uses its background setting to select Tokyo Night Day or
Night. Configure Codex and opencode independently.

## Package management

| Source | Responsible for | Defined in |
| --- | --- | --- |
| mise | Portable CLI tools and coding agents: Neovim, ripgrep, fd, fzf, gh, lazygit, jq, shellcheck, difftastic, Claude Code, Codex, opencode, Leaf, terminal-browser; Node and Ruby at pinned versions | `dotfiles/config/mise/config.toml`, versions in `mise.lock` |
| Homebrew | macOS applications and utilities, the shell foundation, Docker/sbx/Rex on the host, mise and rcm | `macos/Brewfile` |
| apt | Linux foundation: Bash, Git, certificates, libraries, build dependencies | `linux/packages.txt` |
| Vendor apt repositories | mise and the Rex server on Linux | `linux/bootstrap` |

Shared tools must run without a mise runtime, so binary backends are used
(`aqua:openai/codex` rather than npm). Claude Code's and opencode's
self-updaters are off; their versions change only through the lockfile.
Projects declare their own runtimes in `mise.toml`, `.ruby-version` or
`.node-version`, which take precedence over the global ones.
Go is project-specific. Run `mise use go@VERSION` in a project that needs it.

## Tests

```sh
test/run              # lint, dotfiles, shell, scripts and mock sandbox tests
test/run workspace    # real layouts on a temporary Rex server (needs rex)
test/run linux        # full bootstrap in a clean ubuntu:24.04 container (needs Docker)
```

Tests use throwaway home directories and reuse the invoking user's mise
installs (`DEV_SETUP_TEST_MISE_DATA_DIR` to change that). They never run
interactive or privileged macOS provisioning. CI runs the Linux container
test on x64 and arm64, and the default suites on macOS.

## Manual steps

Follow the [Mac checklist](macos/MANUAL.md) after bootstrap. Set up the
[GitHub and OpenAI credentials](#credentials-and-network) once per Mac.
For each sandbox, approve its credentials, sign in to Claude Code with
`/login`, add its Rex host in the app and trust Codex's hooks with `/hooks`.

See [TODO.md](TODO.md) for known issues and workarounds.
