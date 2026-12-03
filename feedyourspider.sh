#!/usr/bin/env bash
# FeedYourSpider - network reconnaissance launcher.
# No argument opens the interactive menu; otherwise one tool command runs.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

# shellcheck source=lib/base.sh
source "${SCRIPT_DIR}/lib/base.sh"
# shellcheck source=lib/cmd/common.sh
source "${SCRIPT_DIR}/lib/cmd/common.sh"
# shellcheck source=lib/cmd/scan.sh
source "${SCRIPT_DIR}/lib/cmd/scan.sh"
# shellcheck source=lib/cmd/capture.sh
source "${SCRIPT_DIR}/lib/cmd/capture.sh"
# shellcheck source=lib/cmd/web.sh
source "${SCRIPT_DIR}/lib/cmd/web.sh"
# shellcheck source=lib/menu.sh
source "${SCRIPT_DIR}/lib/menu.sh"

usage() {
    local entry
    cat <<'USAGE'
FeedYourSpider - network reconnaissance

  feedyourspider                          open the interactive menu
  feedyourspider <tool> <mode> [options]  run one tool
  feedyourspider <tool>                   list the tool's modes

Tools:
USAGE
    for entry in "${FYS_TOOLS[@]}"; do
        printf '  %-9s %s\n' "${entry%%|*}" "${entry#*|}"
    done
    cat <<'USAGE'

Options: --target --port --ports --iface --url --domain --proto --file --name --filter
Mode custom: feedyourspider nmap custom -- -sU -p 53 10.0.0.1
Results: $FEEDYOURSPIDER_OUTPUT_ROOT, else $REDZONE_DATA, else $HOME.
Authorized targets only.
USAGE
}

# tool_modes <tool>: the modes and what they do.
tool_modes() {
    local line
    printf 'Modes of %s:\n' "$1"
    while IFS= read -r line; do
        printf '  %-11s %s\n' "${line%%|*}" "${line#*|}"
    done < <("modes_$1")
}

known_tool() {
    local entry
    for entry in "${FYS_TOOLS[@]}"; do
        [[ "${entry%%|*}" == "$1" ]] && return 0
    done
    return 1
}

main() {
    local tool="${1:-}"
    case "${tool}" in
        "")             menu_loop; return ;;
        -h|--help|help) usage; return ;;
        -V|--version)   printf 'feedyourspider %s\n' "${FEEDYOURSPIDER_VERSION}"; return ;;
    esac
    known_tool "${tool}" || { usage >&2; usage_err "unknown tool: ${tool}"; }
    shift
    case "${1:-}" in
        ""|-h|--help) tool_modes "${tool}" >&2; [[ -n "${1:-}" ]] && exit 0; exit 2 ;;
    esac
    "cmd_${tool}" "$@"
}

main "$@"
