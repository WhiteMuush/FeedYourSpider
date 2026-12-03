#!/usr/bin/env bash
# install.sh - native install for FeedYourSpider, driven by box.conf. The same
# list feeds the RedZone box, so both installs match. Pinned only, fail loud.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
# shellcheck source=lib/base.sh
source "${SCRIPT_DIR}/lib/base.sh"

BOX_CONF="${BOX_CONF:-${SCRIPT_DIR}/box.conf}"
DRY_RUN=0
TMP_DIR=""

# box_value <file> <key>: the value of the first "key=..." line, or empty.
box_value() {
    local file="$1" key="$2" line
    while IFS= read -r line || [[ -n "${line}" ]]; do
        line="${line%%#*}"
        if [[ "${line}" =~ ^${key}=(.*)$ ]]; then
            printf '%s' "${BASH_REMATCH[1]}"
            return 0
        fi
    done < "${file}"
}

# binary_spec <name>: "<url> <sha256> <program>", the same pin as RedZone's
# lib/binaries.sh. Bump both together.
binary_spec() {
    case "$1" in
        nikto) echo "https://github.com/sullo/nikto/archive/refs/tags/2.5.0.tar.gz fb0dc4b2bc92cb31f8069f64ea4d47295bcd11067a7184da955743de7d97709d program/nikto.pl" ;;
        *) return 1 ;;
    esac
}

# run_cmd <cmd...>: execute, or just print under --dry-run.
run_cmd() {
    if (( DRY_RUN )); then
        log_info "would run: $*"
    else
        "$@"
    fi
}

check_binaries() {
    local name
    for name in $(box_value "${BOX_CONF}" binaries); do
        binary_spec "${name}" >/dev/null || die "no pinned download for ${name}: add it to binary_spec in install.sh"
    done
}

check_apt() {
    command -v apt-get >/dev/null 2>&1 && return 0
    die "apt-get not found. Install these Debian packages with your package manager: $(box_value "${BOX_CONF}" packages)
    nikto: https://github.com/sullo/nikto. Or run FeedYourSpider in its RedZone box, on any distribution."
}

install_packages() {
    local pkgs
    pkgs="$(box_value "${BOX_CONF}" packages)"
    # curl and certificates fetch the pinned binaries.
    [[ -z "$(box_value "${BOX_CONF}" binaries)" ]] || pkgs="${pkgs} curl ca-certificates"
    [[ -n "${pkgs// /}" ]] || return 0
    log_step "Installing Debian packages: ${pkgs}"
    run_cmd apt-get update || die "apt-get update failed"
    # shellcheck disable=SC2086  # the package list is a deliberate word split
    run_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ${pkgs} \
        || die "apt-get failed for: ${pkgs}"
}

# install_tree <name>: the pinned archive, checked, unpacked to /opt/<name> and
# linked into the PATH. A matching checksum stamp means it is already there.
install_tree() {
    local name="$1" url sha program tmp
    read -r url sha program <<< "$(binary_spec "${name}")"
    if [[ "$(cat "/opt/${name}/.sha256" 2>/dev/null)" == "${sha}" ]]; then
        log_success "${name} already installed"
        return 0
    fi
    log_step "Installing ${name} from ${url}"
    if (( DRY_RUN )); then
        log_info "would download ${url}, check sha256 ${sha}, unpack to /opt/${name}"
        return 0
    fi
    [[ -n "${TMP_DIR}" ]] || TMP_DIR="$(mktemp -d)"
    tmp="${TMP_DIR}"
    curl -fsSLo "${tmp}/${name}.tgz" "${url}" || die "download failed: ${url}"
    printf '%s  %s\n' "${sha}" "${tmp}/${name}.tgz" | sha256sum -c --quiet - \
        || die "checksum mismatch for ${name}: refusing to install"
    rm -rf -- "/opt/${name:?}"
    mkdir -p -- "/opt/${name}"
    tar -xzf "${tmp}/${name}.tgz" -C "/opt/${name}" --strip-components=1 || die "cannot unpack ${name}"
    ln -sf -- "/opt/${name}/${program}" "/usr/local/bin/${name}"
    printf '%s\n' "${sha}" > "/opt/${name}/.sha256"
}

install_binaries() {
    local name
    for name in $(box_value "${BOX_CONF}" binaries); do
        install_tree "${name}"
    done
}

cleanup() {
    if [[ -n "${TMP_DIR}" ]]; then
        rm -rf -- "${TMP_DIR}"
    fi
}

main() {
    trap cleanup EXIT
    [[ "${1:-}" != --dry-run ]] || DRY_RUN=1
    if (( ! DRY_RUN )); then
        (( ${_FYS_EUID:-${EUID}} == 0 )) \
            || die "run as root for the Debian packages (sudo ./install.sh), or use --dry-run"
        # Root run: never trust a caller's PATH.
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
    fi
    check_binaries
    check_apt
    install_packages
    install_binaries
    log_success "FeedYourSpider tools installed. Run: ./feedyourspider.sh"
}

# Sourced by the test suite: run main only when executed directly.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
