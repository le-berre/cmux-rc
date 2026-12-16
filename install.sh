#!/bin/sh
# install.sh — install or update cmux-rc from its latest GitHub release.
#   curl -fsSL https://raw.githubusercontent.com/le-berre/cmux-rc/main/install.sh | sh
# PREFIX (default ~/.local) gets bin/cmux-rc and share/cmux-rc/ (tmux-win, cmux-rc-sessions.zsh).
# VERSION=v0.1.0 installs that tag instead of the latest release.
# SPDX-License-Identifier: MIT
set -eu

REPO=le-berre/cmux-rc
PREFIX=${PREFIX:-$HOME/.local}

if [ -z "${VERSION:-}" ]; then
  VERSION=$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" |
    sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1)
  [ -n "$VERSION" ] || { echo "install.sh: could not find the latest release of $REPO" >&2; exit 1; }
fi
case "$VERSION" in v[0-9]*) ;; *) echo "install.sh: bad VERSION '$VERSION'" >&2; exit 2 ;; esac

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL "https://github.com/$REPO/archive/refs/tags/$VERSION.tar.gz" | tar -xz -C "$tmp"
src=
for d in "$tmp"/*/; do src=${d%/}; break; done
[ -f "$src/bin/cmux-rc" ] || { echo "install.sh: $VERSION has no bin/cmux-rc" >&2; exit 1; }

mkdir -p "$PREFIX/bin" "$PREFIX/share/cmux-rc"
install -m 755 "$src/bin/cmux-rc" "$PREFIX/bin/cmux-rc"
install -m 755 "$src/share/cmux-rc/tmux-win" "$PREFIX/share/cmux-rc/tmux-win"
# Streamed to the host by --list --details, --sessions and --session.
[ ! -f "$src/share/cmux-rc/cmux-rc-sessions.zsh" ] || install -m 644 "$src/share/cmux-rc/cmux-rc-sessions.zsh" "$PREFIX/share/cmux-rc/cmux-rc-sessions.zsh"
echo "cmux-rc $VERSION installed in $PREFIX/bin"
case ":$PATH:" in *":$PREFIX/bin:"*) ;; *) echo "note: $PREFIX/bin is not on your PATH" ;; esac
echo "next: set HOST in ~/.config/cmux-rc/config, then run: cmux-rc --host-install"
