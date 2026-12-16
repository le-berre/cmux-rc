# cmux-rc

Run Claude Code in tmux on a remote machine and use it from [cmux](https://cmux.com) on your Mac.

`cmux-rc` opens one cmux workspace per tmux session on the host. tmux is on the left and a
browser pane is on the right. Claude keeps running on the host when the laptop sleeps or the
network drops, and the next `cmux-rc` reattaches.

```
┌──────────────── acme (myhost) ───────────────┐
│ tmux attach -t 'acme (myhost)' │ github.com/ │
│ ❯ claude                       │ acme        │
└──────────────────────────────────────────────┘
```

## Install

Homebrew:

```bash
brew install le-berre/tap/cmux-rc
brew upgrade cmux-rc            # update
```

Or without Homebrew (installs to `~/.local`, or `PREFIX=...`):

```bash
curl -fsSL https://raw.githubusercontent.com/le-berre/cmux-rc/main/install.sh | sh
cmux-rc --self-update           # update (also works for a Homebrew install)
```

Then set your host and put the helper on it:

```bash
mkdir -p ~/.config/cmux-rc && echo 'HOST=myhost' > ~/.config/cmux-rc/config
cmux-rc --host-install          # copies tmux-win to ~/.local/bin on the host
cmux-rc                         # go
```

### Requirements

- **Mac:** [cmux](https://cmux.com) (tested with 0.65.2), `jq` (macOS 15+ ships it), and an
  ssh alias for the host in `~/.ssh/config` with key login.
- **Host:** `zsh` (every remote step runs in `zsh -l`), `tmux`, Claude Code. Optional: `jq` and
  cmux's `cmux-tui` there, to reattach Claude sessions that ran outside tmux.
- `--mirror` / `--no-start` need cmux → Settings → Beta → "Remote tmux". `--mosh` needs mosh on
  both machines and UDP 60000–61000 open to the host.

## Usage

```bash
cmux-rc                       # every "<dir> (HOST)" tmux session on the host, one workspace each
cmux-rc acme                  # just the session of ~/code/acme on the host, created if missing
cmux-rc api-server            # no dir by that name: the tmux window "api-server", in this terminal
cmux-rc 'acme (myhost):2'     # that window exactly (SESSION:INDEX, as --list prints it)
cmux-rc --tabs api            # every window / outside-tmux Claude matching "api", one tab each
                              # in the workspace of its dir
cmux-rc --list                # every tmux window on the host; opens nothing
cmux-rc --status              # tmux sessions, cmux workspaces, outside-tmux Claudes
cmux-rc --mirror [dir]        # mirror with `cmux ssh-tmux` instead (no browser pane)
cmux-rc --no-start            # only mirror the sessions that exist
cmux-rc --ssh | --mosh        # a plain cmux ssh / mosh workspace, no tmux
cmux-rc --host other ...      # another host for this run
```

### How it works

- **Sessions.** Each dir in `CODE_DIR` on the host (default `~/code`, e.g. one per GitHub org)
  gets a tmux session named `<dir> (HOST)`. The cmux workspace has the same title, so you see
  where Claude runs. With no dir, the session is `DEFAULT_NAME (HOST)` in `DEFAULT_DIR`.
  `<dir>` matching ignores case, `-` and `_`; an exact match wins, else a unique prefix.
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

## Configuration

`~/.config/cmux-rc/config` (or `$XDG_CONFIG_HOME/cmux-rc/config`), `KEY=value` lines. The file
is parsed, never sourced. A `CMUX_RC_<KEY>` environment variable overrides the file; `--host`
overrides both. `cmux-rc --config` prints the effective values and where each comes from.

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

Paths are on the host; `~` is expanded there. See [`config.example`](config.example).

## Notes

- Don't rename a `--mirror` workspace in cmux: cmux renames the tmux session too, and the next
  run doesn't find it. Use `tmux rename-session` on the host.
- cmux 0.65.2 workarounds: the workspace title from `cmux ssh --name` is reset, so `cmux-rc`
  renames it again; `cmux mosh` fails about 1 call in 4, so `--mosh` retries;
  `cmux new-surface --command` fails in an ssh workspace, so tabs are made empty and typed into.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Releases follow [semver](https://semver.org) and are cut
from [conventional commits](https://www.conventionalcommits.org) by release-please.

## License

[MIT](LICENSE)
