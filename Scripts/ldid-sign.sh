#!/usr/bin/env bash
#
# ldid-sign.sh — Sign the built app for RootHide devices.
#
# Xcode is told (via CODE_SIGNING_ALLOWED=NO for iphoneos) not to codesign the
# app for device builds. This script re-signs the main executable with RootHide's
# required private entitlements using ldid, then ad-hoc re-signs every other
# loadable Mach-O inside the bundle so nothing is left unsigned.
#
# Runs only for device (iphoneos) builds that skipped Xcode signing. Every other
# configuration exits 0 so the simulator build is unaffected.

set -euo pipefail

# Only device builds with Xcode code signing disabled.
if [[ "${PLATFORM_NAME:-}" != "iphoneos" ]]; then
    echo "ldid-sign: PLATFORM_NAME='${PLATFORM_NAME:-}' is not iphoneos; skipping." >&2
    exit 0
fi
if [[ "${CODE_SIGNING_ALLOWED:-}" != "NO" ]]; then
    echo "ldid-sign: CODE_SIGNING_ALLOWED='${CODE_SIGNING_ALLOWED:-}' is not NO; skipping." >&2
    exit 0
fi

# Locate ldid: $LDID first, then PATH, then common install prefixes.
find_ldid() {
    if [[ -n "${LDID:-}" && -x "${LDID}" ]]; then
        printf '%s\n' "${LDID}"
        return 0
    fi
    if command -v ldid >/dev/null 2>&1; then
        command -v ldid
        return 0
    fi
    local candidate
    for candidate in /opt/homebrew/bin/ldid /opt/local/bin/ldid /usr/local/bin/ldid; do
        if [[ -x "${candidate}" ]]; then
            printf '%s\n' "${candidate}"
            return 0
        fi
    done
    return 1
}

if ! LDID_BIN="$(find_ldid)"; then
    echo "ldid-sign: ERROR: ldid not found. Set \$LDID or install ldid (e.g. 'brew install ldid' or 'sudo port install ldid')." >&2
    exit 1
fi

APP_DIR="${CODESIGNING_FOLDER_PATH:?CODESIGNING_FOLDER_PATH is not set}"
EXEC_NAME="${EXECUTABLE_NAME:?EXECUTABLE_NAME is not set}"
MAIN_EXEC="${APP_DIR}/${EXEC_NAME}"
ENTITLEMENTS="${CODE_SIGN_ENTITLEMENTS:-}"

if [[ ! -f "${MAIN_EXEC}" ]]; then
    echo "ldid-sign: ERROR: main executable not found: ${MAIN_EXEC}" >&2
    exit 1
fi
if [[ -z "${ENTITLEMENTS}" || ! -f "${ENTITLEMENTS}" ]]; then
    echo "ldid-sign: ERROR: entitlements file not found: '${ENTITLEMENTS}'" >&2
    exit 1
fi

echo "ldid-sign: using ldid at ${LDID_BIN}"
echo "ldid-sign: signing main executable ${MAIN_EXEC}"
echo "ldid-sign: entitlements ${ENTITLEMENTS}"
"${LDID_BIN}" -S"${ENTITLEMENTS}" "${MAIN_EXEC}"

# Re-sign any other loadable Mach-O in the bundle (keyChainTools.debug.dylib,
# embedded Frameworks, PlugIns, ...) so nothing is left unsigned.
echo "ldid-sign: scanning bundle for additional loadable Mach-O files"
while IFS= read -r -d '' candidate; do
    [[ "${candidate}" == "${MAIN_EXEC}" ]] && continue
    if file "${candidate}" | grep -q 'Mach-O'; then
        echo "ldid-sign: re-signing ${candidate}"
        "${LDID_BIN}" -S "${candidate}"
    fi
done < <(find "${APP_DIR}" -type f -print0)

# Verify the main executable actually carries the required entitlements.
echo "ldid-sign: verifying entitlements on main executable"
ENT_DUMP="$("${LDID_BIN}" -e "${MAIN_EXEC}" 2>/dev/null || true)"
if ! printf '%s' "${ENT_DUMP}" | grep -q 'platform-application'; then
    echo "ldid-sign: ERROR: platform-application entitlement missing from ${MAIN_EXEC} after signing." >&2
    exit 1
fi
if ! printf '%s' "${ENT_DUMP}" | grep -q 'com.apple.private.security.no-sandbox'; then
    echo "ldid-sign: ERROR: com.apple.private.security.no-sandbox entitlement missing from ${MAIN_EXEC} after signing." >&2
    exit 1
fi

echo "ldid-sign: OK — ${EXEC_NAME} signed with RootHide entitlements."
