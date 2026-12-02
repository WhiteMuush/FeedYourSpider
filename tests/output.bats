#!/usr/bin/env bats
# tests/output.bats - where lib/core.sh puts the per-tool result folders.

load 'test_helper'

root() {
    run env -u FEEDYOURSPIDER_OUTPUT_ROOT "$@" bash -c 'source "${FYS_ROOT}/lib/core.sh"; printf "%s" "${FEEDYOURSPIDER_OUTPUT_ROOT}"'
}

@test "output root: defaults to HOME" {
    root -u REDZONE_DATA HOME=/home/u
    [ "$output" = /home/u ]
}

@test "output root: in a RedZone box it is REDZONE_DATA, the kept folder" {
    root HOME=/tmp REDZONE_DATA=/data
    [ "$output" = /data ]
}

@test "output root: an explicit FEEDYOURSPIDER_OUTPUT_ROOT wins" {
    run env REDZONE_DATA=/data FEEDYOURSPIDER_OUTPUT_ROOT=/srv/out bash -c 'source "${FYS_ROOT}/lib/core.sh"; printf "%s" "${FEEDYOURSPIDER_OUTPUT_ROOT}"'
    [ "$output" = /srv/out ]
}
