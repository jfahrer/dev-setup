# mise and the Rex server on Linux come from their vendors' apt repositories
# (linux/bootstrap), at the versions approved in versions/mise and
# versions/rex. Those repositories serve only their newest release, so an
# exact version cannot be installed: reconcile upgrades older installations,
# and a newer one is reported until it is approved.
# shellcheck shell=bash

VENDOR_PACKAGES=(mise rex)

declare -A VENDOR_REPOSITORY=(
  [mise]=https://mise.jdx.dev/deb
  [rex]=https://pkgs.superlogical.com/rex/apt
)

vendor_approved() {
  grep -Ev '^[[:space:]]*(#|$)' "$DEV_SETUP_ROOT/versions/$1" | head -n 1 | tr -d '[:space:]'
}

vendor_installed() {
  dpkg-query -W -f '${Version}' "$1" 2>/dev/null || true
}

# The Rex server's version, if one is running. Never starts one.
rex_server_version() {
  (cd "$HOME" && rex --autostart=false server status --json 2>/dev/null) |
    sed -n 's/^ *"rex_version": *"\([^"]*\)".*/\1/p' || true
}

# Warn about installed versions that differ from the approved ones, and a Rex
# server that still runs an earlier version than the installed one.
vendor_report() {
  local pkg installed approved running
  for pkg in "${VENDOR_PACKAGES[@]}"; do
    installed="$(vendor_installed "$pkg")"
    approved="$(vendor_approved "$pkg")"
    [[ -z "$installed" || "$installed" == "$approved" ]] ||
      warn "$pkg $installed is installed, versions/$pkg approves $approved."
  done
  installed="$(vendor_installed rex)"
  running="$(rex_server_version)"
  if [[ -n "$running" && -n "$installed" && "$running" != "$installed" ]]; then
    warn "the Rex server runs $running, but $installed is installed. Restart it when no agent is working; in a sandbox, from the Mac: script/sandbox restart NAME."
  fi
}

# Upgrade installed vendor packages that are older than their approved
# versions (the repository's newest release is what apt can install).
vendor_apply() {
  local pkg installed outdated=()
  for pkg in "${VENDOR_PACKAGES[@]}"; do
    installed="$(vendor_installed "$pkg")"
    [[ -n "$installed" ]] || continue
    if dpkg --compare-versions "$installed" lt "$(vendor_approved "$pkg")"; then
      outdated+=("$pkg")
    fi
  done
  if ((${#outdated[@]} > 0)); then
    info "Upgrading to the approved versions: ${outdated[*]}"
    as_root apt-get update -qq
    as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --only-upgrade \
      -o Dpkg::Options::=--force-confold "${outdated[@]}"
  fi
  vendor_report
}

# The newest release in PKG's repository; fails unless every architecture the
# sandboxes and CI use has the same one.
vendor_latest() {
  local pkg="$1" arch version latest=""
  for arch in arm64 amd64; do
    version="$(curl -fsSL "${VENDOR_REPOSITORY[$pkg]}/dists/stable/main/binary-$arch/Packages" |
      awk -v pkg="$pkg" '$1 == "Package:" { p = $2 } p == pkg && $1 == "Version:" { print $2 }' | tail -n 1)"
    [[ -n "$version" ]] || die "no $pkg package for $arch in ${VENDOR_REPOSITORY[$pkg]}."
    [[ -z "$latest" || "$latest" == "$version" ]] || die "$pkg is $latest for arm64 but $version for $arch."
    latest="$version"
  done
  printf '%s\n' "$latest"
}

# Approve the newest releases (script/upgrade).
vendor_upgrade() {
  local pkg latest approved file
  for pkg in "${VENDOR_PACKAGES[@]}"; do
    latest="$(vendor_latest "$pkg")"
    approved="$(vendor_approved "$pkg")"
    file="$DEV_SETUP_ROOT/versions/$pkg"
    if [[ "$latest" == "$approved" ]]; then
      info "$pkg is already at the newest release ($latest)."
    else
      info "Approving $pkg $latest (was $approved)"
      awk -v old="$approved" -v new="$latest" '!done && $0 == old { $0 = new; done = 1 } { print }' "$file" >"$file.tmp"
      mv "$file.tmp" "$file"
    fi
  done
}
