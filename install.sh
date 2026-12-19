#!/usr/bin/env bash
# One-line install of the SEO Agentic System from its public apt repository:
#
#   curl -fsSL https://open-infotech.github.io/seo-agent-dist/install.sh | sudo bash
#
# Adds the repository's signing key (checked against the fingerprint below) and source, installs seo-agent,
# starts it and prints the web setup link: everything else is set up in the browser. Later releases arrive with `sudo apt upgrade`.
# release.yml fills in https://open-infotech.github.io/seo-agent-dist and 49342C4288DCC874D9F5DA7BA4C518AE0767C518 when it publishes this file.
#   SEO_CONFIGURE=1      ask the terminal configure questions instead (hangs under sudo-rs when piped)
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

  # Setup happens in the browser: postinst has provisioned the database, started the service and minted a one-time
  # setup code. Asking questions here is opt-in only (SEO_CONFIGURE=1): under `curl | sudo bash` stdin is this script,
  # and sudo-rs (Ubuntu 26.04+) suspends a command that reads /dev/tty instead.
  if [ "${SEO_CONFIGURE:-0}" = "1" ] && [ -e /dev/tty ] && : </dev/tty 2>/dev/null; then
    seo-agent configure </dev/tty   # offers to start the service and then checks it
    return 0
  fi
  echo
  if ! systemctl is-active --quiet seo-agent.service; then
    echo "Installed, but the service is not running. See what is wrong and repair it with:"
    echo "    sudo seo-agent fix"
  elif [ -s /var/lib/seo-agent/setup.token ]; then
    echo "Installed and running. Finish the setup in your browser:"
    echo
    echo "    $(seo-agent setup-link)"
    echo
    echo "Your browser will say the connection is not private. That is expected: this server made its own certificate."
    echo "Choose Advanced, then Continue (or Accept the risk). It asks only the first time."
    echo
    echo "Licence, owner account, site, keywords and API keys are all asked for there."
    echo "Prefer the terminal?  sudo seo-agent configure      Lost the link?  sudo seo-agent setup-link"
  else
    # already set up (no setup code left): setup-link would mint a new one, so build the portal address here
    local ip port
    ip=$(sed -n 's/^SEO_PUBLIC_IP=//p' /etc/seo-agent/seo.env 2>/dev/null | tail -1 | tr -d '"')
    port=$(sed -n 's/^SEO_HTTP_PORT=//p' /etc/seo-agent/seo.env 2>/dev/null | tail -1 | tr -d '"')
    echo "Installed and running: https://${ip:-$(hostname -I | awk '{print $1}')}:${port:-6587}"
  fi
  swap_note
}

# A small server without swap can run out of memory during long jobs. Adding it changes the disk, so it is only offered.
swap_note() {
  local mem swap
  mem=$(awk '/^MemTotal:/{print $2}' /proc/meminfo 2>/dev/null); swap=$(awk '/^SwapTotal:/{print $2}' /proc/meminfo 2>/dev/null)
  if [ "${mem:-0}" -gt 0 ] && [ "$mem" -lt 7500000 ] && [ "${swap:-0}" -eq 0 ]; then
    echo
    echo "Recommended: this server has little memory and no swap space, so long jobs may be stopped. To add 4 GB, run:"
    echo "    sudo sh -c 'fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile && echo \"/swapfile none swap sw 0 0\" >> /etc/fstab'"
  fi
}

# everything runs from main, so a download cut short runs nothing
main "$@"
