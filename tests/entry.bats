#!/usr/bin/env bats
# tests/entry.bats - feedyourspider.sh: the command form and the menu.

load helper

setup() {
    fys_setup
    export _FYS_EUID=0
    FYS="${FYS_ROOT}/feedyourspider.sh"
}

@test "--help lists every tool" {
    run "${FYS}" --help
    [ "$status" -eq 0 ]
    for t in nmap netcat tcpdump tshark hping3 arpscan masscan nikto dnsenum whatweb; do
        [[ "$output" == *"${t}"* ]]
    done
}

@test "--version prints the version" {
    run "${FYS}" --version
    [ "$output" = "feedyourspider 2.0.0" ]
}

@test "an unknown tool is a usage error" {
    run "${FYS}" nope
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown tool: nope"* ]]
}

@test "a tool without a mode lists its modes, as a usage error" {
    run "${FYS}" nmap
    [ "$status" -eq 2 ]
    [[ "$output" == *"quick"*"Quick (top 100 ports)"* ]]
}

@test "a command runs end to end and passes the tool's status" {
    fake dnsenum
    run "${FYS}" dnsenum domain --domain corp.local
    [ "$status" -eq 0 ]
    [ "$(cat "${REC}")" = "dnsenum corp.local" ]
    fake dnsenum 5
    run "${FYS}" dnsenum domain --domain corp.local
    [ "$status" -eq 5 ]
}

@test "menu: tool, mode, inputs, then back to the menu and exit" {
    fake dnsenum
    run bash -c "printf '9\n1\ncorp.local\n\n0\n' | '${FYS}'"
    [ "$status" -eq 0 ]
    [ "$(cat "${REC}")" = "dnsenum corp.local" ]
}

@test "menu: a failing or invalid action returns to the menu" {
    fake dnsenum 1
    run bash -c "printf '9\n1\nbad host!\n\n42\n\n0\n' | '${FYS}'"
    [ "$status" -eq 0 ]
    [[ "$output" == *"invalid domain"* ]]
    [[ "$output" == *"Invalid choice"* ]]
    [ ! -e "${REC}" ]
}
