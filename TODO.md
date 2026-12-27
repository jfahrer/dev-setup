# TODO

## Open issues

- [ ] sandbox: Persist bash history file
- [ ] sandbox: Persist opencode state across re-creations
- [ ] agnets: Manage skills across harnesses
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
  - [ ] Codex: never reports with danger-full-access (agents/codex/sandbox.toml),
        on purpose: the agent could replace the program Rex restarts. Ask
        OpenAI for an option to report anyway inside an outer sandbox.
        Rejected for now: Codex permission profiles (a test profile in coco
        still got no report) and a hook that signs reports with the shell's
        token (complex).
- [ ] rex: ask Superlogical for Remote Control per host (sandboxes must not
      drive the Mac app), `session.select` across hosts (Cmd-j currently
      moves tabs into a new session with a new ID), `rex.ui` prompts in the
      Mac app, and showing hosts added from the command line in the app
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
- [ ] browser: after a terminal-browser upgrade, check whether
      sandbox/terminal-browser-postinstall is still needed (a dangling
      WAYLAND_DISPLAY still blocks headless mode; agent-browser still treats
      HTTP(S)_PROXY as a launch option) and drop what isn't. Not reported
      upstream.
- [ ] bash: Bash delete end of line not working (stty -a)
- [ ] nvim: review flow

## Automation worth adding later

- [ ] Weekly dependency proposals (README: Upgrading dependencies): enable
      "Allow GitHub Actions to create and approve pull requests" or open them
      from the pushed branch, and watch the first run on GitHub (only the
      container steps were run locally).
- [ ] mise: decide whether Codex and Claude Code skip the seven-day minimum
      release age (`minimum_release_age_excludes`).
- [ ] Project sandboxes: a kit argument (`project=URL`) that clones the
      repository to ~/workspace and runs `mise install` there on create.
- [ ] Desktop notifications when an agent in any sandbox waits for input
      (Rex reports agent status; nothing turns it into a notification yet).
- [ ] rex: Agent board - seeing all my agents at a glance
- [ ] dev: cli for system management, if script/ and script/sandbox stop
      being enough
