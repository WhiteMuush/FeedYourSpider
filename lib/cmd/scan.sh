#!/usr/bin/env bash
# lib/cmd/scan.sh - host and port discovery: nmap, masscan, arp-scan, hping3.
# Source-only, after lib/base.sh and lib/cmd/common.sh.

if [[ -n "${FEEDYOURSPIDER_CMD_SCAN_LOADED:-}" ]]; then
    return 0
fi
FEEDYOURSPIDER_CMD_SCAN_LOADED=1

# modes_<tool>: "mode|menu label" lines, read by the usage and the menu.
modes_nmap() {
    printf '%s\n' "quick|Quick (top 100 ports)" "service|Service and version (-sV -sC)" \
        "aggressive|Aggressive (-A)" "allports|All ports (-p-)" "syn|SYN stealth (-sS)" \
        "custom|Custom arguments"
}

cmd_nmap() {
    local mode="${1:-}" privileged=0 base rc=0
    local -a args
    shift || true
    parse_opts "$@"
    case "${mode}" in
        quick)      args=(-T4 --top-ports 100) ;;
        service)    args=(-sV -sC -T4) ;;
        aggressive) args=(-A -T4); privileged=1 ;;
        allports)   args=(-p- -T4) ;;
        syn)        args=(-sS -T4); privileged=1 ;;
        custom)     need nmap || return 1; custom nmap; return ;;
        *)          usage_err "unknown nmap mode: ${mode:-<none>}" ;;
    esac
    require FY_TARGET 'Target (host or CIDR)' valid_target
    need nmap || return 1
    # Root without NET_RAW (a rootless container) still breaks a default scan.
    if (( ! privileged )) && ! has_raw_socket; then
        args=(--unprivileged "${args[@]}")
    fi
    base="$(out_file nmap "scan_${FY_TARGET}")"
    log_step "Running: nmap ${args[*]} ${FY_TARGET}"
    run_as "${privileged}" nmap "${args[@]}" -oA "${base}" "${FY_TARGET}" || rc=$?
    report "${rc}" nmap "${base}.{nmap,gnmap,xml}"
}

modes_masscan() { printf '%s\n' "scan|Scan ports on a host or range" "custom|Custom arguments"; }

cmd_masscan() {
    local mode="${1:-}" file rc=0
    shift || true
    parse_opts "$@"
    case "${mode}" in
        scan)   ;;
        custom) need masscan || return 1; custom masscan priv; return ;;
        *)      usage_err "unknown masscan mode: ${mode:-<none>}" ;;
    esac
    require FY_TARGET 'Target (IP or CIDR)' valid_target
    require FY_PORTS 'Ports, e.g. 80,443,1-1000' valid_ports
    need masscan || return 1
    file="$(out_file masscan "masscan_${FY_TARGET}").gnmap"
    log_step "Running: masscan ${FY_TARGET} -p ${FY_PORTS}"
    priv masscan "${FY_TARGET}" -p "${FY_PORTS}" --rate 5000 -oG "${file}" || rc=$?
    report "${rc}" masscan "${file}"
}

modes_arpscan() { printf '%s\n' "local|Scan the local network" "range|Scan a range (CIDR)" "custom|Custom arguments"; }

cmd_arpscan() {
    local mode="${1:-}" file rc=0
    shift || true
    parse_opts "$@"
    case "${mode}" in
        local)
            need arp-scan || return 1
            file="$(out_file arpscan localnet).txt"
            tee_to "${file}" priv arp-scan -l || rc=$? ;;
        range)
            require FY_TARGET 'Range (CIDR), e.g. 192.168.1.0/24' valid_cidr
            need arp-scan || return 1
            file="$(out_file arpscan "scan_${FY_TARGET}").txt"
            tee_to "${file}" priv arp-scan "${FY_TARGET}" || rc=$? ;;
        custom) need arp-scan || return 1; custom arp-scan priv; return ;;
        *)      usage_err "unknown arpscan mode: ${mode:-<none>}" ;;
    esac
    report "${rc}" arp-scan "${file}"
}

modes_hping3() {
    printf '%s\n' "syn|TCP SYN probe" "udp|UDP ping" "icmp|ICMP echo" "custom|Custom arguments"
}

# hping3 runs until Ctrl+C and keeps no file: its value is the live output.
cmd_hping3() {
    local mode="${1:-}"
    local -a args
    shift || true
    parse_opts "$@"
    case "${mode}" in
        syn)    require FY_TARGET Target valid_host; require FY_PORT Port valid_port
                args=(-S -p "${FY_PORT}") ;;
        udp)    require FY_TARGET Target valid_host; args=(--udp) ;;
        icmp)   require FY_TARGET Target valid_host; args=(-1) ;;
        custom) need hping3 || return 1; custom hping3 priv; return ;;
        *)      usage_err "unknown hping3 mode: ${mode:-<none>}" ;;
    esac
    need hping3 || return 1
    log_step "Running: hping3 ${args[*]} ${FY_TARGET} (Ctrl+C to stop)"
    priv hping3 "${args[@]}" "${FY_TARGET}"
}
