FROM debian:13-slim

ENV LANG=C.UTF-8

ARG USERNAME=vscode
ARG USER_UID=1000
ARG USER_GID=$USER_UID
ARG USER_HOME=/home/$USERNAME

RUN groupadd --gid $USER_GID $USERNAME \
  && useradd --uid $USER_UID --gid $USER_GID --home-dir $USER_HOME --create-home --shell /bin/bash $USERNAME \
  && mkdir -p $USER_HOME/.cache $USER_HOME/.claude $USER_HOME/.codex \
  && chown $USER_UID:$USER_GID $USER_HOME/.cache $USER_HOME/.claude $USER_HOME/.codex

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
  && apt-get install -y \
    build-essential \
    curl \
    gdb \
    git \
    git-lfs \
    jq \
    libssl-dev \
    pkg-config \
  && rm -rf /var/lib/apt/lists/*
