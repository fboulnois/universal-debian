#!/bin/bash

##
# Debian 13 configuration script
##

set -eu

DEBIAN_CODENAME="${DEBIAN_CODENAME:-$(. /etc/os-release && echo "${VERSION_CODENAME}")}"
DEBIAN_ARCH="${DEBIAN_ARCH:-$(dpkg --print-architecture)}"

do_upgrade() {
  for SOURCES in /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
    if [ -f "${SOURCES}" ]; then
      sudo sed -i -E 's#http://(deb|security)\.debian\.org/#https://\1.debian.org/#g' "${SOURCES}"
    fi
  done
  sudo apt-get update && sudo apt-get -y upgrade
}

##
# Git configuration
##

install_git() {
  sudo apt-get install -y --no-install-recommends curl git git-lfs openssh-client
}

setup_git() {
  install_git
  git config --global credential.helper store
  git config --global init.defaultBranch main
  git config --global pull.rebase true
  git config --global push.autoSetupRemote true
  git config --global rebase.autoStash true
}

##
# Development configuration
##

install_dev() {
  sudo apt-get install -y build-essential gdb jq pkg-config libssl-dev
}

setup_rust() {
  cd "$HOME"
  RUST_SHA256="d890e2fef6fa991b19cde2e608199bc1dca4e37f41f884edf8849ff693048de6"
  curl -LO https://raw.githubusercontent.com/rust-lang/rustup/1.29.3/rustup-init.sh
  echo "${RUST_SHA256}  rustup-init.sh" | sha256sum -c -
  sh rustup-init.sh -y && rm rustup-init.sh
  "$HOME/.cargo/bin/cargo" install --locked cargo-deny cargo-llvm-cov cargo-msrv
  if ! grep -qxF '[alias]' "$HOME/.cargo/config.toml" 2>/dev/null; then
    printf '[alias]\nwhy = "tree --target all --invert --package"\n' >> "$HOME/.cargo/config.toml"
  fi
}

setup_pnpm() {
  cd "$HOME"
  PNPM_SHA256="1bf54cf5560709ca7bd09e0676ffa6ce3ddd3db843258cbf74e67a72b783a846"
  curl -Lo pnpm-install.sh https://github.com/pnpm/get.pnpm.io/releases/download/installer-febc5a15277b/install.sh
  echo "${PNPM_SHA256}  pnpm-install.sh" | sha256sum -c -
  sh pnpm-install.sh && rm pnpm-install.sh
}

setup_node() {
  export PATH="$HOME/.local/share/pnpm/bin:$PATH"
  pnpm runtime set node lts -g
}

setup_dev() {
  setup_git
  install_dev
  setup_rust
  setup_pnpm
  setup_node
}

##
# Docker configuration
##

install_docker_prereqs() {
  sudo apt-get install -y --no-install-recommends curl
}

disable_unprivileged_userns() {
  if [ -e /proc/sys/kernel/unprivileged_userns_clone ]; then
    echo 'kernel.unprivileged_userns_clone = 0' | sudo tee /etc/sysctl.d/99-userns.conf
    sudo sysctl --system
  fi
}

link_wsl_containerd_root() {
  # preserve docker images and containers when wsl boots without systemd
  if grep -qi microsoft /proc/sys/kernel/osrelease && [ ! -e /var/lib/containerd ]; then
    sudo mkdir -p /var/lib/docker/containerd/daemon
    sudo ln -s /var/lib/docker/containerd/daemon /var/lib/containerd
  fi
}

install_docker() {
  cd "$HOME"
  DOCKER_SHA256="1500c1f56fa9e26b9b8f42452a553675796ade0807cdce11975eb98170b3a570"
  DOCKER_GPGFILE="docker-keyring.asc"
  DOCKER_KEYRING="/etc/apt/keyrings/${DOCKER_GPGFILE}"
  curl -s https://download.docker.com/linux/debian/gpg -o "${DOCKER_GPGFILE}"
  echo "${DOCKER_SHA256}  ${DOCKER_GPGFILE}" | sha256sum -c -
  sudo install -m 644 "${DOCKER_GPGFILE}" "${DOCKER_KEYRING}" && rm "${DOCKER_GPGFILE}"
  echo "deb [arch=${DEBIAN_ARCH} signed-by=${DOCKER_KEYRING}] https://download.docker.com/linux/debian ${DEBIAN_CODENAME} stable" | sudo tee /etc/apt/sources.list.d/docker.list
  sudo apt-get update && sudo apt-get install -y docker-ce
}

setup_docker() {
  install_docker_prereqs
  disable_unprivileged_userns
  link_wsl_containerd_root
  install_docker
  sudo service docker restart
}

setup_docker_nosudo() {
  setup_docker
  sudo usermod -aG docker "$USER"
}

install_nvctk() {
  cd "$HOME"
  NVCTK_SHA256="c880576d6cf75a48e5027a871bac70fd0421ab07d2b55f30877b21f1c87959c9"
  NVCTK_GPGFILE="nvidia-container-toolkit-keyring.asc"
  NVCTK_KEYRING="/etc/apt/keyrings/${NVCTK_GPGFILE}"
  curl -s https://nvidia.github.io/libnvidia-container/gpgkey -o "${NVCTK_GPGFILE}"
  echo "${NVCTK_SHA256}  ${NVCTK_GPGFILE}" | sha256sum -c -
  sudo install -m 644 "${NVCTK_GPGFILE}" "${NVCTK_KEYRING}" && rm "${NVCTK_GPGFILE}"
  echo "deb [arch=${DEBIAN_ARCH} signed-by=${NVCTK_KEYRING}] https://nvidia.github.io/libnvidia-container/stable/deb/${DEBIAN_ARCH} /" | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list
  sudo apt-get update && sudo apt-get install -y nvidia-container-toolkit
  sudo nvidia-ctk runtime configure --runtime=docker
}

setup_nvctk() {
  if ! command -v dockerd &> /dev/null; then
    echo "--nvctk requires --docker or --docker-nosudo before it" 1>&2
    exit 1
  fi
  install_nvctk
  sudo service docker restart
}

##
# WSL configuration
##

setup_ln() {
  WSLHOME=$(wslpath "$(cmd.exe /c 'echo %USERPROFILE%' | tr -d '\r')")
  WSLPROJ="${WSLHOME}/Documents/Projects"
  if [ -d "${WSLPROJ}" ] && [ ! -e "${HOME}/projects" ] && [ ! -L "${HOME}/projects" ]; then
    ln -s "${WSLPROJ}" "${HOME}/projects"
  fi
  WSLSSH="${WSLHOME}/.ssh"
  if [ -d "${WSLSSH}" ] && [ ! -e "${HOME}/.ssh" ] && [ ! -L "${HOME}/.ssh" ]; then
    ln -s "${WSLSSH}" "${HOME}/.ssh"
  fi
}

config_wsl() {
  # required for vscode development in wsl
  sudo apt-get install -y wget
  sudo tee /etc/wsl.conf << 'EOF'
[automount]
enabled = true
options = "metadata"
mountFsTab = false

[boot]
command = "service docker start"
EOF
}

restart_wsl() {
  echo "Restarting WSL in 5 seconds (Ctrl+C to cancel)"
  sleep 5
  wsl.exe --shutdown
}

setup_wsl() {
  setup_ln
  config_wsl
  restart_wsl
}

##
# Server configuration
##

setup_openssh() {
  sudo apt-get install -y openssh-server
  if [ ! -s /etc/ssh/authorized_keys ] || [ ! -r /etc/ssh/authorized_keys ]; then
    echo "/etc/ssh/authorized_keys is missing, empty, or unreadable" 1>&2
    exit 1
  fi
  sudo tee /etc/ssh/sshd_config.d/00-hardening.conf << 'EOF'
LogLevel VERBOSE
PermitRootLogin no
AuthorizedKeysFile /etc/ssh/authorized_keys
PasswordAuthentication no
KbdInteractiveAuthentication no
X11Forwarding no
EOF
  sudo sshd -t
  sudo service ssh restart
}

setup_ufw() {
  sudo apt-get install -y ufw
  sudo ufw allow ssh
  sudo ufw --force enable
}

setup_server() {
  disable_unprivileged_userns
  setup_openssh
  setup_ufw
}

do_upgrade

for ARG in "$@"; do
  case $ARG in
    --git)
      setup_git
      shift
      ;;
    --dev)
      setup_dev
      shift
      ;;
    --docker)
      setup_docker
      shift
      ;;
    --docker-nosudo)
      setup_docker_nosudo
      shift
      ;;
    --nvctk)
      setup_nvctk
      shift
      ;;
    --wsl)
      setup_wsl
      shift
      ;;
    --server)
      setup_server
      shift
      ;;
    *)
      echo "Invalid option: $ARG" 1>&2
      ;;
  esac
done
