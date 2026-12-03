# FeedYourSpider

![FeedYourSpider](https://github.com/user-attachments/assets/9dc512ae-4349-4b13-b5ff-6e227ef8d26d)

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![CI](https://github.com/WhiteMuush/FeedYourSpider/actions/workflows/ci.yml/badge.svg)](https://github.com/WhiteMuush/FeedYourSpider/actions/workflows/ci.yml)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](docs/CONTRIBUTING.md)

**FeedYourSpider** is a launcher for the network and recon tools you reach for
daily. Use the menu, or run one command: it checks the target, runs the tool
with sensible presets and saves the output to a timestamped file.

## Quick start

```bash
git clone https://github.com/WhiteMuush/FeedYourSpider.git
cd FeedYourSpider
sudo ./install.sh          # Debian, Ubuntu, Kali: the tools listed in box.conf
./feedyourspider.sh        # the menu
```

Or one command, no menu:

```bash
./feedyourspider.sh nmap quick --target 10.0.0.0/24
./feedyourspider.sh tcpdump port --port 443 --iface eth0
./feedyourspider.sh nikto url --url https://example.com
./feedyourspider.sh nmap custom -- -sU -p 53 10.0.0.1
./feedyourspider.sh nmap   # lists the nmap modes
```

A missing value is asked for. Every value is validated before a tool runs.
Output lands in `$HOME/feedyourspider_<tool>/` (override the root with
`FEEDYOURSPIDER_OUTPUT_ROOT`; in a [RedZone](#redzone) box, the kept data
folder). `Ctrl+C` stops a live capture and returns to the menu.

On another distribution, `install.sh` stops and lists the packages to install
yourself, or run FeedYourSpider in its [RedZone](#redzone) box.

## Tools

| Area | Tools |
|---|---|
| **Scan** | [Nmap](https://nmap.org/), [masscan](https://github.com/robertdavidgraham/masscan), [arp-scan](https://github.com/royhills/arp-scan), [hping3](http://www.hping.org/) |
| **Capture** | [tcpdump](https://www.tcpdump.org/), [TShark](https://www.wireshark.org/docs/man-pages/tshark.html), [Netcat](https://salsa.debian.org/debian/netcat-openbsd) |
| **Web / DNS** | [Nikto](https://github.com/sullo/nikto), [WhatWeb](https://github.com/urbanadventurer/WhatWeb), [dnsenum](https://github.com/fwaeytens/dnsenum) |

Adding a tool: [docs/ADDING_A_TOOL.md](docs/ADDING_A_TOOL.md).

## Demo

https://github.com/user-attachments/assets/b99f1de3-5ecd-4964-b53c-7a4999e15855

## Project layout

```
feedyourspider.sh    entry point: no argument opens the menu, else one command
install.sh           native install, reads box.conf
box.conf             the single list of tools, every one pinned
lib/
  base.sh            colors, logging, validation, output paths, privileges
  menu.sh            spider art and menus; each entry calls a command
  cmd/
    common.sh        option parsing, prompts, run and report helpers
    scan.sh          nmap masscan arpscan hping3
    capture.sh       tcpdump tshark netcat
    web.sh           nikto whatweb dnsenum
tests/               bats suite, one file per lib file
```

## Requirements

Bash 4+. Raw-packet tools (arp-scan, hping3, masscan, tcpdump, tshark capture,
nmap SYN and aggressive) run as root, with the NET_RAW cap of the RedZone box,
or through `sudo`. Without raw sockets, the other nmap modes fall back to a
TCP connect scan.

## Safety

Use only on systems and networks you are authorized to test. Some operations
need elevated privileges or may trigger security alerts. This is a convenience
wrapper, review commands before running, especially with custom arguments.

## Contributing

PRs and issues welcome. Start with [CONTRIBUTING.md](docs/CONTRIBUTING.md) for
conventions, the checklist and the commands CI runs. Adding a tool is around 30
lines, see [docs/ADDING_A_TOOL.md](docs/ADDING_A_TOOL.md).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).

## Disclaimer

Provided as-is. The author is not responsible for misuse. Use responsibly and
legally.

## RedZone

[RedZone](https://github.com/WhiteMuush/RedZone) runs any toolkit or script in a fresh, hardened Debian box, on any Linux distro. It is optional and installed separately: FeedYourSpider never installs it and never asks for it.

- **Without RedZone**, `./feedyourspider.sh` runs directly on your machine, as described above.
- **With RedZone**, FeedYourSpider runs isolated in a disposable container: non-root user, read-only system, no extra rights unless [`box.conf`](box.conf) declares them. Outputs stay on your machine in `~/.local/share/redzone/feedyourspider/`.

[`box.conf`](box.conf) declares what the box needs (packages, tools, rights). Once [RedZone is installed](https://github.com/WhiteMuush/RedZone#quick-start-local-build):

```bash
cd /path/to/FeedYourSpider && redzone run .   # the first run registers the toolkit
redzone feedyourspider                          # afterwards, from any folder
```

The box ships nmap, masscan, arp-scan, hping3, tcpdump, tshark, dnsenum, whatweb and netcat. nikto is not in the box yet: RedZone adds it with Kali repository support. Raw-packet tools (arp-scan, hping3, masscan, captures) need a raw socket on the real network: they work with docker, but rootless podman denies them on the host network, so run those natively. Results go to `~/.local/share/redzone/feedyourspider/feedyourspider_<tool>/`.
