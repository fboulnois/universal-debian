#!/bin/bash
set -eu

setup_rust() {
  curl -LsSf https://sh.rustup.rs | sh -s -- -y --profile minimal \
    --component clippy,rustfmt,rust-src,llvm-tools
  source "$HOME/.cargo/env"
  cargo install --locked cargo-deny cargo-llvm-cov cargo-msrv
}

setup_pnpm() {
  curl -LsSf https://get.pnpm.io/install.sh | bash -
  export PATH="$HOME/.local/share/pnpm/bin:$PATH"
  pnpm runtime set node lts -g
}

setup_lean4() {
  curl -LsSf https://elan.lean-lang.org/elan-init.sh | sh -s -- -y
  export PATH="$HOME/.elan/bin:$PATH"
  lake --version
  lean --version
}

setup_uv() {
  curl -LsSf https://astral.sh/uv/install.sh | sh
}

setup_rust
setup_pnpm
setup_lean4
setup_uv
