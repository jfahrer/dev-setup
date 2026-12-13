# TODO

## Open issues

- [ ] sandbox: GitHub credential: sandboxes use the Mac's `gh auth token`
      (full account access, proxy-injected). Replace it with a fine-grained
      token limited to the repositories agents work on.
- [ ] sandbox: Map oMLX to 127.0.0.1:8000 with host-port@1 once sbx supports
      it, and drop sandbox/opencode.json
- [ ] rex: check that Codex and opencode come back after a sandbox restart
      (tested on the Mac only, by their resume records).
- [ ] rex: agents in a sandbox come back as their directory's latest chat,
      not their pane's own (dotfiles/config/rex/init.lua). Upstream fixes:
  - [ ] Rex: once a release trusts a reported path by the program's name,
        as Rex's docs describe (1.0.1 doesn't), drop resume.trust.codex-mise
        and rex_reload_config (script/lib/mise.sh).
  - [ ] opencode: its Rust client (opencode-native) reports the pane's own
        session; once it ships, use it and drop resume.trust.opencode-last.
  - [ ] Codex: never reports with danger-full-access (sandbox/codex.toml),
        on purpose: the agent could replace the program Rex restarts. Ask
        OpenAI for an option to report anyway inside an outer sandbox.
        Rejected for now: Codex permission profiles (a test profile in coco
        still got no report) and a hook that signs reports with the shell's
        token (complex).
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
- [ ] bash: Bash delete end of line not working (stty -a)
- [ ] nvim: review flow

## Automation worth adding later

- [ ] Weekly upgrade proposal: a scheduled macOS CI job that runs
      `script/upgrade`, then `test/run`, and opens a pull request with
      `mise.lock`, so approving an upgrade is a review.
- [ ] Project sandboxes: a kit argument (`project=URL`) that clones the
      repository to ~/workspace and runs `mise install` there on create.
- [ ] Desktop notifications when an agent in any sandbox waits for input
      (Rex reports agent status; nothing turns it into a notification yet).
- [ ] rex: Agent board - seeing all my agents at a glance
- [ ] dev: cli for system management, if script/ and script/sandbox stop
      being enough
