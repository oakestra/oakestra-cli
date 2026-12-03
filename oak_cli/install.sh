#!/bin/bash
set -e

# This script installs the oak CLI tool.
# It is intended to be run from a one-liner command:
#   curl -sSL https://raw.githubusercontent.com/oakestra/oakestra-cli/master/oak_cli/install.sh | sh

REPO="oakestra/oakestra-cli"
BASE_URL="https://github.com/$REPO/releases/download"

fail() {
  echo "Error: $1" >&2
  exit 1
}

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

# Determine the operating system.
OS_RAW=$(uname -s)
case "$OS_RAW" in
  Linux)  OS="linux" ;;
  Darwin) OS="darwin" ;;
  *) fail "Unsupported operating system: $OS_RAW. On Windows use install.ps1 instead." ;;
esac

# Determine the architecture.
ARCH=$(uname -m)
case "$ARCH" in
  x86_64)          ARCH="amd64" ;;
  arm64 | aarch64) ARCH="arm64" ;;
  *) fail "Unsupported architecture: $ARCH" ;;
esac

# Install the release named by CLI_VERSION (e.g. v0.6.3 or alpha-v0.6.3) if
# set, otherwise the latest stable release. LATEST_TAG is the older name for
# the same override and still works.
LATEST_TAG="${CLI_VERSION:-$LATEST_TAG}"
if [ -z "$LATEST_TAG" ]; then
    LATEST_TAG=$(curl -s "https://api.github.com/repos/$REPO/releases/latest" | grep '"tag_name":' | sed 's/.*"tag_name": *"\([^"]*\)".*/\1/')
    if [ -z "$LATEST_TAG" ]; then
    fail "Could not determine the latest release version."
    fi
fi

# check using which oak and if so remove it before installing the new version
if command_exists oak; then
  echo "Existing oak CLI found at $(which oak). Removing it before installing the new version."
  if [ -w "$(which oak)" ]; then
    rm "$(which oak)"
  fi
fi

# Construct the download URL.
TARBALL="oak_cli_${OS}_${ARCH}.tar.gz"
DOWNLOAD_URL="$BASE_URL/$LATEST_TAG/$TARBALL"

# Create a temporary directory for the download.
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

# Download and extract the tarball.
echo "Downloading oak CLI $LATEST_TAG for ${OS}/${ARCH} ..."
curl -fL "$DOWNLOAD_URL" | tar -xz -C "$TMP_DIR"

# Install the binary.
echo "Installing oak to /usr/local/bin/oak"
if [ -w "/usr/local/bin" ]; then
  mv "$TMP_DIR/oak" "/usr/local/bin/oak"
else
  sudo mv "$TMP_DIR/oak" "/usr/local/bin/oak"
fi

# Install bundled SLA templates to ~/oak_cli/SLAs/ (will not overwrite existing files).
SLA_DIR="$HOME/oak_cli/SLAs"
mkdir -p "$SLA_DIR"
if [ -d "$TMP_DIR/SLAs" ]; then
  cp -rn "$TMP_DIR/SLAs/." "$SLA_DIR/"
  echo "SLA templates installed to $SLA_DIR"
fi

# Shell completions — best-effort, never fatal.
COMP_DIR="$HOME/.zsh/completions"

if command_exists zsh; then
  mkdir -p "$COMP_DIR"
  oak completion zsh > "$COMP_DIR/_oak" 2>/dev/null || true

  # Add fpath + compinit to .zshrc only if not already configured.
  ZSHRC="$HOME/.zshrc"
  if [ ! -f "$ZSHRC" ] || ! grep -qF '.zsh/completions' "$ZSHRC"; then
    printf '\n# oak CLI tab completions\nfpath=(%s $fpath)\nautoload -Uz compinit && compinit\n' "$COMP_DIR" >> "$ZSHRC"
    echo "zsh completions installed. Run: source ~/.zshrc"
  else
    echo "zsh completions written to $COMP_DIR/_oak (run: source ~/.zshrc)"
  fi
fi

if command_exists bash; then
  if [ -d "/etc/bash_completion.d" ]; then
    if [ -w "/etc/bash_completion.d" ]; then
      oak completion bash > /etc/bash_completion.d/oak 2>/dev/null || true
    else
      sudo sh -c 'oak completion bash > /etc/bash_completion.d/oak' 2>/dev/null || true
    fi
    echo "bash completions written to /etc/bash_completion.d/oak"
  fi
fi

echo ""
echo "oak CLI $LATEST_TAG installed successfully."
echo "Run 'oak --help' to get started."
