# Adding a tool

1. **Install.** Add the Debian package to `packages=` in `box.conf`. A tool
   not in Debian main needs a pinned download: in RedZone `lib/binaries.sh`
   and in `binary_spec` of `install.sh`, same URL and SHA-256.
2. **Command.** In the matching `lib/cmd/<group>.sh`, add `modes_<tool>` (one
   `mode|label` line per mode, `custom` last) and `cmd_<tool>`. Copy the shape
   of `cmd_dnsenum`: `parse_opts`, `require`, `need`, run, `report`.
3. **Registry.** Add `"<tool>|<Label>"` to `FYS_TOOLS` in `lib/cmd/common.sh`.
   The menu, `--help` and the dispatcher read it.
4. **Raw packets?** Run the tool through `priv` (or `custom <tool> priv`).
5. **Tests.** Add cases to `tests/<group>.bats` with `fake <tool>`: the
   arguments passed, the output file, a failure reported as a failure.
6. A new option needs a validator in `lib/base.sh` and a branch in `parse_opts`.
