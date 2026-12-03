# tests/helper.bash - shared setup: load the libs, a temp PATH for fake tools.

# fys_setup <lib...>: source lib/<name>.sh in order (cmd/x for a group).
fys_setup() {
    FYS_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd -P)"
    export FYS_ROOT TERM="${TERM:-xterm}"
    local lib
    for lib in "$@"; do
        # shellcheck source=/dev/null
        source "${FYS_ROOT}/lib/${lib}.sh"
    done
    BIN="${BATS_TEST_TMPDIR}/bin" REC="${BATS_TEST_TMPDIR}/argv"
    mkdir -p "${BIN}"
    export FEEDYOURSPIDER_OUTPUT_ROOT="${BATS_TEST_TMPDIR}/out"
}

# fake <tool> [exit_code]: a stand-in that records its argv, then exits.
fake() {
    printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" "%s" "$*" >> "%s"\nexit %s\n' \
        "$1" "${REC}" "${2:-0}" > "${BIN}/$1"
    chmod +x "${BIN}/$1"
    PATH="${BIN}:${PATH}"
}
