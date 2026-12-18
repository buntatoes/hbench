#!/usr/bin/env sh
# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 buntatoes
#
# Build and install hbench (hlbench CLI, hlbench-gui desktop app, and benchmark
# suite data) into PREFIX (default: $HOME/.local), and register the desktop
# launcher or macOS .app bundle into the user's applications directory.
#
# Remote usage:
#   curl -fsSL https://raw.githubusercontent.com/buntatoes/hbench/main/scripts/install.sh | sh
# Local checkout usage:
#   ./scripts/install.sh --local [--prefix DIR] [--offline]

set -eu

REPO_URL="${HBENCH_REPO:-https://github.com/buntatoes/hbench.git}"
TARBALL_URL="${HBENCH_TARBALL:-https://github.com/buntatoes/hbench/archive/refs/heads/main.tar.gz}"
H_INSTALL_URL="https://h-lang.dev/install.sh"
PREFIX="${PREFIX:-$HOME/.local}"
LOCAL_MODE=0
OFFLINE=0
PREFIX_SET=0

while [ $# -gt 0 ]; do
  case "$1" in
    --user)
      if [ "$PREFIX_SET" -eq 0 ]; then
        PREFIX="$HOME/.local"
      fi
      ;;
    --prefix)
      shift
      PREFIX="$1"
      PREFIX_SET=1
      ;;
    --prefix=*)
      PREFIX="${1#--prefix=}"
      PREFIX_SET=1
      ;;
    --local)
      LOCAL_MODE=1
      ;;
    --offline)
      OFFLINE=1
      ;;
    -h|--help)
      echo "Usage: install.sh [--local] [--user] [--prefix DIR] [--offline]"
      echo "Installs hlbench, hlbench-gui, benchmarks/, and desktop/app launcher."
      exit 0
      ;;
    *)
      echo "hbench install: unknown option '$1'" >&2
      exit 1
      ;;
  esac
  shift
done

UNAME_S="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$UNAME_S" in
  linux) OS="linux" ;;
  freebsd) OS="freebsd" ;;
  darwin) OS="darwin" ;;
  *)
    echo "hbench install: unsupported OS '$UNAME_S'" >&2
    exit 1
    ;;
esac

fetch_url() {
  url="$1"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url"
  elif command -v fetch >/dev/null 2>&1; then
    fetch -qo - "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- "$url"
  else
    echo "hbench install: curl, fetch, or wget is required." >&2
    return 1
  fi
}

run_make() {
  if [ "$OS" = "freebsd" ] && command -v gmake >/dev/null 2>&1; then
    gmake "$@"
  elif command -v make >/dev/null 2>&1; then
    make "$@"
  elif command -v gmake >/dev/null 2>&1; then
    gmake "$@"
  else
    echo "hbench install: make is not installed." >&2
    return 1
  fi
}

export PATH="$PREFIX/bin:$HOME/.local/bin:$PATH"

if ! command -v hlc >/dev/null 2>&1; then
  if [ "$OFFLINE" -eq 1 ]; then
    echo "hbench install: 'hlc' not found in PATH (and --offline was set)." >&2
    exit 1
  fi
  echo "Installing H toolchain (hlc)..."
  fetch_url "$H_INSTALL_URL" | sh
  export PATH="$HOME/.local/bin:$PATH"
  if ! command -v hlc >/dev/null 2>&1; then
    echo "hbench install: 'hlc' still not found after installing H." >&2
    exit 1
  fi
fi

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT_CAND="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
TMP_DIR=""

cleanup() {
  if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT INT TERM

if [ "$LOCAL_MODE" -eq 1 ] || { [ -f "$ROOT_CAND/h.toml" ] && [ -f "$ROOT_CAND/src/main.hln" ] && [ -d "$ROOT_CAND/benchmarks" ]; }; then
  SRC_DIR="$ROOT_CAND"
else
  TMP_DIR="$(mktemp -d)"
  if command -v git >/dev/null 2>&1; then
    echo "Cloning hbench from $REPO_URL..."
    git clone --depth 1 "$REPO_URL" "$TMP_DIR/hbench"
    SRC_DIR="$TMP_DIR/hbench"
  else
    echo "Downloading hbench source archive..."
    fetch_url "$TARBALL_URL" | tar -xz -C "$TMP_DIR"
    SRC_DIR="$TMP_DIR/hbench-main"
  fi
fi

HLLIBS_DIR="${HLLIBS_DIR:-}"
if [ -z "$HLLIBS_DIR" ] || [ ! -d "$HLLIBS_DIR/hlgui/src" ]; then
  if [ -d "$(dirname -- "$SRC_DIR")/hllibs/hlgui/src" ]; then
    HLLIBS_DIR="$(CDPATH= cd -- "$(dirname -- "$SRC_DIR")/hllibs" && pwd)"
  else
    if [ "$OFFLINE" -eq 0 ] && command -v hlpkg >/dev/null 2>&1 && [ -f "$SRC_DIR/h.lock" ]; then
      (cd "$SRC_DIR" && hlpkg sync --locked >/dev/null 2>&1 || hlpkg sync >/dev/null 2>&1 || true)
    fi
    CACHE_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/h/pkg"
    if [ -d "$CACHE_ROOT" ]; then
      for cand in "$CACHE_ROOT"/hllibs-*; do
        if [ -d "$cand/hlgui/src" ] && [ -d "$cand/hlgraphics/src" ] && [ -d "$cand/hlwin/src" ]; then
          HLLIBS_DIR="$cand"
          break
        fi
      done
    fi
  fi
fi

if [ -z "$HLLIBS_DIR" ] || [ ! -d "$HLLIBS_DIR/hlgui/src" ]; then
  echo "hbench install: unable to locate hllibs dependencies (tried ../hllibs and hlpkg cache)." >&2
  exit 1
fi

run_make -C "$SRC_DIR" build HLLIBS_DIR="$HLLIBS_DIR"

mkdir -p "$PREFIX/bin" "$PREFIX/share/hbench"
cp "$SRC_DIR/build/hlbench" "$PREFIX/bin/hlbench"
cp "$SRC_DIR/build/hlbench-gui" "$PREFIX/bin/hlbench-gui"
chmod 755 "$PREFIX/bin/hlbench" "$PREFIX/bin/hlbench-gui"

rm -rf "$PREFIX/share/hbench/benchmarks"
cp -R "$SRC_DIR/benchmarks" "$PREFIX/share/hbench/benchmarks"

LAUNCHER_MSG=""
if [ "$OS" = "darwin" ]; then
  case "$PREFIX" in
    /opt/*|/usr/local*|/Applications/*)
      if [ -d /Applications ] && [ -w /Applications ]; then
        APP_BUNDLE="/Applications/hlbench-gui.app"
      else
        APP_BUNDLE="$HOME/Applications/hlbench-gui.app"
      fi
      ;;
    *)
      APP_BUNDLE="$HOME/Applications/hlbench-gui.app"
      ;;
  esac

  mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
  cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>hbench</string>
  <key>CFBundleDisplayName</key>
  <string>hbench</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.buntatoes.hbench</string>
  <key>CFBundleVersion</key>
  <string>0.3.0</string>
  <key>CFBundleShortVersionString</key>
  <string>0.3.0</string>
  <key>CFBundleExecutable</key>
  <string>hlbench-gui</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF
  cat > "$APP_BUNDLE/Contents/MacOS/hlbench-gui" <<EOF
#!/bin/sh
exec "${PREFIX}/bin/hlbench-gui" "\$@"
EOF
  chmod 755 "$APP_BUNDLE/Contents/MacOS/hlbench-gui"
  if [ -f "$SRC_DIR/assets/hbench.svg" ]; then
    cp "$SRC_DIR/assets/hbench.svg" "$APP_BUNDLE/Contents/Resources/hbench.svg"
  fi
  LAUNCHER_MSG="App bundle installed at $APP_BUNDLE"
else
  USER_DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
  USER_APPS_DIR="$USER_DATA_DIR/applications"
  USER_ICON_ROOT="$USER_DATA_DIR/icons/hicolor"
  USER_ICONS_DIR="$USER_ICON_ROOT/scalable/apps"
  mkdir -p "$USER_APPS_DIR" "$USER_ICONS_DIR"

  if [ -f "$SRC_DIR/assets/hbench.svg" ]; then
    cp "$SRC_DIR/assets/hbench.svg" "$USER_ICONS_DIR/hbench.svg"
  fi

  DESKTOP_CONTENT="[Desktop Entry]
Version=1.0
Type=Application
Name=hbench
GenericName=Cross-Language Benchmark Explorer
Comment=Levenshtein distance graph and cross-language benchmark viewer written in H
TryExec=${PREFIX}/bin/hlbench-gui
Exec=${PREFIX}/bin/hlbench-gui
Icon=hbench
Terminal=false
Categories=Development;Profiling;
Keywords=benchmark;levenshtein;compiler;h;
StartupWMClass=hlbench-gui
StartupNotify=true
"
  printf '%s' "$DESKTOP_CONTENT" > "$USER_APPS_DIR/hlbench-gui.desktop"

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$USER_APPS_DIR" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$USER_ICON_ROOT" >/dev/null 2>&1 || true
  fi
  LAUNCHER_MSG="Desktop launcher registered at $USER_APPS_DIR/hlbench-gui.desktop"
fi

echo "Installed hlbench and hlbench-gui to $PREFIX/bin"
echo "Installed benchmark suite data to $PREFIX/share/hbench/benchmarks"
echo "$LAUNCHER_MSG"
