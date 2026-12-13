setup() {
  mise exec -- bin/setup --skip-server
}

workspace() {
  tab "Codex" codex

  tab "Editor" nvim

  tab "Server" bin/dev
  split right 40 bin/jobs

  tab "Console" bin/rails console
}
