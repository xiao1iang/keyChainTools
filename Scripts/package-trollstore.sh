#!/usr/bin/env bash
#
# package-trollstore.sh — 构建并打包 TrollStore 可安装的 .tipa
#
# 用法（在仓库根运行）：
#   bash Scripts/package-trollstore.sh
#   TROLLSTORE_DEVICE_IP=192.168.1.23 bash Scripts/package-trollstore.sh
#
# 产物：build/packages/keyChainTools.tipa（包内主程序路径 Payload/keyChainTools.app/keyChainTools）
#
# 说明：
#   * 设备构建关闭 Xcode 代码签名（CODE_SIGNING_ALLOWED=NO），改由工程内的
#     Scripts/ldid-sign.sh（Run Script 构建阶段）用 ldid 注入 entitlements。
#   * TrollStore 会保留 ldid 写入的任意 entitlements；现有四个 roothide
#     entitlements + platform-application 足以支持 TrollStore 应用。
#   * 可选推送：设置 TROLLSTORE_DEVICE_IP 后，用 curl 推到
#     http://${TROLLSTORE_DEVICE_IP}:1222/install/keyChainTools.tipa。
#     推送失败时脚本打印警告并以非零退出码结束，但已生成的 tipa 会保留，可手动安装。
#   * 本脚本只读取/构建，不写入 libs、不修改 entitlements。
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
DD_PATH="build/TrollStoreDD"
APP_PATH="${DD_PATH}/Build/Products/Release-iphoneos/keyChainTools.app"
PKG_DIR="build/packages"
TIPA="${PKG_DIR}/keyChainTools.tipa"
JBROOT_DYLIB="@loader_path/.jbroot/usr/lib/libroothide.dylib"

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

for pair in "otool:${OTOOL}" "codesign:${CODESIGN}"; do
    t="${pair%%:*}"; p="${pair#*:}"
    if [ -z "$p" ] || [ ! -x "$p" ]; then
        echo "ERROR: 找不到必需工具 '${t}'（请安装 Xcode 命令行工具）。" >&2
        exit 2
    fi
done

# ----------------------------- 1. 构建 -----------------------------
echo "==> [1/5] 构建 ${CONFIGURATION} (${SDK})"
xcodebuild \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -sdk "${SDK}" \
    -configuration "${CONFIGURATION}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DD_PATH}" \
    CODE_SIGNING_ALLOWED=NO \
    build

# ----------------------------- 2. 定位主程序 -----------------------------
APP="${APP_PATH}"
if [ ! -d "${APP}" ]; then
    echo "ERROR: 构建产物不存在：${APP}" >&2
    exit 1
fi
EXEC_NAME="$("$PLUTIL" -extract CFBundleExecutable raw -o - "${APP}/Info.plist" 2>/dev/null || true)"
[ -n "${EXEC_NAME}" ] || EXEC_NAME="keyChainTools"
MAIN_EXEC="${APP}/${EXEC_NAME}"
if [ ! -f "${MAIN_EXEC}" ]; then
    echo "ERROR: 主可执行文件不存在：${MAIN_EXEC}" >&2
    exit 1
fi
echo "==> 主程序：${MAIN_EXEC}"

# ----------------------------- 3. 校验依赖与 entitlements -----------------------------
echo "==> [2/5] 校验主程序不含 libroothide 依赖"
# 注意：不要把 `tool | grep -q` 用在 pipefail 下——grep 命中后提前关闭管道会让
# 上游工具收到 SIGPIPE 而以非零退出，pipefail 会把整条管道判为失败。先取全文再比对。
OTOOL_LIBS="$("$OTOOL" -L "${MAIN_EXEC}" 2>/dev/null || true)"
if [[ "${OTOOL_LIBS}" == *"${JBROOT_DYLIB}"* ]]; then
    echo "ERROR: 主程序仍链接 ${JBROOT_DYLIB}" >&2
    exit 1
fi
echo "    OK：未链接 ${JBROOT_DYLIB}"

echo "==> [3/5] 校验 entitlements"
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
echo "    OK：entitlements 含 platform-application 与 com.apple.private.security.no-sandbox"

# ----------------------------- 4. 打包 TIPA -----------------------------
echo "==> [4/5] 生成 TIPA：${TIPA}"
mkdir -p "${PKG_DIR}"
rm -f "${TIPA}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/tipa.XXXXXX")"
cleanup() { rm -rf "${WORK}"; }
trap cleanup EXIT

mkdir -p "${WORK}/Payload"
cp -R "${APP}" "${WORK}/Payload/keyChainTools.app"
# TrollStore 不需要、也无法验证 App Store 的资源签名与描述文件，删除以免干扰。
rm -rf "${WORK}/Payload/keyChainTools.app/_CodeSignature"
rm -f "${WORK}/Payload/keyChainTools.app/embedded.mobileprovision"

( cd "${WORK}" && zip -qry "${ROOT_DIR}/${TIPA}" Payload )

TIPA_LISTING="$(unzip -l "${TIPA}")"
if [[ "${TIPA_LISTING}" != *"Payload/keyChainTools.app/keyChainTools"* ]]; then
    echo "ERROR: TIPA 内未找到 Payload/keyChainTools.app/keyChainTools" >&2
    exit 1
fi
ABS_TIPA="$(cd "$(dirname "${TIPA}")" && pwd)/$(basename "${TIPA}")"
echo "    OK：${ABS_TIPA}"

# ----------------------------- 5. 可选推送 -----------------------------
echo "==> [5/5] 可选推送到 TrollStore"
if [ -n "${TROLLSTORE_DEVICE_IP:-}" ]; then
    URL="http://${TROLLSTORE_DEVICE_IP}:1222/install/keyChainTools.tipa"
    echo "    推送到 ${URL}"
    if curl -f "${URL}" -T "${TIPA}"; then
        echo "    推送成功。"
    else
        echo "WARN: 推送到 TrollStore 失败（TROLLSTORE_DEVICE_IP=${TROLLSTORE_DEVICE_IP}）；TIPA 已生成，可手动安装：${ABS_TIPA}" >&2
        exit 1
    fi
else
    echo "    未设置 TROLLSTORE_DEVICE_IP，跳过推送。"
fi

echo
echo "完成：${ABS_TIPA}"
