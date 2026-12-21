#!/usr/bin/env bash
#
# package-ipa.sh — 构建并打包通用 .ipa（unsigned / ldid-signed）
#
# 用法（在仓库根运行）：
#   bash Scripts/package-ipa.sh
#   CONFIGURATION=Release bash Scripts/package-ipa.sh
#
# 产物：
#   build/packages/keyChainTools_<version>_unsigned.ipa
#
# 说明：
#   * 设备构建关闭 Xcode 代码签名（CODE_SIGNING_ALLOWED=NO），由工程内的
#     Scripts/ldid-sign.sh（Run Script 构建阶段）用 ldid 注入 entitlements。
#   * 该 IPA 不包含 Apple 开发者签名 / 描述文件，适用于：
#       - TrollStore 安装（TrollStore 会保留 ldid entitlements）；
#       - Sideloadly / AltStore 等工具重新签名后安装；
#       - 需要检查 Payload 结构或做二次签名的场景。
#   * 如果要 Sileo 安装的 deb，使用 Scripts/package-deb.sh；
#     如果要 TrollStore 专用的 .tipa，使用 Scripts/package-trollstore.sh。
#   * 本脚本只读取/构建，不写入 libs、不修改 entitlements。
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"
cd "${ROOT_DIR}"

PROJECT="keyChainTools.xcodeproj"
SCHEME="keyChainTools"
CONFIGURATION="${CONFIGURATION:-Release}"
SDK="iphoneos"
DESTINATION="generic/platform=iOS"
DD_PATH="build/IPADD"
APP_PATH="${DD_PATH}/Build/Products/${CONFIGURATION}-iphoneos/keyChainTools.app"
PKG_DIR="build/packages"
JBROOT_DYLIB="@loader_path/.jbroot/usr/lib/libroothide.dylib"

usage() {
    sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
    case "$1" in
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

# ----------------------------- 工具解析 -----------------------------
# 优先使用 Xcode toolchain（xcrun），避免误用 MacPorts/Homebrew 的 GNU 工具。
resolve_tool() {
    local name="$1" p
    if command -v xcrun >/dev/null 2>&1; then
        p="$(xcrun --find "$name" 2>/dev/null || true)"
        if [ -n "$p" ] && [ -x "$p" ]; then printf '%s\n' "$p"; return 0; fi
    fi
    if [ -x "/usr/bin/$name" ]; then printf '%s\n' "/usr/bin/$name"; return 0; fi
    command -v "$name" 2>/dev/null || true
}

OTOOL="$(resolve_tool otool)"
CODESIGN="$(resolve_tool codesign)"
PLUTIL="$(resolve_tool plutil)"
LDID="$(command -v ldid 2>/dev/null || true)"

for pair in "otool:${OTOOL}" "codesign:${CODESIGN}" "plutil:${PLUTIL}"; do
    t="${pair%%:*}"; p="${pair#*:}"
    if [ -z "$p" ] || [ ! -x "$p" ]; then
        echo "ERROR: 找不到必需工具 '${t}'（请安装 Xcode 命令行工具）。" >&2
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

# ----------------------------- 2. 定位与校验 -----------------------------
echo "==> [2/4] 校验 App"
if [ ! -d "${APP_PATH}" ]; then
    echo "ERROR: 构建产物不存在：${APP_PATH}" >&2
    exit 1
fi

EXEC_NAME="$("$PLUTIL" -extract CFBundleExecutable raw -o - "${APP_PATH}/Info.plist" 2>/dev/null || true)"
[ -n "${EXEC_NAME}" ] || EXEC_NAME="keyChainTools"
MAIN_EXEC="${APP_PATH}/${EXEC_NAME}"
if [ ! -f "${MAIN_EXEC}" ]; then
    echo "ERROR: 主可执行文件不存在：${MAIN_EXEC}" >&2
    exit 1
fi

VERSION="$("$PLUTIL" -extract CFBundleShortVersionString raw -o - "${APP_PATH}/Info.plist" 2>/dev/null || true)"
[ -n "${VERSION}" ] || VERSION="1.0"

# 注意：不要把 `tool | grep -q` 用在 pipefail 下——grep 命中后提前关闭管道会让
# 上游工具收到 SIGPIPE 而以非零退出，pipefail 会把整条管道判为失败。先取全文再比对。
OTOOL_LIBS="$("$OTOOL" -L "${MAIN_EXEC}" 2>/dev/null || true)"
if [[ "${OTOOL_LIBS}" == *"${JBROOT_DYLIB}"* ]]; then
    echo "ERROR: 主程序仍链接 ${JBROOT_DYLIB}" >&2
    exit 1
fi

ENT_DUMP="$("$CODESIGN" -d --entitlements :- "${MAIN_EXEC}" 2>/dev/null || true)"
if [ -z "${ENT_DUMP}" ] && [ -n "${LDID}" ]; then
    ENT_DUMP="$("$LDID" -e "${MAIN_EXEC}" 2>/dev/null || true)"
fi
if [ -z "${ENT_DUMP}" ]; then
    echo "ERROR: 无法读取主程序 entitlements（可能未签名）。" >&2
    exit 1
fi
for key in platform-application com.apple.private.security.no-sandbox; do
    if [[ "${ENT_DUMP}" != *"${key}"* ]]; then
        echo "ERROR: entitlements 缺少 ${key}" >&2
        exit 1
    fi
done
if [[ "${ENT_DUMP}" != *"keychain-access-groups"* ]]; then
    echo "WARN: entitlements 未包含 keychain-access-groups，Keychain 功能可能返回 -34018。" >&2
fi

echo "    App: ${APP_PATH}"
echo "    Version: ${VERSION}"

# ----------------------------- 3. 打包 IPA -----------------------------
echo "==> [3/4] 生成 IPA"
mkdir -p "${PKG_DIR}"
IPA="${PKG_DIR}/keyChainTools_${VERSION}_unsigned.ipa"
rm -f "${IPA}"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/ipa.XXXXXX")"
cleanup() { rm -rf "${WORK}"; }
trap cleanup EXIT

mkdir -p "${WORK}/Payload"
cp -R "${APP_PATH}" "${WORK}/Payload/keyChainTools.app"
PAYLOAD_APP="${WORK}/Payload/keyChainTools.app"

# 重新签名 / 二次签名工具会生成自己的签名与描述文件；原始构建的资源签名
# 对 unsigned IPA 无意义，删除以免干扰。
rm -rf "${PAYLOAD_APP}/_CodeSignature" "${PAYLOAD_APP}/SC_Info"
rm -f "${PAYLOAD_APP}/embedded.mobileprovision"
find "${PAYLOAD_APP}" -name '.DS_Store' -delete 2>/dev/null || true

(
    cd "${WORK}"
    zip -qry "${ROOT_DIR}/${IPA}" Payload
)

# ----------------------------- 4. 校验与输出 -----------------------------
echo "==> [4/4] 校验 IPA 结构"
IPA_LISTING="$(unzip -l "${IPA}")"
if [[ "${IPA_LISTING}" != *"Payload/keyChainTools.app/keyChainTools"* ]]; then
    echo "ERROR: IPA 内未找到 Payload/keyChainTools.app/keyChainTools" >&2
    exit 1
fi

ABS_IPA="$(cd "$(dirname "${IPA}")" && pwd)/$(basename "${IPA}")"
echo "    OK：${ABS_IPA}"
echo
echo "完成：${ABS_IPA}"
echo "提示：该 IPA 未使用 Apple 开发者签名；TrollStore 可直接安装，其他工具请先重新签名。"