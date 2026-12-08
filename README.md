# SEO Agentic System: packages

Install:

    curl -fsSL https://open-infotech.github.io/seo-agent-dist/install.sh | sudo bash

## Supported platforms

| Release | Codename | CPU |
|---|---|---|
| Ubuntu 24.04 LTS | noble | amd64, arm64 |
| Ubuntu 26.04 LTS | resolute | amd64, arm64 |

amd64 is 64-bit Intel/AMD (x86_64). arm64 is 64-bit ARM (aarch64): AWS Graviton, Ampere, Raspberry Pi 4/5
with 64-bit Ubuntu. Not supported: Debian and other distributions, non-LTS Ubuntu releases, 32-bit systems,
WSL and containers (it needs systemd).

Later releases arrive with `sudo apt upgrade`. Every release's .deb files are under Releases.
Repository key fingerprint: `49342C4288DCC874D9F5DA7BA4C518AE0767C518`. The package needs a licence to run.

This repository is published automatically; do not edit it by hand.
