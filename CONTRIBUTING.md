# Contributing

## Develop

```bash
brew install shellcheck bats-core
shellcheck bin/cmux-rc share/cmux-rc/tmux-win install.sh
bats test/
```

The tests are offline: `test/stubs` stands in for `ssh` and `cmux`. For a live check, point
`CMUX_RC_CONFIG` at a test config and run `bin/cmux-rc --list` / `--status` against a host.

`bin/cmux-rc` runs under macOS `/bin/bash` 3.2: no associative arrays, no `mapfile`, no `${x,,}`.
Scripts sent to the host are zsh.

## Commits and pull requests

Use [Conventional Commits](https://www.conventionalcommits.org): `feat:`, `fix:`, `docs:`,
`refactor:`, `test:`, `ci:`, `build:`, `chore:`; `feat!:` or a `BREAKING CHANGE:` footer for a
breaking change. PRs are squash-merged, so the **PR title** is the commit that lands, and CI
checks it.

## Releases

[release-please](https://github.com/googleapis/release-please) keeps a release PR open on
`main` that bumps the version (in `bin/cmux-rc` and `.release-please-manifest.json`) and
`CHANGELOG.md` from the commits. Merging it tags `vX.Y.Z`, publishes the GitHub release, and
updates the Homebrew formula in [le-berre/homebrew-tap](https://github.com/le-berre/homebrew-tap).
Before 1.0.0, `feat:` bumps the minor version and `fix:` the patch.
