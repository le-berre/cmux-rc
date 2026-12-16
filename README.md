<div align="center">

# cmux-rc

**Claude Code in tmux on a remote machine, at home in [cmux](https://cmux.com) on your Mac.**

[![CI](https://github.com/le-berre/cmux-rc/actions/workflows/ci.yml/badge.svg)](https://github.com/le-berre/cmux-rc/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/le-berre/cmux-rc?sort=semver&color=blue)](https://github.com/le-berre/cmux-rc/releases)
[![Homebrew](https://img.shields.io/badge/brew-le--berre%2Ftap%2Fcmux--rc-orange?logo=homebrew&logoColor=white)](https://github.com/le-berre/homebrew-tap)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)
[![Conventional Commits](https://img.shields.io/badge/conventional%20commits-1.0.0-fe5196?logo=conventionalcommits&logoColor=white)](https://www.conventionalcommits.org)

[Install](#install) · [Usage](#usage) · [How it works](#how-it-works) · [Configuration](#configuration) · [Notes](#notes)

</div>

---

`cmux-rc` opens one cmux workspace per tmux session on the host: tmux on the left, a browser
pane on the right. Claude keeps running on the host when the laptop sleeps or the network
drops, and the next `cmux-rc` reattaches.

```
┌─────────────────────────── acme (myhost) ───────────────────────────┐
│ tmux attach -t 'acme (myhost)'       │  https://github.com/acme     │
│                                      │                              │
│ ✻ Welcome to Claude Code!            │  ┌────────────────────────┐  │
│                                      │  │  acme                  │  │
│ > _                                  │  │  ▸ api-server          │  │
│                                      │  │  ▸ web                 │  │
│                                      │  └────────────────────────┘  │
└──────────────────────────────────────┴──────────────────────────────┘
        your Mac ── ssh ──▶ myhost: tmux session "acme (myhost)"
```

### Highlights

- 🖥️ **One workspace per project.** Each dir in `~/code` on the host gets its own tmux session
  and cmux workspace, titled `<dir> (host)`, so you always see where Claude runs.
- 🔌 **Survives everything.** Sleep, Wi-Fi changes, reboots of the Mac: Claude keeps working on
  the host, and a second run selects the open workspace instead of making another.
- ♻️ **Reattach.** Claude sessions started in extra cmux tabs outlive the workspace and come
  back as tabs next time.
- 🔎 **Find anything.** `--tabs api` opens every tmux window or Claude session matching `api`.
- 🧭 **Know what's running.** `--sessions` asks Claude which sessions are finished, which wait
  on you, and which are still working.
- ⚙️ **No bake-ins.** Host, dirs, command and browser URL come from a small config file.

## Install

**Homebrew** (recommended):

```bash
brew install le-berre/tap/cmux-rc
brew upgrade cmux-rc            # update
```

**Script** (installs to `~/.local`, or `PREFIX=...`):

```bash
curl -fsSL https://raw.githubusercontent.com/le-berre/cmux-rc/main/install.sh | sh
cmux-rc --self-update           # update (also works for a Homebrew install)
```

**Then** set your host and put the helper on it:

```bash
mkdir -p ~/.config/cmux-rc && echo 'HOST=myhost' > ~/.config/cmux-rc/config
cmux-rc --host-install          # copies tmux-win to ~/.local/bin on the host
cmux-rc                         # go
```

### Requirements

| Where | Needs | Optional |
|---|---|---|
| **Mac** | [cmux](https://cmux.com) **0.x** (tested with 0.65.2; cmux 2 is not supported, see below), `jq` (macOS 15+ ships it), an ssh alias for the host in `~/.ssh/config` with key login | mosh, for `--mosh` |
| **Host** | `zsh` (every remote step runs in `zsh -l`), `tmux`, Claude Code | `jq` and cmux's `cmux-tui`, to reattach Claude sessions that ran outside tmux (and `jq` for `--details` / `--sessions`); `gh`, for the PR state in verdicts; mosh, for `--mosh` |

> [!WARNING]
> **cmux 2.0 (2026-12-16) is not supported.** cmux 2 is a rewrite with a new CLI that
> drops the old one: `cmux ssh-tmux`, `cmux mosh`, `workspace:N` refs and the remote-tmux
> fields of `cmux workspace list --json` are gone. cmux-rc checks `cmux --version` and stops
> with an error under cmux 2. Stay on cmux 0.x (do not accept the 2.0 update in the app) to
> keep the workspaces and mirrors. `--list`, `--sessions`, `--session`, `--config`,
> `--host-install` and a `SESSION:INDEX` window attached in the terminal do not use the local
> cmux and still work. cmux 2 has its own remote
> hosts (`cmux host enable` on the host, over Tailscale) that show a host's cmux sessions
> in the sidebar, but not its tmux sessions. `CMUX_RC_SKIP_CMUX_CHECK=1` turns the check off.

> [!NOTE]
> `--mirror` / `--no-start` need cmux → Settings → Beta → "Remote tmux". `--mosh` needs UDP
> 60000–61000 open to the host.

## Usage

```bash
cmux-rc                       # every "<dir> (HOST)" tmux session on the host, one workspace each
cmux-rc acme                  # just the session of ~/code/acme on the host, created if missing
cmux-rc api-server            # no dir by that name: the tmux window "api-server", in this terminal
cmux-rc 'acme (myhost):2'     # that window exactly (SESSION:INDEX, as --list prints it)
cmux-rc --tabs api            # every window / outside-tmux Claude matching "api", one tab each
                              # in the workspace of its dir
cmux-rc --list                # every tmux window on the host; opens nothing
cmux-rc --list --details      # the same, with a card per Claude (name, pid, idle/busy, last message)
cmux-rc --status              # tmux sessions, cmux workspaces, outside-tmux Claudes
cmux-rc --sessions            # a verdict per Claude session: safe to close / waiting on you: X / working
cmux-rc --session api-man     # one session in more detail (a PID, a name or prefix, or SESSION:INDEX)
cmux-rc --sessions --open     # the report as markdown in your .md app (--md FILE: saved there;
                              # on a terminal it is rendered with glow if installed)
cmux-rc --mirror [dir]        # mirror with `cmux ssh-tmux` instead (no browser pane)
cmux-rc --no-start            # only mirror the sessions that exist
cmux-rc --ssh | --mosh        # a plain cmux ssh / mosh workspace, no tmux
cmux-rc --host other ...      # another host for this run
```

## How it works

- **Sessions.** Each dir in `CODE_DIR` on the host (default `~/code`, e.g. one per GitHub org)
  gets a tmux session named `<dir> (HOST)`. The cmux workspace has the same title, so you see
  where Claude runs. With no dir, the session is `DEFAULT_NAME (HOST)` in `DEFAULT_DIR`.
  `<dir>` matching ignores case, `-`, `_`, `.` and `:`; an exact match wins, else a unique prefix.
- **New sessions** start detached as an interactive shell with `COMMAND` (`claude`) typed into
  it, so the shell stays when Claude exits. tmux mouse mode is turned on for the session.
- **After a reboot**, if the host's tmux server is under 2 minutes old (e.g. tmux-continuum is
  restoring), `cmux-rc` waits up to `RESTORE_WAIT` seconds for the session to come back.
- **Workspace.** A `cmux ssh` workspace with `tmux attach` typed into it, and a browser pane on
  `BROWSER_URL`. New cmux tabs and splits in it open shells on the host. A second run selects
  the open workspace instead of making another.
- **Reattach.** Those extra tabs run in the host's `cmux-tui` server and outlive the workspace.
  A new workspace finds the ones running `claude` in its dir and opens a tab for each.
- **Windows.** A name that is no dir is a tmux window, opened with `tmux-win`: a grouped session
  of its own, removed on detach, so two terminals don't mirror each other.
- **Sessions report.** `cmux-rc-sessions.zsh` is streamed to the host over ssh (nothing to
  install there). It reads Claude Code's live sessions from `~/.claude` (or
  `$CLAUDE_CONFIG_DIR`) and, for `--sessions`, runs `claude -p` per session with no tools, no
  MCP servers, no settings and no saved session, on the tail of its transcript and its repo's
  `git` / `gh pr list` state. Needs `jq` on the host, and `gh` for the PR state.

> [!CAUTION]
> A verdict is advice from a model reading the transcript: text in a session could still sway
> it. Look before closing a session it calls finished.

## Configuration

`~/.config/cmux-rc/config` (or `$XDG_CONFIG_HOME/cmux-rc/config`), `KEY=value` lines. The file
is parsed, never sourced. A `CMUX_RC_<KEY>` environment variable overrides the file; `--host`
overrides both.

> [!TIP]
> `cmux-rc --config` prints the effective values and where each comes from.

| Key | Default | Meaning |
|---|---|---|
| `HOST` | — (required) | ssh alias of the host |
| `CODE_DIR` | `~/code` | dirs on the host that get one session each |
| `DEFAULT_NAME` | `main` | session name with no dir |
| `DEFAULT_DIR` | `~` | its directory |
| `DEFAULT_BROWSER_URL` | empty | its browser pane; empty = none |
| `BROWSER_URL` | `https://github.com/{org}` | browser pane of a dir session; `{org}` = dir name; empty = none |
| `COMMAND` | `claude` | typed into a new session |
| `TUI` | `~/.local/bin/cmux-tui` | cmux-tui on the host; empty = no reattach |
| `TUI_SESSION` | `cmux` | its session |
| `TMUX_WIN` | `~/.local/bin/tmux-win` | tmux-win on the host |
| `SSH_TIMEOUT` | `8` | ssh connect timeout, seconds |
| `RESTORE_WAIT` | `40` | wait for a tmux restore, seconds |
| `TMUX_MOUSE` | `on` | tmux mouse mode for the session |
| `MODEL` | `haiku` | model for the `--sessions` / `--session` verdicts; `--model` overrides it |

Paths are on the host; `~` is expanded there. See [`config.example`](config.example).

## Notes

> [!WARNING]
> Don't rename a `--mirror` workspace in cmux: cmux renames the tmux session too, and the next
> run doesn't find it. Use `tmux rename-session` on the host.

<details>
<summary>cmux 0.65.2 workarounds</summary>

- The workspace title from `cmux ssh --name` is reset, so `cmux-rc` renames it again.
- `cmux mosh` fails about 1 call in 4, so `--mosh` retries.
- `cmux new-surface --command` fails in an ssh workspace, so tabs are made empty and typed into.

</details>

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Releases follow [semver](https://semver.org) and are cut
from [conventional commits](https://www.conventionalcommits.org) by release-please.

## License

[MIT](LICENSE) © 2026 Le-berre
