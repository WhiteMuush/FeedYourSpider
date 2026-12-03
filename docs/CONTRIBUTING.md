# Contributing to FeedYourSpider

Thanks for considering a contribution. FeedYourSpider is intentionally
small: an interactive menu around well-known network and recon tools.
Most contributions are either a new tool module or a bug fix in an
existing one.

## Quick start (local setup)

```bash
git clone https://github.com/WhiteMuush/FeedYourSpider.git
cd FeedYourSpider
chmod +x feedyourspider.sh
./feedyourspider.sh
```

No build step. The script sources every file under `lib/` and dispatches
menu choices to the matching command.

## Repository layout

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full layout and
boot sequence. In short:

```
feedyourspider.sh   Entry point: menu, or one command.
lib/base.sh         Logging, validation, output paths, privileges.
lib/cmd/*.sh        One cmd_<tool> per tool, grouped by area.
lib/menu.sh         Menus; entries only call cmd_<tool>.
install.sh          Native install from box.conf.
```

## Conventions

- Shebang `#!/usr/bin/env bash`; `set -euo pipefail` in the entry point.
  A command that may fail is checked: `tool ... || rc=$?`, then `report`.
- Quote every variable: `"${var}"`, `"${arr[@]}"`.
- Functions: `cmd_<tool>`, `modes_<tool>`, `valid_<kind>`.
- Logs go to stderr through `log_step`, `log_info`, `log_warn`, `log_error`,
  `log_success`. Prompts use `ask` and `require`.
- No install at run time: tools come from `box.conf`.
- All code, comments, log messages and prompts are in **English**.
- Comments only for a non-obvious why.

## Adding a new tool

See [ADDING_A_TOOL.md](ADDING_A_TOOL.md).

## Before opening a PR

```bash
bats tests/        # or: podman run --rm -v "$PWD:/code:Z" -w /code bats/bats:1.14.0 tests/
shellcheck -x --severity=warning -e SC1091 feedyourspider.sh install.sh lib/*.sh lib/cmd/*.sh
```

The CI runs shellcheck, `bash -n`, a smoke test and the bats suite. PRs whose
CI is red will not be merged until the issues are addressed.

## Commit messages

Follow the [Conventional Commits](https://www.conventionalcommits.org)
convention used in the existing history:

```
feat: add gobuster module
fix(netcat): handle BSD nc -p variant
refactor(cmd): share the report helper
docs(adding_a_tool): clarify menu wiring
ci: bump shellcheck action
```

Do not add `Co-Authored-By` lines that credit AI assistants. Human
contributors only.

## Code of Conduct

By participating you agree to abide by the [Code of Conduct](CODE_OF_CONDUCT.md).

## Security

For vulnerabilities, please follow [SECURITY.md](SECURITY.md) instead of
opening a public issue.
