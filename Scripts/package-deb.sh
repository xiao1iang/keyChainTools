#!/usr/bin/env bash
#
# package-deb.sh — 构建并打包 Sileo 可直接安装的 .deb
#
# 支持三种越狱包架构：
#   rootless  -> iphoneos-arm64   （Dopamine rootless / /var/jb）
#   roothide  -> iphoneos-arm64e  （RootHide / 随机 jbroot）
#   rootful   -> iphoneos-arm     （传统 rootful，可选）
#
# 默认同时生成 rootless 与 roothide 两个包；rootful 需要显式指定。
#
# 用法：
#   bash Scripts/package-deb.sh
#   bash Scripts/package-deb.sh --scheme rootless
#   bash Scripts/package-deb.sh --scheme roothide
#   bash Scripts/package-deb.sh --scheme rootful
#   bash Scripts/package-deb.sh --scheme all
#
# 产物：
#   build/packages/keyChainTools_<version>_iphoneos-arm64.deb
#   build/packages/keyChainTools_<version>_iphoneos-arm64e.deb
#
# 说明：
#   * 设备构建使用 CODE_SIGNING_ALLOWED=NO，由 Scripts/ldid-sign.sh 用 ldid
#     签入 roothide entitlements；Sileo/dpkg 安装后由 postinst 执行 uicache。
#   * App 安装位置为 jailbreak root 下的 /Applications/keyChainTools.app；
#     rootless 包由 /var/jb 作为 dpkg root 自动落到 /var/jb/Applications，
#     roothide 包由 jbroot 作为 dpkg root 落到 <jbroot>/Applications。
#   * 本脚本不修改 entitlements、签名脚本或 App 源码。
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"
cd "${ROOT_DIR}"

PROJECT="keyChainTools.xcodeproj"
SCHEME="keyChainTools"
CONFIGURATION="Release"
SDK="iphoneos"
DESTINATION="generic/platform=iOS"
DD_PATH="build/DebDD"
APP_PATH="${DD_PATH}/Build/Products/Release-iphoneos/keyChainTools.app"
OUT_DIR="build/packages"
APP_NAME="keyChainTools"
BUNDLE_ID="com.xiaoliang.keychainTools"
PACKAGE_ID="com.xiaoliang.keychaintools"
MAINTAINER="xiaoliang"

SCHEME_FILTER=""

usage() {
    sed -n '2,30p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --scheme)
            [[ $# -ge 2 ]] || { echo "ERROR: --scheme 需要一个值" >&2; exit 2; }
            SCHEME_FILTER="$2"
            shift 2
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: 未知参数：$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

case "${SCHEME_FILTER}" in
    "")          TARGET_SCHEMES=(rootless roothide);;
    all)         TARGET_SCHEMES=(rootless roothide rootful);;
    rootless|roothide|rootful) TARGET_SCHEMES=("${SCHEME_FILTER}");;
    *)           echo "ERROR: --scheme 仅支持 rootless、roothide、rootful 或 all" >&2; exit 2;;
esac

# ----------------------------- 工具 -----------------------------
resolve_tool() {
    local name="$1" p
    if command -v xcrun >/dev/null 2>&1; then
        p="$(xcrun --find "$name" 2>/dev/null || true)"
        if [ -n "$p" ] && [ -x "$p" ]; then printf '%s\n' "$p"; return 0; fi
    fi
    if [ -x "/usr/bin/$name" ]; then printf '%s\n' "/usr/bin/$name"; return 0; fi
    command -v "$name" 2>/dev/null || true
}

AR="$(resolve_tool ar)"
TAR="$(resolve_tool tar)"
PLUTIL="$(resolve_tool plutil)"
OTOOL="$(resolve_tool otool)"
CODESIGN="$(resolve_tool codesign)"
LDID="$(command -v ldid 2>/dev/null || true)"

for pair in "ar:${AR}" "tar:${TAR}" "plutil:${PLUTIL}" "otool:${OTOOL}" "codesign:${CODESIGN}"; do
    t="${pair%%:*}"; p="${pair#*:}"
    if [ -z "$p" ] || [ ! -x "$p" ]; then
        echo "ERROR: 找不到必需工具 '${t}'。" >&2
        exit 2
    fi
done

# ----------------------------- 1. 构建 -----------------------------
echo "==> [1/4] 构建 ${CONFIGURATION} (${SDK})"
xcodebuild \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -sdk "${SDK}" \
    -configuration "${CONFIGURATION}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DD_PATH}" \
    CODE_SIGNING_ALLOWED=NO \
    build

if [ ! -d "${APP_PATH}" ]; then
    echo "ERROR: 构建产物不存在：${APP_PATH}" >&2
    exit 1
fi

APP_EXEC_NAME="$("$PLUTIL" -extract CFBundleExecutable raw -o - "${APP_PATH}/Info.plist" 2>/dev/null || true)"
[ -n "${APP_EXEC_NAME}" ] || APP_EXEC_NAME="${APP_NAME}"
MAIN_EXEC="${APP_PATH}/${APP_EXEC_NAME}"
if [ ! -f "${MAIN_EXEC}" ]; then
    echo "ERROR: 主可执行文件不存在：${MAIN_EXEC}" >&2
    exit 1
fi

VERSION="$("$PLUTIL" -extract CFBundleShortVersionString raw -o - "${APP_PATH}/Info.plist" 2>/dev/null || true)"
[ -n "${VERSION}" ] || VERSION="1.0"

# ----------------------------- 2. 公共校验 -----------------------------
echo "==> [2/4] 校验 App"
OTOOL_LIBS="$("$OTOOL" -L "${MAIN_EXEC}" 2>/dev/null || true)"
if [[ "${OTOOL_LIBS}" == *'@loader_path/.jbroot/usr/lib/libroothide.dylib'* ]]; then
    echo "ERROR: 主程序仍链接 @loader_path/.jbroot/usr/lib/libroothide.dylib" >&2
    exit 1
fi
ENT_DUMP="$("$CODESIGN" -d --entitlements :- "${MAIN_EXEC}" 2>/dev/null || true)"
if [ -z "${ENT_DUMP}" ] && [ -n "${LDID}" ]; then
    ENT_DUMP="$("$LDID" -e "${MAIN_EXEC}" 2>/dev/null || true)"
fi
for key in platform-application com.apple.private.security.no-sandbox; do
    if [[ "${ENT_DUMP}" != *"${key}"* ]]; then
        echo "ERROR: entitlements 缺少 ${key}" >&2
        exit 1
    fi
done
echo "    OK：无 libroothide 硬链接，entitlements 含 platform-application/no-sandbox"
echo "    App: ${APP_PATH}"
echo "    Version: ${VERSION}"

# ----------------------------- 3. 生成 deb -----------------------------
mkdir -p "${OUT_DIR}"

make_deb() {
    local scheme="$1"
    local arch="$2"
    local stage="${WORK_ROOT}/${scheme}"
    local out="${OUT_DIR}/${APP_NAME}_${VERSION}_${arch}.deb"
    local out_abs="${ROOT_DIR}/${out}"

    rm -rf "${stage}"
    mkdir -p "${stage}/DEBIAN" "${stage}/Applications"
    cp -R "${APP_PATH}" "${stage}/Applications/${APP_NAME}.app"
    rm -rf "${stage}/Applications/${APP_NAME}.app/_CodeSignature"
    rm -f "${stage}/Applications/${APP_NAME}.app/embedded.mobileprovision"

    cat >"${stage}/DEBIAN/control" <<EOF
Package: ${PACKAGE_ID}
Name: ${APP_NAME}
Version: ${VERSION}
Architecture: ${arch}
Description: keyChainTools for jailbroken iOS
 A Keychain utility packaged for Sileo.
Maintainer: ${MAINTAINER}
Author: ${MAINTAINER}
Section: Utilities
Priority: optional
Depends: firmware (>= 15.0)
EOF

    cat >"${stage}/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
# Refresh LaunchServices registration for the just-installed application.
if command -v uicache >/dev/null 2>&1; then
    uicache -p /Applications/keyChainTools.app >/dev/null 2>&1 || uicache -a >/dev/null 2>&1 || true
elif [ -x /usr/bin/uicache ]; then
    /usr/bin/uicache -p /Applications/keyChainTools.app >/dev/null 2>&1 || /usr/bin/uicache -a >/dev/null 2>&1 || true
fi
exit 0
EOF
    chmod 0755 "${stage}/DEBIAN/postinst"
    chmod 0644 "${stage}/DEBIAN/control"

    # The control tarball must contain control/postinst at its ROOT (not under
    # DEBIAN/); Sileo/dpkg reject a deb whose control archive has a DEBIAN/ prefix.
    ( cd "${stage}/DEBIAN" && COPYFILE_DISABLE=1 "$TAR" --uid 0 --gid 0 -czf "${stage}/control.tar.gz" ./control ./postinst )
    ( cd "${stage}" && COPYFILE_DISABLE=1 "$TAR" --uid 0 --gid 0 -czf data.tar.gz ./Applications )
    printf '2.0\n' >"${stage}/debian-binary"
    # ar member order matters: debian-binary, control.tar.gz, data.tar.gz.
    # macOS /usr/bin/ar rejects non-Mach-O members (ranlib warning + empty archive),
    # so use bsdtar's ar writer, which creates a valid Debian ar archive.
    ( cd "${stage}" && "$TAR" --format=ar -cf "${out_abs}" debian-binary control.tar.gz data.tar.gz )

    AR_MEMBERS="$("$AR" t "${out_abs}")"
    if [[ $'\n'"${AR_MEMBERS}"$'\n' != *$'\n'debian-binary$'\n'* || $'\n'"${AR_MEMBERS}"$'\n' != *$'\n'control.tar.gz$'\n'* || $'\n'"${AR_MEMBERS}"$'\n' != *$'\n'data.tar.gz$'\n'* ]]; then
        echo "ERROR: 生成的 deb 成员不完整：${out}" >&2
        exit 1
    fi
    echo "    OK：${OUT_DIR}/${APP_NAME}_${VERSION}_${arch}.deb"
}

# ----------------------------- 4. 输出 -----------------------------
echo "==> [3/4] 生成 deb"
WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/keychaintools-deb.XXXXXX")"
cleanup() { rm -rf "${WORK_ROOT}"; }
trap cleanup EXIT

for scheme in "${TARGET_SCHEMES[@]}"; do
    case "${scheme}" in
        rootless) make_deb rootless iphoneos-arm64;;
        roothide) make_deb roothide iphoneos-arm64e;;
        rootful)  make_deb rootful iphoneos-arm;;
    esac
done

echo "==> [4/4] 完成"
for scheme in "${TARGET_SCHEMES[@]}"; do
    case "${scheme}" in
        rootless) echo "    Dopamine rootless: ${OUT_DIR}/${APP_NAME}_${VERSION}_iphoneos-arm64.deb";;
        roothide) echo "    RootHide: ${OUT_DIR}/${APP_NAME}_${VERSION}_iphoneos-arm64e.deb";;
        rootful)  echo "    Rootful:  ${OUT_DIR}/${APP_NAME}_${VERSION}_iphoneos-arm.deb";;
    esac
done
echo "通过 Sileo 打开对应 .deb 即可安装。"
