#!/bin/bash
set -eu

install_docker() {
  DOCKER_SHA256="1500c1f56fa9e26b9b8f42452a553675796ade0807cdce11975eb98170b3a570"
  DOCKER_GPGFILE="docker-keyring.asc"
  DOCKER_KEYRING="/etc/apt/keyrings/${DOCKER_GPGFILE}"
  DOCKER_ARCH="$(dpkg --print-architecture)"
  DOCKER_CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"

  apt-get update
  apt-get install -y --no-install-recommends ca-certificates curl
  curl -s https://download.docker.com/linux/debian/gpg -o "${DOCKER_GPGFILE}"
  echo "${DOCKER_SHA256}  ${DOCKER_GPGFILE}" | sha256sum -c -
  install -m 644 "${DOCKER_GPGFILE}" "${DOCKER_KEYRING}" && rm "${DOCKER_GPGFILE}"
  echo "deb [arch=${DOCKER_ARCH} signed-by=${DOCKER_KEYRING}] https://download.docker.com/linux/debian ${DOCKER_CODENAME} stable" > /etc/apt/sources.list.d/docker.list

  apt-get update
  # erofs-utils: containerd >= 2.3 fails to start without mkfs.erofs >= 1.7 (trixie ships 1.8.6)
  apt-get install -y --no-install-recommends \
    docker-ce docker-buildx-plugin docker-compose-plugin erofs-utils
  rm -rf /var/lib/apt/lists/*
}

configure_docker() {
  usermod -aG docker "$_REMOTE_USER"
  install -m 0755 ./docker-init.sh /usr/local/share/docker-init.sh
}

install_docker
configure_docker
