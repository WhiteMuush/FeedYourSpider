# Architecture

## Layout

```
feedyourspider.sh    entry point
install.sh           native install from box.conf
box.conf             tools: Debian packages and pinned binaries
lib/base.sh          colors, log_*, die, ask, need, valid_*, out_*, priv
lib/cmd/common.sh    FYS_TOOLS registry, parse_opts, require, tee_to, report, custom
lib/cmd/scan.sh      cmd_nmap cmd_masscan cmd_arpscan cmd_hping3
lib/cmd/capture.sh   cmd_tcpdump cmd_tshark cmd_netcat
lib/cmd/web.sh       cmd_nikto cmd_whatweb cmd_dnsenum
lib/menu.sh          menu_loop, menu_tool
```

## Flow

1. `feedyourspider.sh` sources `lib/base.sh`, `lib/cmd/*.sh`, `lib/menu.sh`.
2. No argument: `menu_loop` shows the tools from `FYS_TOOLS`. A tool shows its
   modes from `modes_<tool>`. The pick runs `cmd_<tool> <mode>` in a subshell,
   so a failure or `Ctrl+C` returns to the menu.
3. With arguments: `feedyourspider <tool> <mode> [options]` calls the same
   `cmd_<tool>`.
4. `cmd_<tool>` parses options (`parse_opts` validates every value), asks for
   what is missing (`require`), checks the tool is there (`need`), runs it and
   closes with `report`, which passes the tool's exit code through.

## Rules

- No install at run time. A missing tool prints a hint to `install.sh` and box.conf.
- stdout carries data, every log line goes to stderr.
- Tools that need raw packets go through `priv`: root or NET_RAW runs directly,
  otherwise `sudo`, otherwise a clear error.
- Values reach tools as separate arguments, never through a shell. The `custom`
  mode splits on spaces only.
- Exit codes: 0 success, the tool's code on failure, 2 bad usage.

## Install

`box.conf` is the single tool list. The RedZone box installs `packages=` with
apt and `binaries=` from RedZone's pinned catalog. `install.sh` does the same
natively: apt, then nikto from the same archive and SHA-256, unpacked to
`/opt/nikto`. A second run changes nothing.
