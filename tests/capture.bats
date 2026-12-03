#!/usr/bin/env bats
# tests/capture.bats - tcpdump, tshark, netcat. Fake tools record argv.

load helper

setup() {
    fys_setup base cmd/common cmd/capture
    export _FYS_EUID=0
}

argv() { cat "${REC}"; }

@test "tcpdump iface: writes a pcap in the tcpdump folder" {
    fake tcpdump
    run cmd_tcpdump iface --iface eth0
    [ "$status" -eq 0 ]
    [[ "$(argv)" == "tcpdump -i eth0 -Z $(id -un) -w ${FEEDYOURSPIDER_OUTPUT_ROOT}/feedyourspider_tcpdump/capture_"*".pcap" ]]
}

@test "tcpdump port and host build the filter" {
    fake tcpdump
    cmd_tcpdump port --port 443 --iface any
    cmd_tcpdump host --target 10.0.0.9 --iface any
    [[ "$(sed -n 1p "${REC}")" == "tcpdump -i any -Z "*" -w "*".pcap port 443" ]]
    [[ "$(sed -n 2p "${REC}")" == "tcpdump -i any -Z "*" -w "*".pcap host 10.0.0.9" ]]
}

@test "tcpdump filter: the expression is one argument" {
    fake tcpdump
    cmd_tcpdump filter --iface any --filter "tcp and port 22"
    [[ "$(argv)" == "tcpdump -i any -Z "*" -w "*".pcap tcp and port 22" ]]
}

@test "tshark capture, read and stats" {
    fake tshark
    : > "${BATS_TEST_TMPDIR}/a.pcap"
    cmd_tshark capture --iface any
    cmd_tshark read --file "${BATS_TEST_TMPDIR}/a.pcap"
    cmd_tshark stats --file "${BATS_TEST_TMPDIR}/a.pcap"
    [[ "$(sed -n 1p "${REC}")" == "tshark -i any -w "*"/feedyourspider_tshark/capture_"*".pcap" ]]
    [ "$(sed -n 2p "${REC}")" = "tshark -r ${BATS_TEST_TMPDIR}/a.pcap -c 50" ]
    [ "$(sed -n 3p "${REC}")" = "tshark -r ${BATS_TEST_TMPDIR}/a.pcap -q -z io,phs" ]
}

@test "tshark read: a missing file runs nothing" {
    fake tshark
    run cmd_tshark read --file /nope.pcap
    [ "$status" -eq 1 ]
    [ ! -e "${REC}" ]
}

@test "netcat connect: tcp by default, udp adds -u" {
    fake nc
    cmd_netcat connect --target 10.0.0.1 --port 22
    cmd_netcat connect --target 10.0.0.1 --port 53 --proto udp
    [ "$(sed -n 1p "${REC}")" = "nc -v -w 5 10.0.0.1 22" ]
    [ "$(sed -n 2p "${REC}")" = "nc -u -v -w 5 10.0.0.1 53" ]
}

@test "netcat listen, send and receive" {
    fake nc
    printf 'x' > "${BATS_TEST_TMPDIR}/f.txt"
    cmd_netcat listen --port 4444
    cmd_netcat send --target 10.0.0.1 --port 4444 --file "${BATS_TEST_TMPDIR}/f.txt"
    cmd_netcat receive --port 4444 --name loot.bin
    [ "$(sed -n 1p "${REC}")" = "nc -l 4444" ]
    [ "$(sed -n 2p "${REC}")" = "nc -N 10.0.0.1 4444" ]
    [ "$(sed -n 3p "${REC}")" = "nc -l 4444" ]
    [ -f "${FEEDYOURSPIDER_OUTPUT_ROOT}/feedyourspider_netcat/loot.bin" ]
}

@test "netcat banner: tcp sends a HEAD request" {
    fake nc
    run cmd_netcat banner --target 10.0.0.1 --port 80
    [ "$status" -eq 0 ]
    [ "$(argv)" = "nc -v -w 3 10.0.0.1 80" ]
}
