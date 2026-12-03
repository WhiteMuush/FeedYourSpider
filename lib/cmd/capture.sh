#!/usr/bin/env bash
# lib/cmd/capture.sh - traffic capture and raw connections: tcpdump, tshark, netcat.
# Source-only, after lib/base.sh and lib/cmd/common.sh.

if [[ -n "${FEEDYOURSPIDER_CMD_CAPTURE_LOADED:-}" ]]; then
    return 0
fi
FEEDYOURSPIDER_CMD_CAPTURE_LOADED=1

modes_tcpdump() {
    printf '%s\n' "iface|Capture on an interface" "port|Capture one port" \
        "host|Capture one host" "filter|Capture with a filter expression" "custom|Custom arguments"
}

cmd_tcpdump() {
    local mode="${1:-}" file rc=0
    local -a expr
    shift || true
    parse_opts "$@"
    case "${mode}" in
        iface)  expr=() ;;
        port)   require FY_PORT Port valid_port; expr=(port "${FY_PORT}") ;;
        host)   require FY_TARGET Host valid_host; expr=(host "${FY_TARGET}") ;;
        filter) require FY_FILTER 'Filter expression, e.g. tcp port 22' valid_filter
                expr=("${FY_FILTER}") ;;
        custom) need tcpdump || return 1; custom tcpdump priv; return ;;
        *)      usage_err "unknown tcpdump mode: ${mode:-<none>}" ;;
    esac
    require FY_IFACE Interface valid_iface any
    need tcpdump || return 1
    file="$(out_file tcpdump capture).pcap"
    log_step "Capturing on ${FY_IFACE} (Ctrl+C to stop)"
    # Under sudo, Debian's tcpdump drops to its own user before writing: drop to
    # the caller instead, who owns the result folder.
    priv tcpdump -i "${FY_IFACE}" -Z "$(id -un)" -w "${file}" "${expr[@]}" || rc=$?
    report "${rc}" tcpdump "${file}"
}

modes_tshark() {
    printf '%s\n' "capture|Live capture on an interface" "read|Read a pcap (first 50 packets)" \
        "stats|Protocol statistics of a pcap" "custom|Custom arguments"
}

cmd_tshark() {
    local mode="${1:-}" file rc=0
    shift || true
    parse_opts "$@"
    case "${mode}" in
        capture)
            require FY_IFACE Interface valid_iface any
            need tshark || return 1
            file="$(out_file tshark capture).pcap"
            log_step "Capturing on ${FY_IFACE} (Ctrl+C to stop)"
            priv tshark -i "${FY_IFACE}" -w "${file}" || rc=$?
            report "${rc}" tshark "${file}" ;;
        read)   require_file; need tshark || return 1; tshark -r "${FY_FILE}" -c 50 ;;
        stats)  require_file; need tshark || return 1; tshark -r "${FY_FILE}" -q -z io,phs ;;
        custom) need tshark || return 1; custom tshark priv ;;
        *)      usage_err "unknown tshark mode: ${mode:-<none>}" ;;
    esac
}

modes_netcat() {
    printf '%s\n' "connect|Connect to a host (client)" "listen|Listen on a port (server)" \
        "send|Send a file" "receive|Receive a file" "banner|Grab a banner" "custom|Custom arguments"
}

# netcat-openbsd syntax: "-l <port>" to listen, -N to close once a file is sent.
cmd_netcat() {
    local mode="${1:-}" file rc=0
    local -a udp=()
    shift || true
    parse_opts "$@"
    [[ "${FY_PROTO}" != udp ]] || udp=(-u)
    need nc || return 1
    case "${mode}" in
        connect)
            require FY_TARGET Target valid_host; require FY_PORT Port valid_port
            file="$(out_file netcat "connect_${FY_TARGET}_${FY_PORT}").log"
            tee_to "${file}" nc "${udp[@]}" -v -w 5 "${FY_TARGET}" "${FY_PORT}" || rc=$? ;;
        listen)
            require FY_PORT 'Listen port' valid_port
            file="$(out_file netcat "listen_${FY_PORT}").log"
            log_step "Listening on ${FY_PORT} (Ctrl+C to stop)"
            tee_to "${file}" nc "${udp[@]}" -l "${FY_PORT}" || rc=$? ;;
        send)
            require FY_TARGET Target valid_host; require FY_PORT Port valid_port; require_file
            file="${FY_FILE}"
            nc -N "${FY_TARGET}" "${FY_PORT}" < "${FY_FILE}" || rc=$? ;;
        receive)
            require FY_PORT 'Listen port' valid_port
            [[ -n "${FY_NAME}" ]] || FY_NAME="received_$(date +%Y%m%d_%H%M%S)"
            file="$(out_dir netcat)/${FY_NAME}"
            log_step "Waiting on ${FY_PORT}, saving to ${file}"
            nc -l "${FY_PORT}" > "${file}" || rc=$? ;;
        banner)
            require FY_TARGET Target valid_host; require FY_PORT Port valid_port
            if (( ${#udp[@]} )); then
                nc -u -v -w 3 "${FY_TARGET}" "${FY_PORT}" || rc=$?
            else
                printf 'HEAD / HTTP/1.0\r\n\r\n' | nc -v -w 3 "${FY_TARGET}" "${FY_PORT}" || rc=$?
            fi
            file="(screen only)" ;;
        custom) custom nc; return ;;
        *)      usage_err "unknown netcat mode: ${mode:-<none>}" ;;
    esac
    report "${rc}" nc "${file}"
}
