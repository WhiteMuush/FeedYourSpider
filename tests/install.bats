#!/usr/bin/env bats
# tests/install.bats - install.sh reads box.conf; --dry-run touches nothing.

load helper

setup() {
    fys_setup
    INSTALL="${FYS_ROOT}/install.sh"
    # shellcheck source=../install.sh
    source "${INSTALL}"
    CONF="${BATS_TEST_TMPDIR}/box.conf"
}

@test "box_value: reads a key, ignores comments" {
    printf '# packages=no\npackages=nmap tcpdump # inline\nbinaries=nikto\n' > "${CONF}"
    [ "$(box_value "${CONF}" packages)" = "nmap tcpdump " ]
    [ "$(box_value "${CONF}" binaries)" = nikto ]
    [ -z "$(box_value "${CONF}" pipx)" ]
}

@test "the real box.conf: Debian packages and nikto" {
    [[ "$(box_value "${FYS_ROOT}/box.conf" packages)" == *"nmap"*"libnet-ssleay-perl"* ]]
    [ "$(box_value "${FYS_ROOT}/box.conf" binaries)" = nikto ]
}

@test "nikto is pinned to the same archive and checksum as RedZone" {
    run binary_spec nikto
    [ "$output" = "https://github.com/sullo/nikto/archive/refs/tags/2.5.0.tar.gz fb0dc4b2bc92cb31f8069f64ea4d47295bcd11067a7184da955743de7d97709d program/nikto.pl" ]
    run binary_spec netcat
    [ "$status" -eq 1 ]
}

@test "--dry-run: apt for the packages, the pinned nikto, nothing run" {
    fake apt-get
    run "${INSTALL}" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"would run: apt-get update"* ]]
    [[ "$output" == *"apt-get install -y --no-install-recommends nmap"*"curl ca-certificates"* ]]
    [[ "$output" == *"2.5.0.tar.gz"* ]]
    [ ! -e "${REC}" ]
}

@test "without apt-get it stops and lists what to install" {
    PATH="/usr/bin:/bin"
    command -v apt-get >/dev/null && skip "apt-get in the test image"
    run main --dry-run
    [ "$status" -eq 1 ]
    [[ "$output" == *"apt-get not found"*"nmap"*"RedZone"* ]]
}

@test "a binary without a pin stops before any install" {
    fake apt-get
    printf 'packages=nmap\nbinaries=netcat\n' > "${CONF}"
    BOX_CONF="${CONF}" run main --dry-run
    [ "$status" -eq 1 ]
    [[ "$output" == *"no pinned download for netcat"* ]]
    [[ "$output" != *"would run"* ]]
}

@test "not root and no --dry-run: refused" {
    _FYS_EUID=1000 run main
    [ "$status" -eq 1 ]
    [[ "$output" == *"run as root"* ]]
}
