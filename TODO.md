# TODO

## Open issues

- [ ] sandbox: GitHub credential: sandboxes use the Mac's `gh auth token`
      (full account access, proxy-injected). Replace it with a fine-grained
      token limited to the repositories agents work on.
- [ ] sandbox: Map oMLX to 127.0.0.1:8000 with host-port@1 once sbx supports
      it, and drop sandbox/opencode.json
- [ ] codex: its own `workspace-write` sandbox treats a linked worktree's Git
      directory (in the main checkout's `.git`) as read-only, so `git commit`
      in a `git wt` worktree needs an approval (and fails in `codex exec`).
      Options: `sandbox_mode = "danger-full-access"` in sandbox/codex.toml
      (the sbx VM is the boundary), or `writable_roots` per project.
- [ ] rex: programs that don't come back after a Rex or sandbox restart
      (Claude Code does). Until fixed, restart them by hand.
  - [ ] Codex: rarely reports how to resume it (OSC 7577); the Mac's one
        report was rejected with `no_rule`. By hand: `codex resume --last`.
        Codex 0.177 runs sessions in a shared background server by default,
        whose hooks don't know the pane; sandboxes turn it off
        (sandbox/codex.toml), but Rex still didn't resume Codex there.
  - [ ] opencode: Rex has a built-in rule, but opencode doesn't report a
        session to resume. By hand: `opencode --continue`.
  - [ ] nvim: no Rex rule and no report. Could report from an autocmd and
        restore with LazyVim's session plugin (persistence.nvim).
- [ ] rex: ask Superlogical for Remote Control per host (sandboxes must not
      drive the Mac app), `session.select` across hosts (Cmd-j can't switch
      to a sandbox session), `rex.ui` prompts in the Mac app, and showing
      hosts added from the command line in the app
- [ ] leaf: Codex plan hook: Codex 0.177 calls Stop hooks with
      `last_assistant_message: null` in plan mode, so `leaf hook codex`
      never sees the `<proposed_plan>` (Leaf 0.21.2 too). Report to Leaf;
      until then Codex uses the leaf-plan skill.
- [ ] leaf: check Leaf's palette actions (Cmd-Shift-P, Leaf: ...) from the
      Rex app in a sandbox session; only tested on the Mac's own sessions.
- [ ] leaf: Excalidraws
- [ ] mac: Codex's shared background server is on, and it downloads its own
      releases (~/.codex/packages) past mise.lock. Turn it off like in
      sandboxes (/etc/codex/config.toml) unless the Codex app needs it.
- [ ] browser (PROJECT.md Phase 12): terminal-browser 0.19.0 works in Rex on
      the Mac, but not in a sandbox: Electron starts headless (unset the
      dangling WAYLAND_DISPLAY sbx sets), then the session closes at once
      with status 0, with or without Xvfb. Needs libnss3, libnspr4,
      libgtk-3-0t64, libasound2t64, libgbm1; installs from GitHub releases
      with mise. Ask upstream. Not installed anywhere until it works in
      sandboxes; then add it to the shared mise config with its libraries in
      linux/packages.txt, TERMINAL_BROWSER_NO_TELEMETRY=1, and its skill
      links (versioned paths) handled in the agents step. Leaf's browser
      uses it automatically.
- [ ] repo: remove script/migrate-dotfiles and reconcile's refusal of
      ~/.dotfiles links once no machine is left on ~/.dotfiles
- [ ] bash: Bash delete end of line not working (stty -a)
- [ ] bash: Update bash_it_profile to something non wanelo
- [ ] nvim: review flow

## Automation worth adding later

- [ ] Weekly upgrade proposal: a scheduled macOS CI job that runs
      `script/upgrade`, then `test/run`, and opens a pull request with
      `mise.lock` and `versions/`, so approving an upgrade is a review.
- [ ] Project sandboxes: a kit argument (`project=URL`) that clones the
      repository to ~/workspace and runs `mise install` there on create.
- [ ] Desktop notifications when an agent in any sandbox waits for input
      (Rex reports agent status; nothing turns it into a notification yet).
- [ ] rex: Agent board - seeing all my agents at a glance
- [ ] dev: cli for system management, if script/ and script/sandbox stop
      being enough
