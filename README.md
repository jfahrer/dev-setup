# dev-setup

The single source of truth for my personal development environment on macOS,
Debian/Ubuntu and Docker sandboxes: dotfiles, the shared mise toolchain,
macOS and Linux provisioning, and the sandbox kit.

It consolidates two earlier repositories, whose complete histories are
preserved here:

- [jfahrer/dotfiles](https://github.com/jfahrer/dotfiles) (now `dotfiles/`)
- [jfahrer/dev-mac](https://github.com/jfahrer/dev-mac) (now `macos/` and
  `script/`)

Scripts are safe to rerun: they do not clean packages, reset Git changes,
overwrite files they do not manage, or restart the Mac.

## Commands

| Command | Purpose | Changes |
| --- | --- | --- |
| `script/bootstrap` | Initial provisioning of a new Mac or Debian/Ubuntu machine | Machine-level settings, packages, everything below |
| `script/reconcile [STEP...]` | Apply the configuration in this checkout | Missing packages, Bash-it, dotfile links, mise tools, agent integrations, theme-sync agent |
| `script/update` | Pull approved changes (fast-forward only), then reconcile | Checkout, then as reconcile |
| `script/upgrade [tools] [bash-it] [vendor]` | Propose newer tool versions (Mac only) | `mise.lock`, `versions/`, installed tools; nothing is committed |
| `script/verify` | Read-only check of the development environment | Nothing |
| `macos/verify` | Read-only check of machine-level macOS settings (uses sudo) | Nothing |
| `test/run` | Automated checks (see [Tests](#tests)) | Nothing outside temporary directories |
| `script/sandbox` | Create, connect, update, restart, recreate and remove Docker sandboxes (Mac only; see [Docker sandboxes](#docker-sandboxes)) | Sandboxes, their volumes, Rex hosts |

Machine-level macOS settings (security, preferences, Dock, login shell,
software updates) are applied only by `script/bootstrap`. Routine updates
never reapply them. Reconcile never restarts Rex sessions or agents.

All lifecycle scripts reset `PATH` to system and package-manager locations
and run mise from the home directory. Project binstubs (`./bin`), `~/bin` and
a project's `mise.toml` therefore never affect provisioning.

## Layout

```
dev-setup/
├── install              # Public entry point: clone to ~/.dev-setup, run script/bootstrap
├── dotfiles/            # rcm-managed dotfiles (DOTFILES_DIRS in dotfiles/rcrc)
│   ├── bin/             # ~/bin: git wt, leaf-global, ...
│   ├── tag-macos/       # Linked only on macOS (theme scripts, Ghostty, global runtimes)
│   ├── tag-linux/       # Linked only on Linux (empty for now)
│   └── tag-sandbox/     # Linked only in Docker sandboxes (mise trust for ~/workspace)
├── bash-it/components   # Bash-it components to enable
├── versions/            # Pinned Bash-it revision; approved mise and Rex releases for Linux
├── macos/               # macOS-only provisioning
│   ├── bootstrap        # Initial provisioning of a Mac
│   ├── Brewfile
│   ├── packages         # Install missing Brewfile dependencies
│   ├── MANUAL.md        # Manual steps after bootstrap
│   ├── defaults         # Keyboard, Spotlight, Dock, clock, ... preferences
│   ├── security         # Touch ID sudo, firewall, FileVault, login message
│   ├── theme-sync       # Installs the dark-notify launchd agent
│   ├── verify           # Machine-level verification
│   └── launchd/
├── linux/               # Debian/Ubuntu provisioning
│   ├── bootstrap        # Initial provisioning: apt packages, mise and Rex repositories
│   ├── packages         # Install missing apt packages
│   └── packages.txt
├── sandbox/             # Docker sandbox kit (sbx)
│   ├── kit.yaml         # Capabilities: hooks, volumes, Rex port, credentials, network allowlist
│   ├── kit.dockerfile   # Base image (sbx's shell image, unchanged)
│   ├── bootstrap        # Provisioning inside a new sandbox (install hook)
│   ├── startup          # Starts the sandbox's Rex server (startup hook, every start)
│   ├── codex.toml       # /etc/codex/config.toml: no Codex sandbox, shared server or self-updates
│   └── opencode.json    # opencode override: oMLX through the sbx proxy
├── script/              # Shared lifecycle commands (see above)
│   ├── lib/             # common.sh, dotfiles.sh, bash-it.sh, mise.sh, agents.sh, vendor.sh
│   └── migrate-dotfiles # One-time move of symlinks from ~/.dotfiles
├── test/                # Automated checks
└── .github/workflows/   # CI
```

Only `dotfiles/` is linked into the home directory. Provisioning code lives
outside it, so rcm never sees it.

## Install on a new Mac

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/jfahrer/dev-setup/main/install)"
```

To inspect everything before running it:

```sh
git clone https://github.com/jfahrer/dev-setup.git ~/.dev-setup
less ~/.dev-setup/macos/bootstrap
~/.dev-setup/script/bootstrap
```

The bootstrap may stop for the Xcode Command Line Tools dialog. Let it finish,
then rerun the same command. Homebrew, `sudo`, FileVault, and the recovery
contact also require visible interaction.

After bootstrap, follow [macos/MANUAL.md](macos/MANUAL.md). You can run the
read-only verification again at any time with `~/.dev-setup/script/verify`.

## Install on Debian or Ubuntu

```sh
sudo apt-get install -y git
git clone https://github.com/jfahrer/dev-setup.git ~/.dev-setup
~/.dev-setup/script/bootstrap
```

`linux/bootstrap` needs root or sudo. It installs `linux/packages.txt`,
generates the `en_US.UTF-8` locale, and adds the mise and Rex apt
repositories. It then installs mise and the Rex server, runs
`script/reconcile` and `script/verify`. Language runtimes are not installed
globally on Linux; projects bring their own through mise. The Rex server is
installed but not started; starting it is part of the sandbox setup.

## Docker sandboxes

Agents run in [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/)
(`sbx`, a microVM per sandbox), each with the same environment as a Linux
machine provisioned from this repository, and its own Rex server that the
Mac's Rex app connects to. Create one persistent sandbox per project or
repository, and dedicated ones for work that needs stronger isolation. A
sandbox is a general-purpose development machine, not tied to one agent, and
independent of the Mac's filesystem: nothing is mounted; repositories are
cloned inside, under `~/workspace`.

```sh
script/sandbox create dev     # in a terminal: sbx asks to approve credentials
script/sandbox connect dev    # start it if stopped; refresh the Rex host
script/sandbox update [dev]   # script/update inside it (default: every running sandbox)
script/sandbox restart dev    # stop and start; ends running programs
script/sandbox recreate dev   # rebuild from the current kit, keeping its volumes
sbx stop dev                  # stop; sessions are restored at the next start
script/sandbox rm dev         # delete the sandbox, its volumes and Rex host
```

`sbx ls`, `sbx exec -it dev bash -l` (a shell without Rex) and the other `sbx`
commands work as usual. Options after the name in `create` go to `sbx create`
(`--memory 16g`, `--cpus 8`); `--ref BRANCH` provisions from another branch.

**Create.** sbx builds the kit in `sandbox/` and starts the VM. The kit's
install hook clones this repository (from GitHub, so only pushed commits)
to `~/.dev-setup` and runs `sandbox/bootstrap`: the `sandbox` rcm tag, the
ordinary `script/bootstrap` for Linux (which also sets up the agent
integrations), Codex's system configuration, and Neovim plugins at the
commits in `lazy-lock.json`. `~/.gitconfig` is left to sbx, which writes its
own settings there; shells read the managed Git configuration through
`GIT_CONFIG_GLOBAL`. Creating takes about four
minutes.

**Start.** On every start the kit's startup hook runs `sandbox/startup`,
which starts the Rex server with the sandbox's environment. The server
listens on its Unix socket and, without authentication, on port 7297, which
sbx publishes only on the Mac's loopback interface. `script/sandbox connect`
pins that publication to a fixed port (47300-47399, kept across restarts)
and registers it as the Rex host `sbx-NAME` for the `rex` command line.

**Volumes.** The kit gives each sandbox four volumes, which sbx keeps when
the sandbox is removed and attaches again to a new sandbox of the same name:
`~/workspace` (repositories, worktrees, uncommitted work), `~/.claude` and
`~/.codex` (conversations, agent settings, trusted hooks), and
`~/.local/state/rex` (the Rex server's identity and saved sessions).
`sbx volume ls --sandbox NAME` lists them. Everything else in a sandbox can
be rebuilt from this repository. Keep repositories under `~/workspace`; a
directory elsewhere in the home directory does not survive a recreation.

**Stop and remove.** `sbx stop` ends every process in the sandbox; the files,
installed tools and Rex sessions stay, and Rex restores the sessions (layout,
directories, fresh shells) at the next start. `script/sandbox rm` deletes the
sandbox, its volumes (sbx asks before each), including uncommitted work, and
its Rex host. `--keep-volumes` keeps the volumes for a later sandbox of the
same name.

### Updating sandboxes

Sandboxes are long-lived: changes reach them in place, and only changes to
the kit itself need a new sandbox.

| Change | Reaches a sandbox with | Running agents and sessions |
| --- | --- | --- |
| Dotfiles, Bash-it, Neovim, Rex and agent configuration | `script/sandbox update` | Keep running; new shells and programs see the change |
| mise tools (`mise.lock`): agents, Leaf, CLI tools | `script/sandbox update` | Keep running on their old version; restart them to switch |
| apt packages (`linux/packages.txt`) | `script/sandbox update` | Keep running |
| mise or Rex for Linux (`versions/mise`, `versions/rex`) | `script/sandbox update` | The Rex server keeps running the old version; reconcile and verify warn until `script/sandbox restart` |
| `sandbox/startup`, `sandbox/codex.toml` | `script/sandbox update`, then `script/sandbox restart` for `startup` | Startup runs again at the next start |
| `sandbox/kit.yaml` (network policy, credentials, ports, volumes, hooks), `kit.dockerfile` or the sbx base image | `script/sandbox recreate` | End; Rex restores the sessions and Claude Code its conversation |

`script/sandbox update` with no name updates every running sandbox and lists
the stopped ones. It is `script/update` inside each: a fast-forward of the
sandbox's own checkout from GitHub (so changes must be pushed first) and
`script/reconcile`. It refuses to run over uncommitted changes to the
checkout. It never restarts the Rex server, sessions or agents; when an
update needs a restart, the output says so.

**Restart** (`script/sandbox restart NAME`) is `sbx stop` and a start: every
program in the sandbox ends, then the startup hook starts the Rex server
again and Rex restores the sessions with fresh shells. Do it when no agent is
in the middle of work. Claude Code resumes its conversation by itself; resume
Codex with `codex resume --last`.

**Recreate** (`script/sandbox recreate NAME`) removes the sandbox and creates
it again from the current kit under the same name. It refuses when the
sandbox's dev-setup checkout has uncommitted or unpushed changes, keeps the
branch that checkout tracks, and keeps the Rex port, so the Rex app's host
entry still works. The four volumes come back: repositories, worktrees and
uncommitted work, agent conversations (`claude --continue`, `codex resume
--last`) and Rex sessions. Everything else is provisioned again, as in
`create`, which takes a few minutes. Lost are files outside the volumes, such
as caches in `~/.cache` and language runtimes that mise built for projects
(installed again on first use). Copy anything else out first with
`sbx cp NAME:/home/agent/PATH .`. A changed volume size in `kit.yaml` makes
sbx refuse to recreate until the old volume is removed (`sbx volume rm`).

New and updated sandboxes converge: both run the same `script/reconcile`
from the same commit, and `script/verify` checks each outcome against that
commit, except the Linux mise and Rex releases (see [Package
management](#package-management)).

### Rex

After creating a sandbox, add it to the Rex app by hand, once (Add Remote
Host..., with the address `script/sandbox` prints): the app doesn't show hosts
added from the command line. The address keeps its port across restarts. On
the command line, use `rex -S sbx-NAME ...`. Inside a sandbox, `rex` and the
agents talk to the sandbox's own server.

- **Keep the Rex app's Remote Control off** (Settings > General). With it on,
  any process in a connected sandbox can run actions in the Mac app, such as
  changing the command local terminals start with or opening URLs. Key
  bindings don't need it: they run on the Mac's server and reach sandbox
  sessions through it (`dotfiles/config/rex/lib/server.lua`).
- `Cmd-j` in a sandbox session lists and creates sessions in the sandbox, but
  the app can't switch to a sandbox session by ID: pick it in the sidebar.
- Sessions are named after their project directory, or `<repo>/<branch>` for
  a worktree (`Cmd-j`). Agents don't rename them (`rex skill setup
  --session-naming=false`), so `Cmd-j` finds a directory's session again.

### Credentials and network

Credentials stay on the Mac. sbx injects them into requests at its proxy,
and the sandbox only sees placeholders:

```sh
sbx secret set github --command 'gh auth token'   # GitHub (see TODO.md)
sbx secret set openai --oauth                      # Codex (ChatGPT sign-in)
```

`sandbox/startup` points Codex at whichever OpenAI credential sbx provides
(placeholder API key, or the ChatGPT backend with a sentinel token). Claude
Code signs in inside the sandbox (`/login`); sbx catches the tokens at its
proxy and leaves placeholders in `~/.claude/.credentials.json`. sbx asks which credentials a sandbox may use when it is
created interactively. No SSH keys or agent are forwarded.

The network policy is sbx's Balanced policy plus the hosts in `kit.yaml`
(GitHub, Debian, mise, Rex, Anthropic, OpenAI, and oMLX on the Mac). Allow
more per sandbox with `sbx policy allow network --sandbox NAME HOST:PORT`; a
service on the Mac's loopback is `localhost:PORT` in a rule and
`host.docker.internal:PORT` inside the sandbox. opencode reaches oMLX that
way: `sandbox/opencode.json` (through `OPENCODE_CONFIG`) overrides only its
address. opencode keeps a background service (`opencode serve --service`);
stop it after changing its configuration.

## Tasks: worktrees, agents and reviews

One persistent sandbox per project (or the Mac), one Git worktree per task,
one Rex session per worktree. Everything below is plain Git, Rex, Leaf and
the agents' own commands; the only helper is `git wt`.

**Layout.** Repositories are cloned to `~/workspace/REPO`. Worktrees live
next to the clone, outside it, so no tool in the main checkout sees them:

```
~/workspace/app                  # main checkout
~/workspace/app.worktrees/fix-x  # branch fix-x
~/workspace/app.worktrees/feat-y # branch feat/y (a / becomes -)
```

**Start a task.**

```sh
cd ~/workspace/app
git wt fix-x            # new branch from HEAD, or check out fix-x / origin/fix-x
```

`git wt` prints the worktree's path and copies an untracked
`mise.local.toml` from the main checkout. Then `Cmd-j` lists the worktree
(in place of `app.worktrees`) and opens its session, `app/fix-x`; or, on the
command line, `rex -S sbx-NAME new app/fix-x --cwd ~/workspace/app.worktrees/fix-x`.
Agents don't rename sessions, so `Cmd-j` finds the same session again.

In the worktree's session, start an agent as usual (`claude`, `codex`), as
many as the task needs, in more tabs or panes. Each worktree uses its own
`mise.toml` versions and `./bin` binstubs; in sandboxes, mise trusts every
configuration under `~/workspace` without `mise trust`. The first agent run
in a repository asks to trust it; that covers all its worktrees.

**Review plans.** Leaf's hooks hand Claude Code's plan (plan mode, when it
asks to exit) to a Leaf pane beside the agent. Go through it block by block:
`c` comments a line, `V` a selection, `B` a block, then `S` sends the
review: approve, or request changes, which the agent addresses before it
asks again. Codex's plan hook doesn't fire with Codex 0.177 (see TODO.md);
ask Codex to hand its plan to Leaf instead ("review the plan in leaf"):
its `leaf-plan` skill writes it to a file and runs `leaf plan --wait`.

**Review changes.** Ask the agent for a review ("hand me the change in
leaf"): its `leaf-review` skill runs `leaf review`, and the verdict and
line comments go back to it. By hand, in any pane of the worktree:
`leaf diff` (working tree), `leaf diff --staged`, `leaf diff --branch`
(against the merge base), `leaf diff --base main`, or `leaf pr`. With a
document, `leaf FILE` reads Markdown, HTML, PDFs and office files; select
text and press `@` to ask the agent about it. Agents ask permission to run
`leaf plan` and `leaf review` the first time in a repository; allow them
for the repository.

**Resume.** Agents keep running when the Rex app disconnects. After a
sandbox restart, Rex restores the sessions, and Claude Code resumes its
conversation by itself. Codex doesn't yet: run `codex resume --last` in the
worktree, which picks that worktree's latest conversation. `claude
--continue` does the same for Claude Code.

**Finish.** Merge or push the branch as usual (`gh pr create`, `leaf pr`),
then remove the worktree and its session:

```sh
git worktree remove ~/workspace/app.worktrees/fix-x
git branch -d fix-x
rex kill app/fix-x       # or close it in the Rex app
```

Worktrees in one sandbox are for organization only: every agent there can
read and change all of them. Use a separate sandbox when a task needs
isolation.

### Agent integrations

`script/reconcile` (its `agents` step) runs the tools' own setup on every
machine, so the agents' configuration follows the locked versions:

- `rex skill setup --session-naming=false`: Rex's skill, and session hooks
  that tell Claude Code and Codex which pane they run in, report their
  status, and let Rex resume them;
- `leaf agent setup`: Leaf's plan-review hooks and its skills (`leaf`,
  `leaf-plan`, `leaf-review`, ...). The hooks run `~/bin/leaf-global`, which
  starts the locked Leaf from any directory, so they keep working across
  Leaf upgrades;
- `leaf rex install`, written to `~/.local/share/dev-setup/leaf-rex/` and
  loaded by `dotfiles/config/rex/init.lua`: Leaf's command palette actions
  (Leaf: Review Diff, Open Document, Review This Branch, ...).

These write machine-local files (`~/.claude/settings.json`,
`~/.codex/hooks.json`, skills in `~/.claude/skills` and `~/.agents/skills`)
and change only their own entries. Codex asks to trust a new or changed hook
once (`/hooks` in Codex). In sandboxes, `/etc/codex/config.toml` links to
`sandbox/codex.toml`, which turns off Codex's own sandbox (the sbx VM is
the boundary; Codex's sandbox kept commits in `git wt` worktrees from
working), and keeps Codex from handing sessions to a shared background
server (whose hooks can't see the agent's pane) and from downloading its own
updates.

## Migrating from ~/.dotfiles

Machines set up before the consolidation have their dotfiles linked to the
separate `~/.dotfiles` checkout. Move those links to this repository with:

```sh
git clone https://github.com/jfahrer/dev-setup.git ~/.dev-setup
~/.dev-setup/script/migrate-dotfiles --dry-run   # review first
~/.dev-setup/script/migrate-dotfiles
```

The migration:

- refuses to run while `~/.dotfiles` has modified or untracked files that are
  not in this repository; commit or copy them over first;
- replaces only symlinks that point into `~/.dotfiles`, including the
  `~/.config/nvim` and `~/.config/rex` directory links and `~/.rcrc`;
- leaves regular files, symlinks pointing elsewhere, missing links, and stale
  links untouched and lists them;
- never modifies or deletes `~/.dotfiles`.

Open a new shell afterwards and run `script/verify`. To undo the migration,
run `~/.dev-setup/script/migrate-dotfiles --rollback`. Once you are satisfied,
remove the stale links it reports and archive `~/.dotfiles`.

`script/reconcile` refuses to link dotfiles until the migration is done.

## Automated changes

The public `install` entry point clones this repository to `~/.dev-setup` and
runs `script/bootstrap`. On a Mac, `macos/bootstrap` performs all of the
following actions.

### macOS and developer tools

- Refuses to run on operating systems other than macOS.
- Requests the Xcode Command Line Tools when they are missing and stops so the
  installation can be completed before the bootstrap is rerun.
- Accepts the Xcode license when full Xcode is installed.
- Installs Homebrew when it is missing.
- Installs every available macOS software update without automatically
  restarting the Mac. The script reports when a restart is required.

### Homebrew packages and applications

`macos/packages` installs the formulae and casks declared in
`macos/Brewfile` that are missing. Installed packages are not upgraded.

### Shell, dotfiles, and language tools

- After the formulae are installed, it registers the Homebrew `bash` in
  `/etc/shells` (using `sudo`, without duplicating an existing entry) and
  changes the current account's default login shell to it. The new shell
  applies to new terminal sessions.
- Runs `script/reconcile`, which:
  - clones Bash-it to `~/.bash-it` at the revision in `versions/bash-it` and
    enables the components in `bash-it/components`. Bash-it's own installer is
    never run, so it cannot replace the managed `~/.bash_profile`. A checkout
    with local changes is never moved to another revision;
  - links the shell, Git, editor, Ghostty, Rex, mise, Neovim, opencode, and
    other configuration with rcm (see [Dotfiles](#dotfiles));
  - installs the mise toolchain at the versions in `mise.lock`;
  - installs the theme-sync launchd agent, reloading it only when its
    definition changes.

### Security (`macos/security`)

- Enables Touch ID authentication for `sudo` in `/etc/pam.d/sudo_local`,
  creating that file from Apple's template when necessary.
- Requires the account password immediately after the screen locks.
- Enables the macOS application firewall.
- Sets the login-window message to `Found this computer? Please contact
  <RECOVERY_CONTACT>.`, prompting for the contact when the environment
  variable is not supplied.
- Enables FileVault for the current user when it is off and verifies that a
  personal recovery key exists. When FileVault is newly enabled, the recovery
  key is written with mode `0600` to
  `~/Desktop/FileVault Recovery Key.txt`; it must then be moved to secure
  storage as described in `macos/MANUAL.md`.

### Keyboard and macOS preferences (`macos/defaults`)

- Sets keyboard repeat rate (`KeyRepeat = 2`).
- Enables full keyboard access for controls (`AppleKeyboardUIMode = 3`).
- Maps the built-in keyboard's Caps Lock key to Control, both persistently and
  for the current login session.
- Changes Spotlight search to Control-Option-Space.
- Disables the Mission Control Control-Up and Control-Down shortcuts.
- Prevents Time Machine from offering newly attached disks for backup.
- Displays the menu-bar clock as abbreviated weekday, month, day, time with
  seconds, and AM/PM.
- Shows the input-source menu at the login window.
- Restarts `cfprefsd`, `pbs`, Spotlight, SystemUIServer, and Dock so changed
  preferences are reloaded. It does not restart the Mac.

### Dock

- Removes Maps, Mail, Music, Pages, Numbers, TV, Keynote, Phone, and Games from
  the Dock when present.
- Pins Brave Browser, Ghostty, and 1Password to the Dock.

### Verification and reruns

At the end, `macos/verify` checks Dock contents, Caps Lock mapping, security
settings, FileVault, macOS defaults, symbolic shortcuts, and pending software
updates. `script/verify` then checks Homebrew dependencies, the login shell,
Bash-it, dotfile links, the installed mise toolchain, shell startup in
interactive and non-interactive shells, and the theme-sync agent.
Verification does not repair failed outcomes; it reports them and exits
unsuccessfully.

Existing Git checkouts and their local changes are preserved. The scripts do
not clean packages, reset repositories, overwrite a non-Git path expected to
contain a checkout, or restart the Mac.

## Overrides

- `DEV_SETUP_REPO_URL` and `DEV_SETUP_DIR` point the public installer at a fork
  or a different checkout directory. `dotfiles/rcrc` uses `DEV_SETUP_DIR`
  (default `~/.dev-setup`) to find the dotfiles; the lifecycle scripts set it
  to their own checkout. Set it in the environment when running `rcup` by
  hand from a checkout elsewhere.
- `BASH_IT_REPO_URL` changes the Bash-it clone URL.
- `BASH_IT_DIR` changes the Bash-it checkout location.
- `RECOVERY_CONTACT` supplies the email address or phone shown at login. If it
  is omitted, the security script prompts for it. Never commit the value here.
- `LEGACY_DOTFILES_DIR` changes the checkout `script/migrate-dotfiles` migrates
  from (default `~/.dotfiles`).

## Everyday changes

**Configuration** (dotfiles, Brewfile, `linux/packages.txt`, mise tools to
add or remove): installed dotfiles are symlinks into this checkout, so edits
take effect immediately on the machine where you make them. Run
`script/reconcile` after adding files, packages or tools, then commit and
push. Other machines pick the change up with `script/update`.

**Upgrading tools** happens on the Mac, which loads every mise configuration
file:

1. `script/upgrade` resolves newer versions of the mise tools within their
   specifiers (`latest`, or a major version such as `node = "26"`). It
   installs them and records them, with checksums for every platform, in
   `mise.lock`. It also pins Bash-it's newest upstream revision, and
   approves the newest mise and Rex releases for Linux (`versions/mise`,
   `versions/rex`). Run `script/upgrade tools`, `bash-it` or `vendor` for
   only one of them.
2. Test: open a new shell, run `script/verify` and `test/run`.
3. Approve: commit `mise.lock` and `versions/` and push.
4. Distribute: `script/update` on every other machine, and `script/sandbox
   update` for the sandboxes, install exactly the approved versions. Running
   agents keep their version until restarted; a new Rex server needs
   `script/sandbox restart`.

**Rolling back**: revert the commit (or `git checkout` the files before
committing) and run `script/reconcile`. mise switches back to the previous
locked versions, which stay installed until `mise prune`. Bash-it checks out
the previous revision.

Homebrew packages are not version-locked. `script/reconcile` only installs
missing ones; upgrade them deliberately with `brew upgrade`.

**Local changes on a machine** are never discarded. `script/update` refuses to
pull over uncommitted changes to tracked files or a diverged branch.
`script/reconcile` refuses to replace a file that rcm does not manage, and
stops listing the conflicts instead.

## Dotfiles

`dotfiles/rcrc` selects `tag-macos/` or `tag-linux/` by operating system, in
addition to the shared files. Machine-local additions, such as a `sandbox`
tag, go into `~/.rcrc.local` (for example `TAGS="$TAGS sandbox"`), which is
not part of the repository.

`script/reconcile` links missing dotfiles, and removes dangling links into
`dotfiles/` that are left behind when a file moves or is deleted. It never
replaces an existing file or a link that points elsewhere; it lists them and
fails. Move such a file's contents into a local override (below) or into the
repository, then rerun it.

Local overrides that stay out of the repository:

| File | Loaded by | Use |
| --- | --- | --- |
| `~/.bash_env.local` | `~/.bash_env` (every shell) | Machine-wide environment variables |
| `~/.bash_profile.local` | `~/.bash_profile` (login shells) | Anything else for login shells |
| `~/.aliases_local` | `~/.bashrc` (interactive shells) | Local aliases |
| `~/.gitconfig.local` | `~/.gitconfig` | Git identity or credentials per machine |
| `~/.rcrc.local` | `dotfiles/rcrc` | Extra rcm tags or excludes |
| `mise.local.toml` | mise, per project | Project environment variables (below) |

## Shell startup

- `~/.bash_profile` (login shells) loads `~/.bashrc` and then
  `~/.bash_profile.local`.
- `~/.bashrc` loads `~/.bash_env` and, in interactive shells only, the
  aliases, completions, fzf, Bash-it and the mise hook. Linux terminals and
  Rex usually start non-login shells, which read only `~/.bashrc`.
- `~/.bash_env` sets the environment and `PATH`. In order, PATH holds
  `./bin`, `~/bin`, the mise shims, `~/.local/bin`, Homebrew, and the system
  directories.

Processes that never run the interactive mise hook find mise-managed tools
through the shims: agents, editors, services and scripts that inherit the
environment. Interactive shells run `mise activate`, which puts the
tool directories in front and switches versions per project directory. While
mise activates, `./bin` and `~/bin` are removed from PATH and re-added
afterwards. This keeps project binstubs ahead of mise tools.

Nothing is installed or updated during shell startup. An interactive login
shell starts in about 170 ms, including inside large Git repositories.

## Package management

| Source | Responsible for | Defined in |
| --- | --- | --- |
| mise | Portable development tools and coding agents: Neovim, ripgrep, fd, fzf, gh, lazygit, jq, shellcheck, difftastic, Claude Code, Codex, opencode, Leaf | `dotfiles/config/mise/config.toml`, versions in `dotfiles/config/mise/mise.lock` |
| mise (macOS only) | Global language runtimes: Go, Node, Ruby | `dotfiles/tag-macos/config/mise/conf.d/runtimes.toml` |
| Homebrew | macOS applications, macOS utilities, foundational shell tools, Docker/Rex host components, bootstrap dependencies (mise, rcm) | `macos/Brewfile` |
| apt | Linux foundation: Bash, Git, certificates, libraries, build dependencies | `linux/packages.txt` |
| Vendor apt repositories | mise and the Rex server on Linux | `linux/bootstrap`, approved releases in `versions/mise`, `versions/rex` |

The shared mise configuration keeps versions loose (`latest`). The exact
approved versions, with checksums for macOS arm64 and Linux x64/arm64, are
recorded in `mise.lock`. `mise.lock` is linked into `~/.config/mise/`, so
mise writes it straight into this repository.

Language runtimes are global only on the Mac. Elsewhere, projects declare
them in their own `mise.toml`, `.ruby-version`, or `.node-version`. Project
versions always take precedence over the global ones.

The mise and Rex apt repositories serve only their newest release, so an
exact version can't be installed. `script/reconcile` upgrades an older
installation once a newer release is approved in `versions/`. A machine
provisioned after a new release gets that release, and `script/verify` warns
until it is approved (`script/upgrade vendor`). The base image's other Debian
packages are not version-locked either.

Tools in the shared set must run without a mise runtime, so binary backends
are used (`aqua:openai/codex` rather than mise's npm default). Claude Code's
self-updater is disabled through mise's `[env]`, and opencode's through its
config. Their versions change only through the lockfile.

## Project environment variables

Put project-specific variables in a `mise.local.toml` at the project root
(ignored globally by `dotfiles/gitignore`):

```toml
[env]
DATABASE_URL = "postgres://localhost/myapp_dev"
```

mise refuses the file until you run `mise trust` in the project, then sets the
variables whenever a shell enters the project directory and unsets them on
leaving. The file is untracked, so each Git worktree needs its own copy (and
its own `mise trust`). This replaces the old `.bash_env.local` files that
were sourced in tmux sessions. Machine-wide variables still belong in
`~/.bash_env.local` or `~/.bash_profile.local`.

## Tests

```sh
test/run              # lint, dotfiles, shell, scripts (a few seconds)
test/run linux        # full bootstrap in a clean ubuntu:24.04 container (needs Docker)
```

| Suite | Covers |
| --- | --- |
| `lint` | shellcheck on all provisioning code; errors only for existing shell dotfiles |
| `dotfiles` | Linking into an empty home, platform and local tags, conflict reporting without overwriting, stale-link cleanup, refusal of legacy links, `migrate-dotfiles` migration, dry run and rollback |
| `shell` | Interactive login and non-login shells, non-interactive shells and inheriting processes: tool resolution, Bash-it, mise hook, key bindings, `./bin` precedence, project `mise.toml`, nested shells, startup time |
| `scripts` | Scripts refusing to run on the wrong platform, binstubs and project `mise.toml` ignored by provisioning, `script/update` fast-forward and refusals |
| `linux` | `script/bootstrap` on a clean machine, a second reconcile that changes nothing, `script/verify`, locked versions, and the suites above inside the container |

Tests use throwaway home directories and never touch the real home's
dotfiles, packages, launchd agents or macOS settings. They reuse the invoking
user's mise installs (`~/.local/share/mise`) instead of downloading every
tool again; set `DEV_SETUP_TEST_MISE_DATA_DIR` to use another directory.
Interactive and privileged macOS provisioning (`macos/bootstrap`,
`macos/security`, `macos/defaults`) is never run automatically; check it with
`macos/verify`.

CI (`.github/workflows/ci.yml`) runs the Linux container test on x64 and
arm64, and the other suites on macOS.

## Known limitations and manual steps

Open issues and their workarounds are tracked in [TODO.md](TODO.md).

**Manual steps that remain:**

- After a Mac bootstrap, [macos/MANUAL.md](macos/MANUAL.md): accounts,
  1Password, Alfred, Rex themes, the dark-notify login item.
- Once per Mac: `sbx secret set` for GitHub and OpenAI. Once per sandbox:
  approve its credentials when it is created, sign Claude Code in
  (`/login`), add its Rex host in the Rex app, and trust Codex's hooks
  (`/hooks`). Agents ask once per repository to run `leaf plan` and
  `leaf review`.

**Limitations:**

- No browser in sandboxes: terminal-browser (also Leaf's browser) doesn't
  run there yet, so agents can't drive a browser in a sandbox and you can't
  watch one (PROJECT.md phase 12). On the Mac it works inside Rex.
- Rex app: keep Remote Control off while sandboxes are connected; it applies
  to every host. Hosts added on the command line don't show in the app.
  `Cmd-j` can't switch to a sandbox session.
- Codex doesn't resume after a Rex or sandbox restart (`codex resume
  --last`) and its plan hook doesn't fire (use the `leaf-plan` skill).
  opencode and Neovim don't resume either.
- Sandboxes reach GitHub with the Mac's full `gh` token, injected by the sbx
  proxy; the sandbox never sees it, but it isn't limited to some repositories.
- The kit is read when a sandbox is created: changes to `sandbox/kit.yaml`
  need `script/sandbox recreate`, and sandboxes only see pushed commits.
- Not version-locked: Homebrew packages (including the Mac's Rex and mise),
  Debian packages, and the Linux mise and Rex releases beyond the approval
  check described in [Package management](#package-management).
- Clean macOS provisioning isn't tested automatically: CI runs the dotfiles,
  shell and script suites on macOS, but `macos/bootstrap`, `macos/security`
  and `macos/defaults` only run by hand; check them with `macos/verify`.

## Cheat sheets

Key bindings are documented in [dotfiles/README.md](dotfiles/README.md).
