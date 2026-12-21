#!/usr/bin/env bash
#
# package-all.sh — 一次生成所有发布包：IPA、TIPA、deb
#
# 用法（在仓库根运行）：
#   bash Scripts/package-all.sh
#   bash Scripts/package-all.sh --no-ipa
#   bash Scripts/package-all.sh --no-deb
#   bash Scripts/package-all.sh --scheme all
#   bash Scripts/package-all.sh --scheme roothide
#
# 说明：
#   * IPA   -> Scripts/package-ipa.sh（unsigned / ldid-signed）
#   * TIPA  -> Scripts/package-trollstore.sh（TrollStore）
#   * deb   -> Scripts/package-deb.sh（默认 rootless + roothide）
#   * 如设置了 TROLLSTORE_DEVICE_IP，TIPA 步骤会尝试推送到 TrollStore。
#   * 每个脚本独立构建；全部产物在 build/packages/。
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"
cd "${ROOT_DIR}"

DO_IPA=1
DO_TIPA=1
DO_DEB=1
DEB_SCHEME_ARGS=()

usage() {
    sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-ipa)  DO_IPA=0; shift;;
        --no-tipa) DO_TIPA=0; shift;;
        --no-deb)  DO_DEB=0; shift;;
        --scheme)
            [[ $# -ge 2 ]] || { echo "ERROR: --scheme 需要一个值" >&2; exit 2; }
            case "$2" in
                rootless|roothide|rootful|all) DEB_SCHEME_ARGS=(--scheme "$2");;
                *) echo "ERROR: --scheme 仅支持 rootless、roothide、rootful 或 all" >&2; exit 2;;
            esac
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

if [[ ${DO_IPA} -eq 0 && ${DO_TIPA} -eq 0 && ${DO_DEB} -eq 0 ]]; then
    echo "ERROR: 所有打包步骤都被跳过了。" >&2
    exit 2
fi

echo "==> 打包计划"
[[ ${DO_IPA} -eq 1 ]]  && echo "    - IPA"
[[ ${DO_TIPA} -eq 1 ]] && echo "    - TIPA"
[[ ${DO_DEB} -eq 1 ]]  && echo "    - deb ${DEB_SCHEME_ARGS[*]:-（默认 rootless + roothide）}"

if [[ ${DO_IPA} -eq 1 ]]; then
    echo
    echo "==> [IPA]"
    bash "${SCRIPT_DIR}/package-ipa.sh"
fi

if [[ ${DO_TIPA} -eq 1 ]]; then
    echo
    echo "==> [TIPA]"
    bash "${SCRIPT_DIR}/package-trollstore.sh"
fi

if [[ ${DO_DEB} -eq 1 ]]; then
    echo
    echo "==> [deb]"
    if [[ ${#DEB_SCHEME_ARGS[@]} -gt 0 ]]; then
        bash "${SCRIPT_DIR}/package-deb.sh" "${DEB_SCHEME_ARGS[@]}"
    else
        bash "${SCRIPT_DIR}/package-deb.sh"
    fi
fi

echo
echo "==> 完成。产物："
ls -lh "${ROOT_DIR}/build/packages" 2>/dev/null || true