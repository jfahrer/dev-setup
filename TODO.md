# TODO
- [ ] dev: move dev tooling to mise
  - [ ] coding harnesses
  - [ ] cli tools
  - [ ] leaf
- [ ] dev: setup docker sandboxes
  - [ ] What do I need permanent storage for?
  - [x] Rex integration (including skills and hooks)
  - [ ] Session history
  - [x] Dotfile mounts (not needed: the kit clones this repository)
  - [ ] GitHub credential: sandboxes use the Mac's `gh auth token` (full
        account access, proxy-injected). Replace it with a fine-grained token
        limited to the repositories agents work on.
  - [ ] Map oMLX to 127.0.0.1:8000 with host-port@1 once sbx supports it,
        and drop sandbox/opencode.json
- [ ] rex: Codex doesn't come back after a Rex or sandbox restart (Claude
      does). Codex rarely reports how to resume it (OSC 7577); the Mac's one
      report was rejected with `no_rule`. Until then: `codex resume --last`.
- [ ] rex: ask Superlogical for Remote Control per host (sandboxes must not
      drive the Mac app), `session.select` across hosts (Cmd-j can't switch
      to a sandbox session), and `rex.ui` prompts in the Mac app
- [ ] dev: setup leaf for agent interactions (https://leaf.dipxsy.app/)
  - [ ] Markdown rendering
  - [ ] Excalidraws
- [ ] dev: cli for system management
- [ ] rex: Agent board - seeing all my agents at a glance
- [ ] nvim: review flow
- [ ] repo: Update readme with rex bindings
- [ ] repo: Update readme to include local overwrite files
- [ ] bash: Bash delete end of line not working (stty -a)
- [ ] bash: Update bash_it_profile to something non wanelo
