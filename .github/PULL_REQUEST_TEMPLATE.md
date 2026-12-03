# Pull Request

## Summary

<!-- One or two sentences on what this PR changes and why. -->

## Type of change

- [ ] Bug fix
- [ ] New tool (`lib/cmd/`, `box.conf`)
- [ ] Improvement to an existing tool command
- [ ] Refactor / cleanup in `lib/base.sh`, `lib/cmd/common.sh` or `lib/menu.sh`
- [ ] Documentation only
- [ ] CI / repo hygiene

## Checklist

- [ ] `bats tests/` passes
- [ ] `shellcheck --severity=warning -e SC1091 -e SC2034 <files>` passes
      (or the CI job is green on this branch)
- [ ] If a new tool was added: it is in `FYS_TOOLS`, `box.conf` and the tests
- [ ] No French strings, comments, or variable names introduced
- [ ] No `Co-Authored-By: Claude` line in any commit message

## Manual test

<!-- What did you actually run? Paste the menu choices / commands and a
short transcript or screenshot if relevant. -->
