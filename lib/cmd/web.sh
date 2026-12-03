#!/usr/bin/env bash
# lib/cmd/web.sh - web and DNS reconnaissance: nikto, whatweb, dnsenum.
# Source-only, after lib/base.sh and lib/cmd/common.sh.

if [[ -n "${FEEDYOURSPIDER_CMD_WEB_LOADED:-}" ]]; then
    return 0
fi
FEEDYOURSPIDER_CMD_WEB_LOADED=1

# url_host <url>: the host part, for a readable file name.
url_host() {
    local rest="${1#*://}"
    rest="${rest%%/*}"
    printf '%s' "${rest%%:*}"
}

modes_nikto() { printf '%s\n' "url|Scan a URL" "host|Scan a host and port" "custom|Custom arguments"; }

cmd_nikto() {
    local mode="${1:-}" file rc=0
    local -a args
    shift || true
    parse_opts "$@"
    case "${mode}" in
        url)    require FY_URL 'URL, e.g. https://example.com' valid_url
                file="scan_$(url_host "${FY_URL}")"; args=(-h "${FY_URL}") ;;
        host)   require FY_TARGET Host valid_host; require FY_PORT Port valid_port 80
                file="scan_${FY_TARGET}_${FY_PORT}"; args=(-h "${FY_TARGET}" -p "${FY_PORT}") ;;
        custom) need nikto || return 1; custom nikto; return ;;
        *)      usage_err "unknown nikto mode: ${mode:-<none>}" ;;
    esac
    need nikto || return 1
    file="$(out_file nikto "${file}").txt"
    log_step "Running: nikto ${args[*]}"
    nikto "${args[@]}" -o "${file}" || rc=$?
    report "${rc}" nikto "${file}"
}

modes_whatweb() {
    printf '%s\n' "verbose|Identify a URL (verbose)" "quiet|Identify a URL (quiet)" \
        "aggressive|Identify a URL (aggressive, more requests)" "custom|Custom arguments"
}

cmd_whatweb() {
    local mode="${1:-}" file rc=0
    local -a args
    shift || true
    parse_opts "$@"
    case "${mode}" in
        verbose)    args=(-v) ;;
        quiet)      args=(-q) ;;
        aggressive) args=(-a 4) ;;
        custom)     need whatweb || return 1; custom whatweb; return ;;
        *)          usage_err "unknown whatweb mode: ${mode:-<none>}" ;;
    esac
    require FY_URL 'URL, e.g. https://example.com' valid_url
    need whatweb || return 1
    file="$(out_file whatweb "identify_$(url_host "${FY_URL}")").txt"
    tee_to "${file}" whatweb "${args[@]}" "${FY_URL}" || rc=$?
    report "${rc}" whatweb "${file}"
}

modes_dnsenum() { printf '%s\n' "domain|Enumerate a domain" "custom|Custom arguments"; }

cmd_dnsenum() {
    local mode="${1:-}" file rc=0
    shift || true
    parse_opts "$@"
    case "${mode}" in
        domain) ;;
        custom) need dnsenum || return 1; custom dnsenum; return ;;
        *)      usage_err "unknown dnsenum mode: ${mode:-<none>}" ;;
    esac
    require FY_DOMAIN Domain valid_hostname
    need dnsenum || return 1
    file="$(out_file dnsenum "enum_${FY_DOMAIN}").txt"
    tee_to "${file}" dnsenum "${FY_DOMAIN}" || rc=$?
    report "${rc}" dnsenum "${file}"
}
