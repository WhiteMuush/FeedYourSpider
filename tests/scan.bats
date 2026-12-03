#!/usr/bin/env bats
# tests/scan.bats - nmap, masscan, arp-scan, hping3. Fake tools record argv.

load helper

setup() {
    fys_setup base cmd/common cmd/scan
    export _FYS_EUID=0 _FYS_RAW_SOCKET=yes
}

argv() { cat "${REC}"; }

@test "nmap quick: top 100 ports, all formats under the nmap folder" {
    fake nmap
    run cmd_nmap quick --target 10.0.0.0/24
    [ "$status" -eq 0 ]
    [[ "$(argv)" == "nmap -T4 --top-ports 100 -oA ${FEEDYOURSPIDER_OUTPUT_ROOT}/feedyourspider_nmap/scan_10.0.0.0_24_"*" 10.0.0.0/24" ]]
}

@test "nmap syn: needs privileges, sudo when not root" {
    fake nmap; fake sudo
    _FYS_EUID=1000 _FYS_RAW_SOCKET=no run cmd_nmap syn --target host.lan
    [[ "$(argv)" == "sudo nmap -sS -T4 -oA "*" host.lan" ]]
}

@test "nmap service runs unprivileged even as a user" {
    fake nmap; fake sudo
    _FYS_EUID=1000 _FYS_RAW_SOCKET=no run cmd_nmap service --target host.lan
    [[ "$(argv)" == "nmap --unprivileged -sV -sC -T4 "* ]]
}

@test "nmap quick without raw sockets, even as root, falls back to a connect scan" {
    fake nmap
    _FYS_RAW_SOCKET=no run cmd_nmap quick --target host.lan
    [ "$status" -eq 0 ]
    [[ "$(argv)" == "nmap --unprivileged -T4 --top-ports 100 "* ]]
}

@test "nmap: a tool failure is reported with its code" {
    fake nmap 1
    run cmd_nmap quick --target host.lan
    [ "$status" -eq 1 ]
    [[ "$output" == *"nmap failed (exit 1)"* ]]
}

@test "nmap: a missing tool points at the install" {
    PATH="${BIN}:/usr/bin:/bin"
    command -v nmap >/dev/null && skip "nmap installed in the test image"
    run cmd_nmap quick --target host.lan
    [ "$status" -eq 1 ]
    [[ "$output" == *"nmap is missing"* ]]
}

@test "nmap custom: the given words then the output files" {
    fake nmap
    run cmd_nmap custom -- -sU -p 53 10.0.0.1
    [[ "$(argv)" == "nmap -sU -p 53 10.0.0.1" ]]
}

@test "an unknown mode is a usage error" {
    run cmd_nmap fast --target host.lan
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown nmap mode: fast"* ]]
}

@test "masscan: target, ports, grepable output, rate 5000" {
    fake masscan
    run cmd_masscan scan --target 10.0.0.0/8 --ports 80,443
    [ "$status" -eq 0 ]
    [[ "$(argv)" == "masscan 10.0.0.0/8 -p 80,443 --rate 5000 -oG "*"/feedyourspider_masscan/masscan_10.0.0.0_8_"*".gnmap" ]]
}

@test "arpscan local and range" {
    fake arp-scan
    run cmd_arpscan local
    [ "$status" -eq 0 ]
    run cmd_arpscan range --target 192.168.1.0/24
    [ "$(sed -n 1p "${REC}")" = "arp-scan -l" ]
    [ "$(sed -n 2p "${REC}")" = "arp-scan 192.168.1.0/24" ]
    ls "${FEEDYOURSPIDER_OUTPUT_ROOT}"/feedyourspider_arpscan/scan_192.168.1.0_24_*.txt
}

@test "arpscan range refuses a bare host" {
    fake arp-scan
    run cmd_arpscan range --target 192.168.1.4
    [ "$status" -eq 1 ]
    [ ! -e "${REC}" ]
}

@test "hping3 syn, udp and icmp" {
    fake hping3
    cmd_hping3 syn --target 10.0.0.1 --port 80
    cmd_hping3 udp --target 10.0.0.1
    cmd_hping3 icmp --target 10.0.0.1
    [ "$(sed -n 1p "${REC}")" = "hping3 -S -p 80 10.0.0.1" ]
    [ "$(sed -n 2p "${REC}")" = "hping3 --udp 10.0.0.1" ]
    [ "$(sed -n 3p "${REC}")" = "hping3 -1 10.0.0.1" ]
}
