#!/usr/bin/env bats
# tests/base.bats - lib/base.sh: validators, output paths and the privilege runner.

load helper

setup() { fys_setup base; }

# --- valid_port ------------------------------------------------------------

@test "port: accepts 1, 80 and 65535" {
    valid_port 1
    valid_port 80
    valid_port 65535
}

@test "port: rejects 0, 65536, empty and non-numeric" {
    ! valid_port 0
    ! valid_port 65536
    ! valid_port ""
    ! valid_port 80a
    ! valid_port -1
}

# --- valid_ports -------------------------------------------------------

@test "ports: accepts single, range and comma lists" {
    valid_ports 80
    valid_ports 1-1000
    valid_ports 22,80,443
    valid_ports 1-100,443,8000-8100
}

@test "ports: rejects empty, trailing comma and letters" {
    ! valid_ports ""
    ! valid_ports 80,
    ! valid_ports 1--2
    ! valid_ports 80:443
}

# --- valid_ipv4 ------------------------------------------------------------

@test "ipv4: accepts valid dotted quads" {
    valid_ipv4 0.0.0.0
    valid_ipv4 192.168.1.1
    valid_ipv4 255.255.255.255
}

@test "ipv4: rejects out-of-range octets and malformed input" {
    ! valid_ipv4 256.0.0.1
    ! valid_ipv4 1.2.3
    ! valid_ipv4 1.2.3.4.5
    ! valid_ipv4 10.0.0.
    ! valid_ipv4 ""
}

# --- valid_hostname --------------------------------------------------------

@test "hostname: accepts fqdns and single labels" {
    valid_hostname example.com
    valid_hostname sub.example.co.uk
    valid_hostname localhost
    valid_hostname a-b.example.com
}

@test "hostname: rejects leading hyphen, empty label and spaces" {
    ! valid_hostname -bad.example.com
    ! valid_hostname example..com
    ! valid_hostname "bad host"
    ! valid_hostname ""
}

# --- valid_host / cidr / host_or_cidr --------------------------------------

@test "host: accepts either an IPv4 or a hostname" {
    valid_host 10.0.0.1
    valid_host scanme.example.org
}

@test "cidr: accepts valid ranges, rejects bad prefixes and bare IPs" {
    valid_cidr 192.168.1.0/24
    valid_cidr 10.0.0.0/8
    ! valid_cidr 192.168.1.0/33
    ! valid_cidr 10.0.0.1
    ! valid_cidr 10.0.0.0/
}

@test "host_or_cidr: accepts host and cidr, rejects garbage" {
    valid_target 192.168.1.1
    valid_target 192.168.1.0/24
    valid_target example.com
    ! valid_target "not a target"
}
# --- valid_url / valid_iface / valid_proto ----------------------------------

@test "url: accepts http and https with host, port and path" {
    valid_url http://example.com
    valid_url https://10.0.0.5:8443/admin/login.php?x=1
}

@test "url: rejects other schemes, spaces, quotes and a missing host" {
    ! valid_url ftp://example.com
    ! valid_url "http://exa mple.com"
    ! valid_url "http://example.com/'x"
    ! valid_url http://
    ! valid_url example.com
}

@test "iface: accepts any and kernel names, rejects the rest" {
    valid_iface any
    valid_iface eth0
    valid_iface wlp2s0.100
    ! valid_iface ""
    ! valid_iface "eth0;id"
    ! valid_iface averyveryverylongname
}

@test "proto: tcp or udp only" {
    valid_proto tcp
    valid_proto udp
    ! valid_proto icmp
}

# --- output paths -----------------------------------------------------------

root_of() {
    run env -u FEEDYOURSPIDER_OUTPUT_ROOT "$@" bash -c 'source "${FYS_ROOT}/lib/base.sh"; printf "%s" "$(out_root)"'
}

@test "output root: defaults to HOME" {
    root_of -u REDZONE_DATA HOME=/home/u
    [ "$output" = /home/u ]
}

@test "output root: in a RedZone box it is REDZONE_DATA, the kept folder" {
    root_of HOME=/tmp REDZONE_DATA=/data
    [ "$output" = /data ]
}

@test "output root: an explicit FEEDYOURSPIDER_OUTPUT_ROOT wins" {
    run env REDZONE_DATA=/data FEEDYOURSPIDER_OUTPUT_ROOT=/srv/out bash -c 'source "${FYS_ROOT}/lib/base.sh"; out_root'
    [ "$output" = /srv/out ]
}

@test "out_file: creates the tool folder and names the file safely" {
    FEEDYOURSPIDER_OUTPUT_ROOT="${BATS_TEST_TMPDIR}/o"
    run out_file nmap "scan_10.0.0.0/24"
    [ "$status" -eq 0 ]
    [[ "$output" == "${BATS_TEST_TMPDIR}/o/feedyourspider_nmap/scan_10.0.0.0_24_"[0-9]*_[0-9]* ]]
    [ -d "${BATS_TEST_TMPDIR}/o/feedyourspider_nmap" ]
}

# --- need -------------------------------------------------------------------

@test "need: a missing tool points at box.conf" {
    PATH="${BIN}" run need nosuchtool
    [ "$status" -eq 1 ]
    [[ "$output" == *"nosuchtool is missing"*"box.conf"* ]]
}

# --- priv -------------------------------------------------------------------

@test "priv: root runs the tool directly" {
    fake tcpdump; fake sudo
    _FYS_EUID=0 run priv tcpdump -i any
    [ "$status" -eq 0 ]
    [ "$(cat "${REC}")" = "tcpdump -i any" ]
}

@test "priv: with raw-socket rights (RedZone box) it runs without sudo" {
    fake tcpdump; fake sudo
    _FYS_EUID=1000 _FYS_RAW_SOCKET=yes run priv tcpdump -i any
    [ "$(cat "${REC}")" = "tcpdump -i any" ]
}

@test "priv: nmap with the caps but not root gets --privileged" {
    fake nmap
    _FYS_EUID=1000 _FYS_RAW_SOCKET=yes run priv nmap -sS x
    [ "$(cat "${REC}")" = "nmap --privileged -sS x" ]
}

@test "priv: otherwise it goes through sudo" {
    fake tcpdump; fake sudo
    _FYS_EUID=1000 _FYS_RAW_SOCKET=no run priv tcpdump -i any
    [ "$(cat "${REC}")" = "sudo tcpdump -i any" ]
}

@test "priv: no rights and no sudo stops with a clear message" {
    fake tcpdump
    _FYS_EUID=1000 _FYS_RAW_SOCKET=no PATH="${BIN}" run priv tcpdump -i any
    [ "$status" -eq 1 ]
    [[ "$output" == *"tcpdump needs raw packet rights"* ]]
    [ ! -e "${REC}" ]
}

@test "priv: the tool's exit code is returned" {
    fake arp-scan 3
    _FYS_EUID=0 run priv arp-scan -l
    [ "$status" -eq 3 ]
}
