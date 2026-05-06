#!/usr/bin/env bash
# Copyright (c) 2021-2026 community-scripts ORG
# Author: YourUsername
# License: MIT | https://github.com/community-scripts/ProxmoxVE/raw/main/LICENSE
# Source: https://github.com/LLukas22/Jellyswarrm

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

msg_info "Installing Dependencies"
$STD apt-get install -y \
  curl \
  git \
  build-essential \
  pkg-config \
  libssl-dev \
  ca-certificates
msg_ok "Installed Dependencies"

msg_info "Installing Node.js"
NODE_VERSION="22"
setup_nodejs
msg_ok "Installed Node.js"

msg_info "Installing Rust toolchain"
$STD curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain stable
# shellcheck source=/dev/null
source "$HOME/.cargo/env"
msg_ok "Installed Rust toolchain"

msg_info "Fetching latest Jellyswarrm release"
RELEASE=$(curl -fsSL https://api.github.com/repos/LLukas22/Jellyswarrm/releases/latest |
  grep "tag_name" | awk '{print substr($2, 2, length($2)-3)}')
msg_ok "Found Jellyswarrm ${RELEASE}"

msg_info "Cloning Jellyswarrm ${RELEASE} (with submodules)"
$STD git clone --recurse-submodules --branch "${RELEASE}" \
  https://github.com/LLukas22/Jellyswarrm.git /opt/jellyswarrm
msg_ok "Cloned Jellyswarrm"

msg_info "Installing UI dependencies"
cd /opt/jellyswarrm/ui
$STD npm install
cd /opt/jellyswarrm
msg_ok "Installed UI dependencies"

msg_info "Building Jellyswarrm (this may take a few minutes)"
$STD cargo build --release --manifest-path /opt/jellyswarrm/Cargo.toml
cp /opt/jellyswarrm/target/release/jellyswarrm /opt/jellyswarrm/jellyswarrm
echo "${RELEASE}" >/opt/jellyswarrm_version.txt
msg_ok "Built Jellyswarrm ${RELEASE}"

msg_info "Creating data directory"
mkdir -p /opt/jellyswarrm/data
msg_ok "Created data directory"

msg_info "Creating systemd service"
cat <<EOF >/etc/systemd/system/jellyswarrm.service
[Unit]
Description=Jellyswarrm - Unified Jellyfin Reverse Proxy
Documentation=https://github.com/LLukas22/Jellyswarrm
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/jellyswarrm
ExecStart=/opt/jellyswarrm/jellyswarrm
Environment=JELLYSWARRM_USERNAME=admin
Environment=JELLYSWARRM_PASSWORD=jellyswarrm
Environment=JELLYSWARRM_DATA_DIR=/opt/jellyswarrm/data
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
$STD systemctl enable --now jellyswarrm
msg_ok "Created and started systemd service"

motd_ssh
customize
cleanup_lxc
