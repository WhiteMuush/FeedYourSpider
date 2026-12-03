#!/usr/bin/env bash
# lib/base.sh - shared primitives for FeedYourSpider: colors, logging, prompts,
# tool checks, input validation, output paths and the privilege runner.

if [[ -n "${FEEDYOURSPIDER_BASE_LOADED:-}" ]]; then
    return 0
fi
FEEDYOURSPIDER_BASE_LOADED=1

# shellcheck disable=SC2034  # shown by lib/menu.sh and --version
readonly FEEDYOURSPIDER_VERSION="2.0.0"

if [[ -t 1 && -z "${NO_COLOR:-}" ]] && command -v tput >/dev/null 2>&1 \
        && [[ -n "${TERM:-}" && "${TERM}" != dumb ]]; then
    RESET="$(tput sgr0)"; BOLD="$(tput bold)"; DIM="$(tput dim)"
    RED="$(tput setaf 9)"; GREEN="$(tput setaf 10)"; YELLOW="$(tput setaf 11)"
    CYAN="$(tput setaf 14)"; MAGENTA="$(tput setaf 13)"
else
    RESET=""; BOLD=""; DIM=""; RED=""; GREEN=""; YELLOW=""; CYAN=""; MAGENTA=""
fi
# shellcheck disable=SC2034  # BOLD and DIM are used by lib/menu.sh
readonly RESET BOLD DIM RED GREEN YELLOW CYAN MAGENTA

# Diagnostics always go to stderr: callers capture a command's stdout for data.
log_step()    { printf '%b[*]%b %s\n' "${MAGENTA}" "${RESET}" "$*" >&2; }
log_info()    { printf '%b[i]%b %s\n' "${CYAN}"    "${RESET}" "$*" >&2; }
log_warn()    { printf '%b[!]%b %s\n' "${YELLOW}"  "${RESET}" "$*" >&2; }
log_error()   { printf '%b[-]%b %s\n' "${RED}"     "${RESET}" "$*" >&2; }
log_success() { printf '%b[+]%b %s\n' "${GREEN}"   "${RESET}" "$*" >&2; }

# die <msg>: report and stop the whole run.
die() { log_error "$*"; exit 1; }

# ask <label> [default]: one value. read's prompt goes to stderr, so only the
# value reaches a capturing caller on stdout.
ask() {
    local label="$1" default="${2:-}" reply
    if [[ -n "${default}" ]]; then
        read -rp "${label} [${default}]: " reply
        printf '%s' "${reply:-$default}"
    else
        read -rp "${label}: " reply
        printf '%s' "${reply}"
    fi
}

# need <tool>: 0 if callable, else a message pointing at the install and 1.
need() {
    command -v "$1" >/dev/null 2>&1 && return 0
    log_warn "$1 is missing: install it with ./install.sh, or add it to box.conf"
    return 1
}

# --- Validation: silent predicates, the caller reports -----------------------

valid_port() { [[ "$1" =~ ^[0-9]{1,5}$ ]] && (( 10#$1 >= 1 && 10#$1 <= 65535 )); }

# nmap/masscan port lists: 80 | 1-1000 | 22,80,443 | 1-100,443.
valid_ports() { [[ "$1" =~ ^[0-9]+(-[0-9]+)?(,[0-9]+(-[0-9]+)?)*$ ]]; }

valid_ipv4() {
    local o
    [[ "$1" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] || return 1
    for o in "${BASH_REMATCH[@]:1}"; do
        (( 10#$o <= 255 )) || return 1
    done
}

# RFC 1123 labels: letters, digits, inner hyphens.
valid_hostname() {
    (( ${#1} <= 253 )) || return 1
    [[ "$1" =~ ^([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)*[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$ ]]
}

valid_host() { valid_ipv4 "$1" || valid_hostname "$1"; }

valid_cidr() {
    [[ "$1" == */* ]] || return 1
    local prefix="${1#*/}"
    [[ "${prefix}" =~ ^[0-9]{1,2}$ ]] && (( 10#${prefix} <= 32 )) && valid_ipv4 "${1%/*}"
}

# A scan target: a host or an IPv4 range.
valid_target() { valid_host "$1" || valid_cidr "$1"; }

# http(s) only, a host, no spaces, quotes or shell expansion characters.
valid_url() {
    local re='^https?://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[A-Za-z0-9._~%/?#&=+:,;@!*-]*)?$'
    [[ "$1" =~ ${re} ]]
}

# "any" or a kernel interface name (15 characters at most).
valid_iface() { [[ "$1" == any || "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,14}$ ]]; }

valid_proto() { [[ "$1" == tcp || "$1" == udp ]]; }

# --- Output paths -------------------------------------------------------------

# In a RedZone box HOME is a throwaway tmpfs: REDZONE_DATA is the kept folder.
out_root() { printf '%s' "${FEEDYOURSPIDER_OUTPUT_ROOT:-${REDZONE_DATA:-${HOME}}}"; }

# out_dir <tool>: create and print the tool's result folder.
out_dir() {
    local dir
    dir="$(out_root)/feedyourspider_$1"
    mkdir -p -- "${dir}" || die "cannot create ${dir}"
    printf '%s' "${dir}"
}

# out_file <tool> <name>: a timestamped path in the tool folder, no extension.
out_file() {
    local dir
    dir="$(out_dir "$1")" || return 1
    printf '%s/%s_%s' "${dir}" "${2//[^A-Za-z0-9._-]/_}" "$(date +%Y%m%d_%H%M%S)"
}

# --- Privileges -----------------------------------------------------------------

# One probe decides whether this process may open raw sockets (root, or the
# NET_RAW cap a RedZone box grants).
has_raw_socket() {
    case "${_FYS_RAW_SOCKET:-}" in
        yes) return 0 ;;
        no)  return 1 ;;
    esac
    local rc=1
    if command -v python3 >/dev/null 2>&1; then
        python3 -I - <<'PY' 2>/dev/null
import socket, sys
try:
    socket.socket(socket.AF_INET, socket.SOCK_RAW, socket.IPPROTO_TCP).close()
except OSError:
    sys.exit(1)
PY
        rc=$?
    fi
    if (( rc == 0 )); then _FYS_RAW_SOCKET=yes; else _FYS_RAW_SOCKET=no; fi
    return "${rc}"
}

# priv <tool> [args]: run a tool that needs raw packets, returning its status.
# Root or raw-socket rights run it directly; otherwise sudo; otherwise stop.
priv() {
    local tool="$1"; shift
    if (( ${_FYS_EUID:-${EUID}} == 0 )); then
        "${tool}" "$@"
    elif has_raw_socket; then
        # nmap trusts only uid 0 unless told the caps are there.
        if [[ "${tool}" == nmap ]]; then
            "${tool}" --privileged "$@"
        else
            "${tool}" "$@"
        fi
    elif command -v sudo >/dev/null 2>&1; then
        log_info "${tool} needs raw packets: running it with sudo"
        sudo "${tool}" "$@"
    else
        log_error "${tool} needs raw packet rights: run as root, or in the RedZone box"
        return 1
    fi
}
