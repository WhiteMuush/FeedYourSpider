#!/usr/bin/env bats
# tests/web.bats - nikto, whatweb, dnsenum. Fake tools record argv.

load helper

setup() { fys_setup base cmd/common cmd/web; }

argv() { cat "${REC}"; }

@test "nikto url and host" {
    fake nikto
    cmd_nikto url --url https://example.com
    cmd_nikto host --target 10.0.0.1 --port 8080
    [[ "$(sed -n 1p "${REC}")" == "nikto -h https://example.com -o "*"/feedyourspider_nikto/scan_example.com_"*".txt" ]]
    [[ "$(sed -n 2p "${REC}")" == "nikto -h 10.0.0.1 -p 8080 -o "*"/scan_10.0.0.1_8080_"*".txt" ]]
}

@test "nikto refuses a URL with shell characters" {
    fake nikto
    run cmd_nikto url --url 'http://x/`id`'
    [ "$status" -eq 2 ]
    [ ! -e "${REC}" ]
}

@test "whatweb verbose, quiet and aggressive" {
    fake whatweb
    cmd_whatweb verbose --url http://x.io
    cmd_whatweb quiet --url http://x.io
    cmd_whatweb aggressive --url http://x.io
    [ "$(sed -n 1p "${REC}")" = "whatweb -v http://x.io" ]
    [ "$(sed -n 2p "${REC}")" = "whatweb -q http://x.io" ]
    [ "$(sed -n 3p "${REC}")" = "whatweb -a 4 http://x.io" ]
    ls "${FEEDYOURSPIDER_OUTPUT_ROOT}"/feedyourspider_whatweb/identify_x.io_*.txt
}

@test "dnsenum domain, tee'd into the dnsenum folder" {
    fake dnsenum
    run cmd_dnsenum domain --domain corp.local
    [ "$status" -eq 0 ]
    [ "$(argv)" = "dnsenum corp.local" ]
    ls "${FEEDYOURSPIDER_OUTPUT_ROOT}"/feedyourspider_dnsenum/enum_corp.local_*.txt
}

@test "a failing dnsenum is reported as a failure" {
    fake dnsenum 2
    run cmd_dnsenum domain --domain corp.local
    [ "$status" -eq 2 ]
    [[ "$output" == *"dnsenum failed (exit 2)"* ]]
}
