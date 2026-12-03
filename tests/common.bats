#!/usr/bin/env bats
# tests/common.bats - lib/cmd/common.sh: option parsing, prompts, reporting.

load helper

setup() { fys_setup base cmd/common; }

@test "parse_opts: fills each option and keeps words after -- apart" {
    parse_opts --target 10.0.0.0/24 --port 22 --ports 1-100 --iface eth0 \
        --url https://x.io --domain corp.local --proto udp -- -sU "a b"
    [ "${FY_TARGET}" = 10.0.0.0/24 ]
    [ "${FY_PORT}" = 22 ]
    [ "${FY_PORTS}" = 1-100 ]
    [ "${FY_IFACE}" = eth0 ]
    [ "${FY_URL}" = https://x.io ]
    [ "${FY_DOMAIN}" = corp.local ]
    [ "${FY_PROTO}" = udp ]
    [ "${#FY_EXTRA[@]}" -eq 2 ]
    [ "${FY_EXTRA[1]}" = "a b" ]
}

@test "parse_opts: a bad value is a usage error (exit 2), nothing runs" {
    run parse_opts --target '10.0.0.1;id'
    [ "$status" -eq 2 ]
    [[ "$output" == *"invalid target"* ]]
    run parse_opts --url 'http://x/$(id)'
    [ "$status" -eq 2 ]
    run parse_opts --name ../etc
    [ "$status" -eq 2 ]
    run parse_opts --filter -w
    [ "$status" -eq 2 ]
}

@test "parse_opts: unknown options and missing values are usage errors" {
    run parse_opts --nope
    [ "$status" -eq 2 ]
    run parse_opts --target
    [ "$status" -eq 2 ]
}

@test "require: an unset value is asked, then validated" {
    FY_PORT=""
    require FY_PORT Port valid_port <<< "8080"
    [ "${FY_PORT}" = 8080 ]
    FY_PORT=""
    run require FY_PORT Port valid_port <<< "99999"
    [ "$status" -eq 1 ]
    [[ "$output" == *"invalid port: 99999"* ]]
}

@test "require: the default is used on an empty answer" {
    FY_IFACE=""
    require FY_IFACE Interface valid_iface any <<< ""
    [ "${FY_IFACE}" = any ]
}

@test "require_file: the file must exist" {
    FY_FILE="${BATS_TEST_TMPDIR}/none.pcap"
    run require_file
    [ "$status" -eq 1 ]
    [[ "$output" == *"file not found"* ]]
}

@test "tee_to: copies the output and returns the tool's status" {
    fake tool 4
    run tee_to "${BATS_TEST_TMPDIR}/log" tool a
    [ "$status" -eq 4 ]
    [ -f "${BATS_TEST_TMPDIR}/log" ]
}

@test "report: success names the path, failure names the tool and code" {
    run report 0 nmap /o/x
    [ "$status" -eq 0 ]
    [[ "$output" == *"/o/x"* ]]
    run report 3 nmap /o/x
    [ "$status" -eq 3 ]
    [[ "$output" == *"nmap failed (exit 3)"* ]]
}

@test "custom: words after -- go to the tool unchanged" {
    fake whatweb
    FY_EXTRA=(-a 3 "http://x/a b")
    run custom whatweb
    [ "$status" -eq 0 ]
    [ "$(cat "${REC}")" = "whatweb -a 3 http://x/a b" ]
}

@test "custom: no words asks for them" {
    fake whatweb
    FY_EXTRA=()
    run custom whatweb <<< "-v http://x"
    [ "$(cat "${REC}")" = "whatweb -v http://x" ]
}

@test "custom: an empty answer runs nothing" {
    fake whatweb
    FY_EXTRA=()
    run custom whatweb <<< ""
    [ "$status" -eq 2 ]
    [ ! -e "${REC}" ]
}
