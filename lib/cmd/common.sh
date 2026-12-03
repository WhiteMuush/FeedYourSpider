#!/usr/bin/env bash
# lib/cmd/common.sh - option parsing, required inputs, run and report helpers,
# shared by every tool command. Source-only, after lib/base.sh.

if [[ -n "${FEEDYOURSPIDER_CMD_COMMON_LOADED:-}" ]]; then
    return 0
fi
FEEDYOURSPIDER_CMD_COMMON_LOADED=1

# The tools in menu order: "<command>|<label>". Each has cmd_<command> and
# modes_<command> in lib/cmd/.
# shellcheck disable=SC2034  # read by feedyourspider.sh and lib/menu.sh
readonly FYS_TOOLS=(
    "nmap|Nmap" "netcat|Netcat" "tcpdump|Tcpdump" "tshark|Wireshark (tshark)"
    "hping3|Hping3" "arpscan|Arp-scan" "masscan|Masscan" "nikto|Nikto"
    "dnsenum|Dnsenum" "whatweb|Whatweb"
)

FY_TARGET="" FY_PORT="" FY_PORTS="" FY_IFACE="" FY_URL="" FY_DOMAIN=""
FY_FILE="" FY_NAME="" FY_PROTO="" FY_FILTER=""
FY_EXTRA=()

# usage_err <msg>: a wrong invocation. Code 2 tells a caller it was misused.
usage_err() { log_error "$*"; exit 2; }

valid_name()   { [[ "$1" =~ ^[A-Za-z0-9._-]+$ && "$1" != . && "$1" != .. ]]; }
# A BPF expression is one argument; a leading dash would read as an option.
valid_filter() { [[ -n "$1" && "$1" != -* ]]; }

# shellcheck disable=SC2034  # FY_* are read by lib/cmd/*.sh
# parse_opts [--opt value]... [-- words]: fill FY_*, words after -- in FY_EXTRA.
# Each value is validated here, so no tool gets a tainted argument.
parse_opts() {
    FY_TARGET="" FY_PORT="" FY_PORTS="" FY_IFACE="" FY_URL="" FY_DOMAIN=""
    FY_FILE="" FY_NAME="" FY_PROTO="" FY_FILTER=""
    FY_EXTRA=()
    local opt
    while (( $# )); do
        opt="$1"
        if [[ "${opt}" == -- ]]; then
            shift
            FY_EXTRA=("$@")
            break
        fi
        (( $# >= 2 )) || usage_err "${opt} needs a value"
        case "${opt}" in
            --target) FY_TARGET="$2"; valid_target "$2" || usage_err "invalid target: $2" ;;
            --port)   FY_PORT="$2";   valid_port "$2"   || usage_err "invalid port: $2" ;;
            --ports)  FY_PORTS="$2";  valid_ports "$2"  || usage_err "invalid ports: $2" ;;
            --iface)  FY_IFACE="$2";  valid_iface "$2"  || usage_err "invalid interface: $2" ;;
            --url)    FY_URL="$2";    valid_url "$2"    || usage_err "invalid url: $2" ;;
            --domain) FY_DOMAIN="$2"; valid_hostname "$2" || usage_err "invalid domain: $2" ;;
            --proto)  FY_PROTO="$2";  valid_proto "$2"  || usage_err "invalid protocol: $2 (tcp or udp)" ;;
            --file)   FY_FILE="$2" ;;
            --name)   FY_NAME="$2";   valid_name "$2"   || usage_err "invalid name: $2" ;;
            --filter) FY_FILTER="$2"; valid_filter "$2" || usage_err "invalid filter: $2" ;;
            *) usage_err "unknown option: ${opt}" ;;
        esac
        shift 2
    done
}

# require <VAR> <label> <validator> [default]: ask when unset, then validate.
require() {
    local var="$1" label="$2" check="$3" default="${4:-}"
    if [[ -z "${!var}" ]]; then
        printf -v "${var}" '%s' "$(ask "${label}" "${default}")"
    fi
    "${check}" "${!var}" || die "invalid ${label,,}: ${!var}"
}

# require_file: FY_FILE must name an existing regular file.
require_file() {
    [[ -n "${FY_FILE}" ]] || FY_FILE="$(ask 'Path to the file')"
    [[ -f "${FY_FILE}" ]] || die "file not found: ${FY_FILE}"
}

# tee_to <file> <cmd...>: show and keep the output, return the command's status.
tee_to() {
    local file="$1"; shift
    local -; set -o pipefail
    "$@" | tee -- "${file}"
}

# report <rc> <tool> <path>: one closing line, and the status passed through.
report() {
    local rc="$1" tool="$2" path="$3"
    if (( rc == 0 )); then
        log_success "${tool} done: ${path}"
    else
        log_error "${tool} failed (exit ${rc})"
    fi
    return "${rc}"
}

# custom <tool> [priv]: run the tool with FY_EXTRA, asked for when empty.
# Words are split on spaces only: no quotes, globs or expansions are applied.
custom() {
    local tool="$1" runner="${2:-}"
    if (( ${#FY_EXTRA[@]} == 0 )); then
        read -ra FY_EXTRA <<< "$(ask "Arguments for ${tool}")"
    fi
    (( ${#FY_EXTRA[@]} )) || usage_err "no arguments given for ${tool}"
    log_step "Running: ${tool} ${FY_EXTRA[*]}"
    if [[ "${runner}" == priv ]]; then
        priv "${tool}" "${FY_EXTRA[@]}"
    else
        "${tool}" "${FY_EXTRA[@]}"
    fi
}

# run_as <0|1> <cmd...>: 1 goes through priv, 0 runs as is.
run_as() {
    local privileged="$1"; shift
    if (( privileged )); then
        priv "$@"
    else
        "$@"
    fi
}
