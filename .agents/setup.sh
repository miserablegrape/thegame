#!/usr/bin/env bash
set -euo pipefail

ROJO_VERSION="7.7.1"
SELENE_VERSION="0.33.0"
STYLUA_VERSION="2.6.0"
LUAU_LSP_VERSION="1.70.1"
WALLY_VERSION="0.3.2"
LUNE_VERSION="0.11.2"
LUAU_VERSION="0.749"

BIN_DIR="$HOME/.local/bin"
LUAU_LSP_DIR="$HOME/.local/share/luau-lsp"
LUAU_SHARE_DIR="$HOME/.local/share/luau"
GLOBAL_TYPES_PATH="$LUAU_LSP_DIR/globalTypes.d.luau"

ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64)
    ROJO_ARCH="x86_64"
    STYLUA_ARCH="x86_64"
    LUAU_LSP_ARCH="x86_64"
    LUNE_ARCH="x86_64"
    ;;
  aarch64|arm64)
    ROJO_ARCH="aarch64"
    STYLUA_ARCH="aarch64"
    LUAU_LSP_ARCH="arm64"
    LUNE_ARCH="aarch64"
    ;;
  *)
    echo "Unsupported architecture: $ARCH" >&2
    exit 1
    ;;
esac

# Ensure basic download/extract tools exist
if ! command -v curl >/dev/null 2>&1 || ! command -v unzip >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl unzip
fi

# Ensure non-interactive bash shells source PATH exports from ~/.bashrc
if [ -f "$HOME/.bashrc" ]; then
  sed -i '/case \$- in/,/esac/d' "$HOME/.bashrc" 2>/dev/null || true
else
  touch "$HOME/.bashrc"
fi

mkdir -p "$BIN_DIR" "$LUAU_LSP_DIR" "$LUAU_SHARE_DIR"

ensure_bashrc_line() {
  local line="$1"
  grep -qxF "$line" "$HOME/.bashrc" || echo "$line" >> "$HOME/.bashrc"
}

ensure_bashrc_line 'export PATH="$HOME/.local/bin:$PATH"'
ensure_bashrc_line 'export LUAU_LSP_GLOBAL_TYPES="$HOME/.local/share/luau-lsp/globalTypes.d.luau"'

export PATH="$BIN_DIR:$PATH"
export LUAU_LSP_GLOBAL_TYPES="$GLOBAL_TYPES_PATH"

install_zip_bins() {
  local url="$1"
  shift
  local tmpdir
  tmpdir="$(mktemp -d)"
  curl -fsSL "$url" -o "$tmpdir/pkg.zip"
  unzip -qo "$tmpdir/pkg.zip" -d "$tmpdir/out"
  for bin in "$@"; do
    local found
    found="$(find "$tmpdir/out" -type f -name "$bin" | head -n 1)"
    if [ -z "$found" ]; then
      echo "ERROR: '$bin' not found in $url" >&2
      rm -rf "$tmpdir"
      return 1
    fi
    install -m 0755 "$found" "$BIN_DIR/$bin"
  done
  rm -rf "$tmpdir"
}

if ! "$BIN_DIR/rojo" --version 2>/dev/null | grep -qxF "Rojo $ROJO_VERSION"; then
  echo "Installing Rojo $ROJO_VERSION..."
  install_zip_bins "https://github.com/rojo-rbx/rojo/releases/download/v${ROJO_VERSION}/rojo-${ROJO_VERSION}-linux-${ROJO_ARCH}.zip" rojo
fi

if ! "$BIN_DIR/stylua" --version 2>/dev/null | grep -qxF "stylua $STYLUA_VERSION"; then
  echo "Installing StyLua $STYLUA_VERSION..."
  install_zip_bins "https://github.com/JohnnyMorganz/StyLua/releases/download/v${STYLUA_VERSION}/stylua-linux-${STYLUA_ARCH}.zip" stylua
fi

if ! "$BIN_DIR/luau-lsp" --version 2>/dev/null | grep -qxF "$LUAU_LSP_VERSION"; then
  echo "Installing luau-lsp $LUAU_LSP_VERSION..."
  install_zip_bins "https://github.com/JohnnyMorganz/luau-lsp/releases/download/${LUAU_LSP_VERSION}/luau-lsp-linux-${LUAU_LSP_ARCH}.zip" luau-lsp
fi

if ! "$BIN_DIR/lune" --version 2>/dev/null | grep -qxF "lune $LUNE_VERSION"; then
  echo "Installing Lune $LUNE_VERSION..."
  install_zip_bins "https://github.com/lune-org/lune/releases/download/v${LUNE_VERSION}/lune-${LUNE_VERSION}-linux-${LUNE_ARCH}.zip" lune
fi

if [ "$ARCH" = "x86_64" ] || [ "$ARCH" = "amd64" ]; then
  if ! "$BIN_DIR/selene" --version 2>/dev/null | grep -qxF "selene $SELENE_VERSION"; then
    echo "Installing Selene $SELENE_VERSION..."
    install_zip_bins "https://github.com/Kampfkarren/selene/releases/download/${SELENE_VERSION}/selene-${SELENE_VERSION}-linux.zip" selene
  fi

  if ! "$BIN_DIR/wally" --version 2>/dev/null | grep -qxF "wally $WALLY_VERSION"; then
    echo "Installing Wally $WALLY_VERSION..."
    install_zip_bins "https://github.com/UpliftGames/wally/releases/download/v${WALLY_VERSION}/wally-v${WALLY_VERSION}-linux.zip" wally
  fi

  if [ ! -x "$BIN_DIR/luau" ] || [ ! -x "$BIN_DIR/luau-analyze" ] || [ "$(cat "$LUAU_SHARE_DIR/.version" 2>/dev/null || true)" != "$LUAU_VERSION" ]; then
    echo "Installing Luau $LUAU_VERSION..."
    install_zip_bins "https://github.com/luau-lang/luau/releases/download/${LUAU_VERSION}/luau-ubuntu.zip" luau luau-analyze luau-compile
    printf '%s\n' "$LUAU_VERSION" > "$LUAU_SHARE_DIR/.version"
  fi
fi

if [ ! -s "$GLOBAL_TYPES_PATH" ] || [ "$(cat "$LUAU_LSP_DIR/.version" 2>/dev/null || true)" != "$LUAU_LSP_VERSION" ]; then
  echo "Downloading Roblox globalTypes.d.luau ($LUAU_LSP_VERSION)..."
  curl -fsSL "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/${LUAU_LSP_VERSION}/scripts/globalTypes.d.luau" \
    -o "$GLOBAL_TYPES_PATH"
  printf '%s\n' "$LUAU_LSP_VERSION" > "$LUAU_LSP_DIR/.version"
fi

echo "Roblox development environment ready."
