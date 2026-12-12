# dev-setup

The single source of truth for my personal development environment: dotfiles,
shared tooling configuration, and macOS provisioning.

It consolidates two earlier repositories, whose complete histories are
preserved here:

- [jfahrer/dotfiles](https://github.com/jfahrer/dotfiles) (now `dotfiles/`)
- [jfahrer/dev-mac](https://github.com/jfahrer/dev-mac) (now `macos/` and
  `script/`)

Scripts are safe to rerun: they do not clean packages, reset Git changes, or
restart the Mac.

## Layout

```
dev-setup/
├── install              # Public entry point: clone to ~/.dev-setup, run script/bootstrap
├── dotfiles/            # rcm-managed dotfiles (DOTFILES_DIRS in dotfiles/rcrc)
├── macos/               # macOS-only provisioning
│   ├── Brewfile
│   ├── MANUAL.md        # Manual steps after bootstrap
│   ├── defaults         # Keyboard, Spotlight, Dock, clock, ... preferences
│   ├── security         # Touch ID sudo, firewall, FileVault, login message
│   ├── theme-sync       # Installs the dark-notify launchd agent
│   └── launchd/
└── script/
    ├── bootstrap        # Full machine provisioning (macOS only for now)
    ├── setup            # Link dotfiles with rcm and install theme-sync
    ├── verify           # Read-only verification
    └── migrate-dotfiles # One-time move of symlinks from ~/.dotfiles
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
less ~/.dev-setup/script/bootstrap
~/.dev-setup/script/bootstrap
```

The bootstrap may stop for the Xcode Command Line Tools dialog. Let it finish,
then rerun the same command. Homebrew, `sudo`, FileVault, and the recovery
contact also require visible interaction.

After bootstrap, follow [macos/MANUAL.md](macos/MANUAL.md). You can run the
read-only verification again at any time with `~/.dev-setup/script/verify`.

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

`script/setup` refuses to run until the migration is done, because its
`rcup -f` would otherwise force-replace links that still point to
`~/.dotfiles`.

## Automated changes

The public `install` entry point clones this repository to `~/.dev-setup` and
runs `script/bootstrap`. The bootstrap performs all of the following actions.

### macOS and developer tools

- Refuses to run on operating systems other than macOS.
- Requests the Xcode Command Line Tools when they are missing and stops so the
  installation can be completed before the bootstrap is rerun.
- Accepts the Xcode license when full Xcode is installed.
- Installs Homebrew when it is missing.
- Installs every available macOS software update without automatically
  restarting the Mac. The script reports when a restart is required.

### Homebrew packages and applications

`brew bundle` installs the formulae and casks declared in `macos/Brewfile`.

### Shell, dotfiles, and language tools

- After the formulae are installed, it registers the Homebrew `bash` in
  `/etc/shells` (using `sudo`, without duplicating an existing entry) and
  changes the current account's default login shell to it. The new shell
  applies to new terminal sessions.
- Clones Bash-it to `~/.bash-it` with a shallow checkout. An existing checkout
  and any local changes in it are preserved.
- Runs `script/setup`, which runs `rcup` with `dotfiles/rcrc` to link the
  shell, Git, editor, Ghostty, Rex, mise, Neovim, opencode, and other
  configuration into the home directory, then installs the theme-sync launchd
  agent.
- Runs `mise install` using the dotfiles-managed global configuration.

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

At the end, `script/verify` checks Homebrew dependencies, the login shell,
Bash-it, dotfile links into this checkout, mise discovery, Dock contents,
Caps Lock mapping, security settings, FileVault, macOS defaults, symbolic
shortcuts, and pending software updates. Verification does not repair failed
outcomes; it reports them and exits unsuccessfully.

Existing Git checkouts and their local changes are preserved. The scripts do
not clean packages, reset repositories, overwrite a non-Git path expected to
contain a checkout, or restart the Mac.

## Overrides

- `DEV_SETUP_REPO_URL` and `DEV_SETUP_DIR` point the public installer at a fork
  or a different checkout directory. `DOTFILES_DIRS` in `dotfiles/rcrc`
  assumes `~/.dev-setup`; adjust it when using another location.
- `BASH_IT_REPO_URL` changes the Bash-it clone URL.
- `BASH_IT_DIR` changes the Bash-it checkout location.
- `RECOVERY_CONTACT` supplies the email address or phone shown at login. If it
  is omitted, the security script prompts for it. Never commit the value here.
- `LEGACY_DOTFILES_DIR` changes the checkout `script/migrate-dotfiles` migrates
  from (default `~/.dotfiles`).

## Package management

| Source | Responsible for | Defined in |
| --- | --- | --- |
| mise | Portable development tools and coding agents: Neovim, ripgrep, fd, fzf, gh, lazygit, jq, shellcheck, difftastic, Claude Code, Codex, opencode, Leaf | `dotfiles/config/mise/config.toml`, versions in `dotfiles/config/mise/mise.lock` |
| mise (macOS only) | Global language runtimes: Go, Node, Ruby | `dotfiles/tag-macos/config/mise/conf.d/runtimes.toml` |
| Homebrew | macOS applications, macOS utilities, foundational shell tools, Docker/Rex host components, bootstrap dependencies (mise, rcm) | `macos/Brewfile` |
| apt | Linux foundation: Bash, Git, certificates, libraries, build dependencies | `linux/packages.txt` |
| Vendor apt repositories | mise and the Rex server on Linux | `linux/bootstrap` |

The shared mise configuration keeps versions loose (`latest`). The exact
approved versions, with checksums for macOS arm64 and Linux x64/arm64, are
recorded in `mise.lock`. `mise.lock` is linked into `~/.config/mise/`, so
mise writes it straight into this repository.

Language runtimes are global only on the Mac. Elsewhere, projects declare
them in their own `mise.toml`, `.ruby-version`, or `.node-version`. Project
versions always take precedence over the global ones.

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

## Cheat sheets

Key bindings are documented in [dotfiles/README.md](dotfiles/README.md).
