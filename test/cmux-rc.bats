#!/usr/bin/env bats
# Offline tests: ssh and cmux are stubs (test/stubs), no network, no cmux needed.

setup() {
  ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  export PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
  export XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/xdg" STUB_LOG="$BATS_TEST_TMPDIR/log"
  unset CMUX_RC_CONFIG CMUX_RC_HOST CMUX_RC_CODE_DIR CMUX_RC_TUI CMUX_RC_BROWSER_URL
  mkdir -p "$XDG_CONFIG_HOME/cmux-rc"
  CONF="$XDG_CONFIG_HOME/cmux-rc/config"
}
rc() { run "$ROOT/bin/cmux-rc" "$@"; }

@test "--version prints the version" {
  rc --version
  [ "$status" -eq 0 ]
  [[ $output =~ ^cmux-rc\ [0-9]+\.[0-9]+\.[0-9]+$ ]]
}

@test "--help needs no host" {
  rc --help
  [ "$status" -eq 0 ]
  [[ $output == *"Usage:"* ]]
}

@test "no host configured is an error with a hint" {
  rc --status
  [ "$status" -eq 2 ]
  [[ $output == *"no host"* ]]
}

@test "--config shows defaults and their source" {
  rc --config
  [ "$status" -eq 0 ]
  [[ $output == *$'CODE_DIR=~/code\t# default'* ]]
  [[ $output == *$'DEFAULT_NAME=main\t# default'* ]]
}

@test "config file < env < --host" {
  printf '# comment\nHOST=fromfile\nCODE_DIR="~/src"\n' >"$CONF"
  rc --config
  [[ $output == *"HOST=fromfile"* ]]
  [[ $output == *"CODE_DIR=~/src"* ]]
  CMUX_RC_HOST=fromenv rc --config
  [[ $output == *$'HOST=fromenv\t# env CMUX_RC_HOST'* ]]
  CMUX_RC_HOST=fromenv rc --host fromflag --config
  [[ $output == *$'HOST=fromflag\t# flag --host'* ]]
}

@test "unknown config key is warned about and ignored" {
  printf 'NOPE=1\nHOST=h\n' >"$CONF"
  rc --config
  [ "$status" -eq 0 ]
  [[ $output == *"unknown key 'NOPE'"* ]]
}

@test "config file is parsed, not sourced" {
  printf 'HOST=$(touch %s/pwned)\n' "$BATS_TEST_TMPDIR" >"$CONF"
  rc --status
  [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
  [ "$status" -eq 2 ]
  [[ $output == *"bad host"* ]]
}

@test "bad values are refused" {
  CMUX_RC_HOST="a;b" rc --status;             [ "$status" -eq 2 ]
  CMUX_RC_HOST=h CMUX_RC_CODE_DIR="~/x'y" rc --status; [ "$status" -eq 2 ]
  CMUX_RC_HOST=h CMUX_RC_TMUX_MOUSE=maybe rc --status; [ "$status" -eq 2 ]
  CMUX_RC_HOST=h CMUX_RC_SSH_TIMEOUT=x rc --status;    [ "$status" -eq 2 ]
  CMUX_RC_HOST=h rc 'bad/org';                [ "$status" -eq 2 ]
}

@test "--tabs needs a text" {
  CMUX_RC_HOST=h rc --tabs
  [ "$status" -eq 2 ]
}

@test "--list over a failing ssh is an error" {
  CMUX_RC_HOST=h STUB_SSH_RC=255 rc --list
  [ "$status" -eq 1 ]
  [[ $output == *"could not read the windows of 'h'"* ]]
}

@test "--list prints the host's lines" {
  CMUX_RC_HOST=h STUB_SSH_OUT=$'ok\n  s (h):0   zsh   ~/code/s' rc --list
  [ "$status" -eq 0 ]
  [[ $output == *"s (h):0"* ]]
}

@test "the configuration reaches the host as arguments, quoted" {
  CMUX_RC_HOST=h CMUX_RC_CODE_DIR="~/my code" STUB_SSH_OUT=ok rc --list
  grep -q "zsh -l -s -- '~/my code' 'main' '~'" "$STUB_LOG"
}

@test "--host-install sends tmux-win to TMUX_WIN" {
  CMUX_RC_HOST=h STUB_SSH_OUT=/home/u/.local/bin/tmux-win rc --host-install
  [ "$status" -eq 0 ]
  [[ $output == *"installed tmux-win on h"* ]]
  grep -q "'~/.local/bin/tmux-win'" "$STUB_LOG"
}

@test "--host-install finds share/ through a symlink" {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  ln -s "$ROOT/bin/cmux-rc" "$BATS_TEST_TMPDIR/bin/cmux-rc"
  CMUX_RC_HOST=h STUB_SSH_OUT=x run "$BATS_TEST_TMPDIR/bin/cmux-rc" --host-install
  [ "$status" -eq 0 ]
}

@test "--tabs takes any text, such as a version" {
  CMUX_RC_HOST=h STUB_SSH_RC=255 rc --tabs 2.1.325
  [ "$status" -eq 1 ]
  [[ $output == *"could not read the windows"* ]]
}

@test "an org name may hold a space or a dot" {
  CMUX_RC_HOST=h STUB_SSH_RC=1 rc 'my org.x'
  [ "$status" -eq 1 ]
  [[ $output != *"bad org name"* ]]
}

@test "tmux-win takes -d and --cmux in any order, not both" {
  run "$ROOT/share/cmux-rc/tmux-win" -d --cmux x
  [ "$status" -eq 2 ]
  [[ $output == *"do not go together"* ]]
  run "$ROOT/share/cmux-rc/tmux-win" --bogus x
  [ "$status" -eq 2 ]
}

@test "cmux 0.x passes the cmux check" {
  CMUX_RC_HOST=h rc --ssh
  [ "$status" -eq 0 ]
  grep -q "^cmux ssh h --name h" "$STUB_LOG"
}

@test "cmux 2 is refused before any cmux call" {
  CMUX_RC_HOST=h STUB_CMUX_VERSION="cmux 2.0.0 (7200e98d1; ghostty cb1ef70)" rc --ssh
  [ "$status" -eq 2 ]
  [[ $output == *"cmux-rc needs cmux 0.x"* ]]
  ! grep -q "^cmux ssh" "$STUB_LOG"
}

@test "cmux 2 with an internal 0.x version is refused too" {
  CMUX_RC_HOST=h STUB_CMUX_VERSION="cmux 0.1.0 (786ab29; ghostty cb1ef70)" STUB_SSH_OUT=ok rc acme
  [ "$status" -eq 2 ]
  [[ $output == *"cmux-rc needs cmux 0.x"* ]]
}

@test "--list works with cmux 2" {
  CMUX_RC_HOST=h STUB_CMUX_VERSION="cmux 2.0.0 (7200e98d1; ghostty cb1ef70)" STUB_SSH_OUT=$'ok\n  s (h):0   zsh   ~/code/s' rc --list
  [ "$status" -eq 0 ]
  [[ $output == *"s (h):0"* ]]
}

@test "CMUX_RC_SKIP_CMUX_CHECK=1 skips the cmux check" {
  CMUX_RC_HOST=h CMUX_RC_SKIP_CMUX_CHECK=1 STUB_CMUX_VERSION="cmux 2.0.0 (x; ghostty y)" rc --ssh
  [ "$status" -eq 0 ]
}

@test "under cmux 2 an org is refused before the host is asked" {
  CMUX_RC_HOST=h STUB_CMUX_VERSION="cmux 2.0.0 (x; ghostty y)" STUB_SSH_RC=3 rc api-server
  [ "$status" -eq 2 ]
  [[ $output == *"SESSION:INDEX window"* ]]
  ! grep -q "zsh -l -s" "$STUB_LOG"
}

@test "under cmux 2 a SESSION:INDEX window still attaches in the terminal" {
  CMUX_RC_HOST=h STUB_CMUX_VERSION="cmux 2.0.0 (x; ghostty y)" rc 'api (h):2' </dev/null
  [[ $output != *"cmux-rc needs cmux 0.x"* ]]
  [[ $output == *"a window needs a terminal"* ]]   # it got to the window path
}
