#!/usr/bin/env bash
# One-line install of the SEO Agentic System from its public apt repository:
#
#   curl -fsSL https://open-infotech.github.io/seo-agent-dist/install.sh | sudo bash
#
# Adds the repository's signing key (checked against the fingerprint below) and source, installs seo-agent,
# then runs `seo-agent configure`. Later releases arrive with `sudo apt upgrade`.
# release.yml fills in https://open-infotech.github.io/seo-agent-dist and 49342C4288DCC874D9F5DA7BA4C518AE0767C518 when it publishes this file.
#   SEO_NO_CONFIGURE=1   install only; run `sudo seo-agent configure` yourself
set -euo pipefail

main() {
  local url="https://open-infotech.github.io/seo-agent-dist" fpr="49342C4288DCC874D9F5DA7BA4C518AE0767C518"
  [ "$(id -u)" = "0" ] || { echo "run as root: curl -fsSL $url/install.sh | sudo bash" >&2; exit 1; }
  [ -r /etc/os-release ] || { echo "cannot read /etc/os-release" >&2; exit 1; }
  # shellcheck disable=SC1091
  . /etc/os-release
  local codename="${VERSION_CODENAME:-}" arch
  arch="$(dpkg --print-architecture 2>/dev/null || uname -m)"
  unsupported() {
    echo "seo-agent: $1" >&2
    echo "Supported: 64-bit Ubuntu LTS on amd64 (x86_64) or arm64 (aarch64), with systemd:" >&2
    curl -fsSL "$url/suites.txt" 2>/dev/null | awk '{a=""; for(i=3;i<=NF;i++) a=a " " $i; printf "  Ubuntu %s (%s):%s\n", $2, $1, a}' >&2 || true
    exit 1
  }
  [ "${ID:-}" = "ubuntu" ] || unsupported "this is ${PRETTY_NAME:-${ID:-an unknown system}}, not Ubuntu"
  case "$arch" in amd64|arm64) ;; *) unsupported "no build for the $arch CPU" ;; esac
  [ -d /run/systemd/system ] || unsupported "systemd is not running here (a container or WSL without systemd?)"

  export DEBIAN_FRONTEND=noninteractive
  command -v curl >/dev/null && command -v gpg >/dev/null || { apt-get update -qq; apt-get install -y -qq curl gnupg ca-certificates; }

  curl -fsSL -o /dev/null "$url/dists/$codename/InRelease" \
    || unsupported "no build for Ubuntu ${VERSION_ID:-} ($codename)"
  curl -fsSL -o /dev/null "$url/dists/$codename/main/binary-$arch/Packages.gz" \
    || unsupported "no $arch build for Ubuntu ${VERSION_ID:-} ($codename)"

  TMPD="$(mktemp -d)"; trap 'rm -rf "$TMPD"' EXIT
  curl -fsSL -o "$TMPD/seo-agent.gpg" "$url/seo-agent.gpg"
  local got
  got="$(gpg --batch --with-colons --show-keys "$TMPD/seo-agent.gpg" | awk -F: '/^fpr:/ {print $10; exit}')"
  if [ "$got" != "$fpr" ]; then
    echo "repository key fingerprint $got does not match the expected $fpr: not installing" >&2
    exit 1
  fi
  install -d -m 0755 /etc/apt/keyrings
  install -m 0644 "$TMPD/seo-agent.gpg" /etc/apt/keyrings/seo-agent.gpg

  cat > /etc/apt/sources.list.d/seo-agent.sources <<EOF
Types: deb
URIs: $url
Suites: $codename
Components: main
Architectures: $arch
Signed-By: /etc/apt/keyrings/seo-agent.gpg
EOF

  apt-get update -qq
  apt-get install -y seo-agent

  if [ "${SEO_NO_CONFIGURE:-0}" = "1" ]; then
    echo "Installed. Next: sudo seo-agent configure && sudo systemctl start seo-agent"
  elif [ -e /dev/tty ] && : </dev/tty 2>/dev/null; then
    # stdin is this script (curl | bash): configure asks its questions on the terminal
    # configure offers to start the service and then checks it
    seo-agent configure </dev/tty
  else
    echo "Installed. No terminal to ask questions on: run  sudo seo-agent configure  then  sudo systemctl start seo-agent"
  fi
}

# everything runs from main, so a download cut short runs nothing
main "$@"
